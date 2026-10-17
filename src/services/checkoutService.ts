// Concurrency-safe checkout: atomic stock reservation, mock payment, signed receipt and idempotent replay
import { pool, withTransaction } from "../config/db";
import { ApiError } from "../middleware/errorHandler";
import { CheckoutRequest } from "../validators/checkoutValidator";
import { effectivePriceSql } from "./catalogService";
import { publishDomainEvent } from "./eventBus";
import { priceOrder, PricedItem, ReceiptPayload, utcTimestamp } from "./orderPricing";
import { chargeWithMockGateway } from "./paymentGateway";
import { renderReceiptPdf } from "./receiptPdf";
import { canonicalJson, signRecord } from "./signatureService";

export interface CheckoutResult {
  created: boolean;
  body: Record<string, unknown>;
}

function requestKey(request: CheckoutRequest): string {
  return canonicalJson({
    customer_id: request.customer_id,
    items: request.items,
    discount_code: request.discount_code,
    payment: request.payment,
  });
}

async function findStoredOrder(request: CheckoutRequest): Promise<CheckoutResult | null> {
  const stored = await pool.query("SELECT request_key, response FROM orders WHERE order_id = $1", [request.order_id]);
  if (stored.rowCount === 0) return null;
  if (stored.rows[0].request_key !== requestKey(request)) {
    throw new ApiError(409, "DUPLICATE_ORDER_ID", `Order ${request.order_id} was already used with a different body.`, { order_id: request.order_id });
  }
  return { created: false, body: stored.rows[0].response };
}

async function loadPrices(request: CheckoutRequest): Promise<{ items: PricedItem[]; discountPercent: number }> {
  const ids = request.items.map((item) => item.variant_id);
  const variants = await pool.query(`SELECT v.variant_id, ${effectivePriceSql} AS price_minor FROM variants v WHERE v.variant_id = ANY($1)`, [ids]);
  const prices = new Map(variants.rows.map((row) => [row.variant_id as string, row.price_minor as number]));
  const missing = ids.find((id) => !prices.has(id));
  if (missing) throw new ApiError(404, "VARIANT_NOT_FOUND", `Variant ${missing} does not exist.`, { variant_id: missing });

  let discountPercent = 0;
  if (request.discount_code !== null) {
    const code = await pool.query("SELECT percent FROM discount_codes WHERE code = $1", [request.discount_code]);
    if (code.rowCount === 0) {
      throw new ApiError(400, "INVALID_DISCOUNT_CODE", `Discount code ${request.discount_code} is not valid.`, { discount_code: request.discount_code });
    }
    discountPercent = code.rows[0].percent;
  }
  const items = request.items.map((item) => ({ ...item, unit_price_minor: prices.get(item.variant_id)! }));
  return { items, discountPercent };
}

async function reserveStock(items: PricedItem[]): Promise<void> {
  await withTransaction(async (client) => {
    for (const item of [...items].sort((a, b) => a.variant_id.localeCompare(b.variant_id))) {
      const reserved = await client.query(
        "UPDATE variants SET stock = stock - $2, reserved = reserved + $2 WHERE variant_id = $1 AND stock >= $2",
        [item.variant_id, item.quantity],
      );
      if (reserved.rowCount === 0) {
        throw new ApiError(409, "OUT_OF_STOCK", `Variant ${item.variant_id} has no stock left.`, { variant_id: item.variant_id });
      }
    }
  });
}

async function settleReservation(items: PricedItem[], keepSold: boolean): Promise<void> {
  await withTransaction(async (client) => {
    for (const item of items) {
      await client.query(
        `UPDATE variants SET reserved = reserved - $2${keepSold ? "" : ", stock = stock + $2"} WHERE variant_id = $1`,
        [item.variant_id, item.quantity],
      );
    }
  });
}

export async function checkout(request: CheckoutRequest): Promise<CheckoutResult> {
  const replay = await findStoredOrder(request);
  if (replay) return replay;
  const { items, discountPercent } = await loadPrices(request);
  await reserveStock(items);

  const payment = chargeWithMockGateway(request.payment.token);
  if (!payment.ok) {
    await settleReservation(items, false);
    publishDomainEvent("order.payment_failed", { order_id: request.order_id, reason: payment.code });
    const message = payment.code === "PAYMENT_DECLINED" ? "The payment was declined." : "The payment could not be captured.";
    throw new ApiError(402, payment.code, message, { order_id: request.order_id });
  }

  const totals = priceOrder(items, discountPercent);
  const receiptPayload: ReceiptPayload = {
    order_id: request.order_id,
    customer_id: request.customer_id,
    items,
    ...totals,
    currency: "PKR",
    paid_at: utcTimestamp(),
  };

  let body: Record<string, unknown>;
  try {
    body = {
      order_id: request.order_id,
      status: "paid",
      currency: "PKR",
      items,
      ...totals,
      payment: { authorization_id: payment.authorization_id, capture_id: payment.capture_id, state: "captured" },
      receipt: {
        payload: receiptPayload,
        signature: signRecord(request.order_id, receiptPayload),
        pdf_base64: (await renderReceiptPdf(receiptPayload, signRecord(request.order_id, receiptPayload))).toString("base64"),
      },
    };
    await pool.query(
      "INSERT INTO orders (order_id, customer_id, status, total_minor, request_key, response) VALUES ($1, $2, 'paid', $3, $4, $5)",
      [request.order_id, request.customer_id, totals.total_minor, requestKey(request), JSON.stringify(body)],
    );
  } catch (error) {
    await settleReservation(items, false);
    if ((error as { code?: string }).code === "23505") return (await findStoredOrder(request))!;
    throw error;
  }
  await settleReservation(items, true);
  publishDomainEvent("order.status_changed", { order_id: request.order_id, from: "pending", to: "paid", total_minor: totals.total_minor });
  return { created: true, body };
}

export async function getInventory(variantId: string): Promise<{ variant_id: string; stock: number; reserved: number }> {
  const result = await pool.query("SELECT variant_id, stock, reserved FROM variants WHERE variant_id = $1", [variantId]);
  if (result.rowCount === 0) throw new ApiError(404, "VARIANT_NOT_FOUND", `Variant ${variantId} does not exist.`, { variant_id: variantId });
  return result.rows[0];
}
