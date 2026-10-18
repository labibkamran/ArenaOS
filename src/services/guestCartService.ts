// Guest tokens, guest cart staging and the atomic, idempotent guest-to-member cart merge (FR-4.2, FR-4.4, Part II 5.7)
import { randomBytes } from "crypto";
import { PoolClient } from "pg";
import { pool, Queryable, withTransaction } from "../config/db";
import { ApiError } from "../middleware/errorHandler";
import { guestWriteForbidden, isGuestToken } from "../middleware/guestGuard";
import { CartItemRequest, CartMergeRequest } from "../validators/guestValidator";
import { effectivePriceSql } from "./catalogService";
import { canonicalJson, signDay2 } from "./signatureService";

export interface ActiveCart {
  user_id: string;
  currency: "PKR";
  total_items: number;
  subtotal_minor: number;
  items: { variant_id: string; quantity: number; unit_price_minor: number }[];
}

export async function issueGuestToken(): Promise<{ guest_token: string; expires_at: string }> {
  const token = `guest_anon_tok_${randomBytes(6).toString("hex")}`;
  const row = await pool.query("INSERT INTO guest_tokens (guest_token) VALUES ($1) RETURNING expires_at", [token]);
  return { guest_token: token, expires_at: new Date(row.rows[0].expires_at).toISOString() };
}

async function requireActiveGuest(db: Queryable, token: string): Promise<void> {
  const row = await db.query("SELECT status FROM guest_tokens WHERE guest_token = $1 AND expires_at > now()", [token]);
  if (row.rowCount === 0 || row.rows[0].status !== "active") {
    throw new ApiError(401, "UNAUTHENTICATED", "Guest token is missing, expired or already used.", { guest_token: token });
  }
}

export async function stageGuestItem(token: string, item: CartItemRequest): Promise<{ guest_token: string; total_items: number }> {
  await requireActiveGuest(pool, token);
  const variant = await pool.query("SELECT 1 FROM variants WHERE variant_id = $1", [item.variant_id]);
  if (variant.rowCount === 0) throw new ApiError(404, "VARIANT_NOT_FOUND", `Variant ${item.variant_id} does not exist.`, { variant_id: item.variant_id });
  await pool.query(
    `INSERT INTO guest_cart_items (guest_token, variant_id, quantity) VALUES ($1, $2, $3)
     ON CONFLICT (guest_token, variant_id) DO UPDATE SET quantity = guest_cart_items.quantity + EXCLUDED.quantity`,
    [token, item.variant_id, item.quantity],
  );
  return guestCart(token);
}

export async function guestCart(token: string): Promise<{ guest_token: string; total_items: number }> {
  const sum = await pool.query("SELECT COALESCE(SUM(quantity), 0)::int AS total FROM guest_cart_items WHERE guest_token = $1", [token]);
  return { guest_token: token, total_items: sum.rows[0].total };
}

export async function loadActiveCart(db: Queryable, userId: string): Promise<ActiveCart> {
  const rows = await db.query(
    `SELECT c.variant_id, c.quantity, ${effectivePriceSql} AS unit_price_minor
     FROM cart_items c JOIN variants v ON v.variant_id = c.variant_id WHERE c.user_id = $1 ORDER BY c.variant_id`,
    [userId],
  );
  const items = rows.rows.map((row) => ({ variant_id: row.variant_id, quantity: row.quantity, unit_price_minor: Number(row.unit_price_minor) }));
  return {
    user_id: userId,
    currency: "PKR",
    total_items: items.reduce((sum, item) => sum + item.quantity, 0),
    subtotal_minor: items.reduce((sum, item) => sum + item.quantity * item.unit_price_minor, 0),
    items,
  };
}

export function simulateGuestWrite(token: string): number {
  return isGuestToken(token) ? guestWriteForbidden(token).status : 200;
}

function combineItems(cart: CartItemRequest[]): Map<string, number> {
  const combined = new Map<string, number>();
  for (const item of cart) combined.set(item.variant_id, (combined.get(item.variant_id) ?? 0) + item.quantity);
  return combined;
}

