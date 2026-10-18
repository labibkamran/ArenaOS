// Order lifecycle after payment: guarded status transitions, mock refunds, restocking and domain events
import { withTransaction, pool } from "../config/db";
import { ApiError } from "../middleware/errorHandler";
import { Principal } from "../models/userModel";
import { publishDomainEvent } from "./eventBus";
import { dispatch } from "./notificationService";
import { refundWithMockGateway } from "./paymentGateway";
import { isAuthorized } from "./rbacPolicy";

export const orderTransitions: Record<string, string[]> = {
  paid: ["packed", "cancelled"],
  packed: ["shipped", "cancelled"],
  shipped: ["delivered"],
  delivered: ["refunded"],
};

interface OrderItem {
  variant_id: string;
  quantity: number;
  unit_price_minor: number;
}

async function orderClub(items: OrderItem[]): Promise<string | null> {
  const row = await pool.query("SELECT p.club_id FROM variants v JOIN products p ON p.product_id = v.product_id WHERE v.variant_id = $1", [
    items[0]?.variant_id,
  ]);
  return row.rows[0]?.club_id ?? null;
}

async function canManage(principal: Principal, items: OrderItem[]): Promise<boolean> {
  const clubId = await orderClub(items);
  return clubId !== null && isAuthorized(principal, "club.products.write", { kind: "club", id: clubId });
}

export async function listOrders(principal: Principal): Promise<Record<string, unknown>> {
  const rows = await pool.query("SELECT order_id, customer_id, status, total_minor, response, created_at FROM orders ORDER BY created_at DESC LIMIT 100");
  const orders = [];
  for (const row of rows.rows) {
    const items = row.response.items as OrderItem[];
    const manageable = await canManage(principal, items);
    if (!manageable && row.customer_id !== principal.user_id) continue;
    orders.push({
      order_id: row.order_id,
      status: row.status,
      total_minor: row.total_minor,
      created_at: new Date(row.created_at).toISOString(),
      items,
      is_mine: row.customer_id === principal.user_id,
      next_statuses: manageable ? (orderTransitions[row.status] ?? []) : [],
    });
  }
  return { orders };
}

export async function changeOrderStatus(principal: Principal, orderId: string, to: string): Promise<Record<string, unknown>> {
  const result = await withTransaction(async (client) => {
    const row = await client.query("SELECT status, customer_id, response FROM orders WHERE order_id = $1 FOR UPDATE", [orderId]);
    if (row.rowCount === 0) throw new ApiError(404, "ORDER_NOT_FOUND", `Order ${orderId} does not exist.`, { order_id: orderId });
    const items = row.rows[0].response.items as OrderItem[];
    if (!(await canManage(principal, items))) throw new ApiError(403, "FORBIDDEN", "Only the selling club can update this order.");
    const from = row.rows[0].status as string;
    if (!(orderTransitions[from] ?? []).includes(to)) {
      throw new ApiError(409, "ILLEGAL_TRANSITION", `An order that is ${from} cannot become ${to}.`, { from, to, allowed: orderTransitions[from] ?? [] });
    }
    let refundId: string | null = null;
    if (to === "cancelled" || to === "refunded") {
      refundId = refundWithMockGateway(row.rows[0].response.payment.capture_id).refund_id;
    }
    if (to === "cancelled") {
      for (const item of items) await client.query("UPDATE variants SET stock = stock + $2 WHERE variant_id = $1", [item.variant_id, item.quantity]);
    }
    await client.query("UPDATE orders SET status = $2 WHERE order_id = $1", [orderId, to]);
    await client.query(
      "INSERT INTO order_transitions (order_id, from_status, to_status, changed_by, refund_id) VALUES ($1, $2, $3, $4, $5)",
      [orderId, from, to, principal.user_id, refundId],
    );
    return { from, refundId, customerId: row.rows[0].customer_id as string };
  });
  publishDomainEvent("order.status_changed", { order_id: orderId, from: result.from, to, refund_id: result.refundId });
  void dispatch(`user:${result.customerId}`, { type: "order_status", order_id: orderId, from: result.from, to });
  const history = await pool.query(
    "SELECT from_status, to_status, changed_by, refund_id, changed_at FROM order_transitions WHERE order_id = $1 ORDER BY seq",
    [orderId],
  );
  return {
    order_id: orderId,
    status: to,
    refund_id: result.refundId,
    history: history.rows.map((entry) => ({ ...entry, changed_at: new Date(entry.changed_at).toISOString() })),
  };
}