async function checkEntities(client: PoolClient, request: CartMergeRequest, variants: string[]): Promise<void> {
  const user = await client.query(
    "SELECT 1 FROM players WHERE player_id = $1 UNION ALL SELECT 1 FROM users WHERE user_id = $1 LIMIT 1",
    [request.registered_user_id],
  );
  if (user.rowCount === 0) {
    throw new ApiError(404, "PLAYER_NOT_FOUND", `User ${request.registered_user_id} does not exist.`, { registered_user_id: request.registered_user_id });
  }
  const found = await client.query("SELECT variant_id FROM variants WHERE variant_id = ANY($1)", [variants]);
  const known = new Set(found.rows.map((row) => row.variant_id as string));
  const missing = variants.find((id) => !known.has(id));
  if (missing) throw new ApiError(404, "VARIANT_NOT_FOUND", `Variant ${missing} does not exist.`, { variant_id: missing });
}

async function checkStock(client: PoolClient, userId: string, combined: Map<string, number>): Promise<void> {
  for (const [variantId, quantity] of combined) {
    const row = await client.query(
      `SELECT v.stock, COALESCE(c.quantity, 0) AS in_cart FROM variants v
       LEFT JOIN cart_items c ON c.variant_id = v.variant_id AND c.user_id = $2 WHERE v.variant_id = $1 FOR UPDATE OF v`,
      [variantId, userId],
    );
    const { stock, in_cart: inCart } = row.rows[0];
    if (inCart + quantity > stock) {
      throw new ApiError(409, "OUT_OF_STOCK", `Variant ${variantId} does not have enough stock.`, {
        variant_id: variantId,
        requested: inCart + quantity,
        available: stock,
      });
    }
  }
}

function mergeResponse(request: CartMergeRequest, cart: ActiveCart): Record<string, unknown> {
  const rejection = request.test_write_block ? simulateGuestWrite(request.guest_token) : null;
  const verified = rejection === 403;
  return {
    guest_token: request.guest_token,
    write_block_verified: verified,
    write_rejection_code: rejection,
    cart_merged: true,
    active_cart: cart,
    signature: signDay2(request.guest_token, {
      cart_merged: true,
      guest_token: request.guest_token,
      registered_user_id: request.registered_user_id,
      total_items: cart.total_items,
      write_rejection_code: rejection,
    }),
  };
}

export async function mergeGuestCart(request: CartMergeRequest): Promise<Record<string, unknown>> {
  const combined = combineItems(request.guest_cart);
  const mergeKey = canonicalJson({ registered_user_id: request.registered_user_id, guest_cart: request.guest_cart });
  return withTransaction(async (client) => {
    await checkEntities(client, request, [...combined.keys()]);
    await client.query("INSERT INTO guest_tokens (guest_token) VALUES ($1) ON CONFLICT (guest_token) DO NOTHING", [request.guest_token]);
    const token = await client.query("SELECT status, merge_key, merge_response FROM guest_tokens WHERE guest_token = $1 FOR UPDATE", [
      request.guest_token,
    ]);
    const { status, merge_key: priorKey, merge_response: priorResponse } = token.rows[0];
    if (status === "merged" && priorKey === mergeKey) return priorResponse as Record<string, unknown>;
    if (status !== "active") {
      throw new ApiError(409, "GUEST_TOKEN_ALREADY_MERGED", "This guest token has already been merged.", { guest_token: request.guest_token });
    }
    await checkStock(client, request.registered_user_id, combined);
    for (const [variantId, quantity] of combined) {
      await client.query(
        `INSERT INTO cart_items (user_id, variant_id, quantity) VALUES ($1, $2, $3)
         ON CONFLICT (user_id, variant_id) DO UPDATE SET quantity = cart_items.quantity + EXCLUDED.quantity`,
        [request.registered_user_id, variantId, quantity],
      );
    }
    const response = mergeResponse(request, await loadActiveCart(client, request.registered_user_id));
    await client.query("DELETE FROM guest_cart_items WHERE guest_token = $1", [request.guest_token]);
    await client.query("UPDATE guest_tokens SET status = 'merged', merged_user_id = $2, merge_key = $3, merge_response = $4 WHERE guest_token = $1", [
      request.guest_token,
      request.registered_user_id,
      mergeKey,
      JSON.stringify(response),
    ]);
    return response;
  });
}

export async function mergeStagedCart(guestToken: string, userId: string): Promise<Record<string, unknown>> {
  const staged = await pool.query("SELECT variant_id, quantity FROM guest_cart_items WHERE guest_token = $1 ORDER BY variant_id", [guestToken]);
  if (staged.rowCount === 0) return { guest_token: guestToken, cart_merged: false, active_cart: await loadActiveCart(pool, userId) };
  return mergeGuestCart({ guest_token: guestToken, registered_user_id: userId, guest_cart: staged.rows, test_write_block: false });
}
