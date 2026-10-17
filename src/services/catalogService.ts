// Tenant-scoped merchandise catalogue with variants, prices and live stock
import { pool } from "../config/db";
import { ApiError } from "../middleware/errorHandler";
import { Principal } from "../models/userModel";
import { authorize } from "./rbacPolicy";
import { viewerTenant } from "./homeService";

export const effectivePriceSql = `COALESCE((SELECT pc.price_minor FROM price_changes pc
  WHERE pc.variant_id = v.variant_id AND pc.effective_from <= now() ORDER BY pc.effective_from DESC LIMIT 1), v.price_minor)`;

export async function listProducts(principal: Principal): Promise<Record<string, unknown>> {
  const rows = await pool.query(
    `SELECT p.product_id, p.name, p.category, p.club_id, v.variant_id, v.size, v.color, ${effectivePriceSql} AS price_minor, v.stock
     FROM products p JOIN variants v ON v.product_id = p.product_id
     WHERE p.tenant_id = $1 ORDER BY p.product_id, v.price_minor, v.variant_id`,
    [viewerTenant(principal)],
  );
  type Product = { product_id: string; name: string; category: string; club_id: string; currency: string; variants: Record<string, unknown>[] };
  const products = new Map<string, Product>();
  for (const row of rows.rows) {
    const product: Product = products.get(row.product_id) ?? {
      product_id: row.product_id,
      name: row.name,
      category: row.category,
      club_id: row.club_id,
      currency: "PKR",
      variants: [],
    };
    product.variants.push({ variant_id: row.variant_id, size: row.size, color: row.color, price_minor: row.price_minor, stock: row.stock });
    products.set(row.product_id, product);
  }
  return { products: [...products.values()] };
}

export async function schedulePriceChange(
  principal: Principal,
  variantId: string,
  priceMinor: number,
  effectiveFrom: string,
): Promise<Record<string, unknown>> {
  const variant = await pool.query("SELECT p.club_id FROM variants v JOIN products p ON p.product_id = v.product_id WHERE v.variant_id = $1", [variantId]);
  if (variant.rowCount === 0) throw new ApiError(404, "VARIANT_NOT_FOUND", `Variant ${variantId} does not exist.`, { variant_id: variantId });
  await authorize(principal, "club.products.write", { kind: "club", id: variant.rows[0].club_id });
  await pool.query(
    `INSERT INTO price_changes (variant_id, price_minor, effective_from) VALUES ($1, $2, $3)
     ON CONFLICT (variant_id, effective_from) DO UPDATE SET price_minor = EXCLUDED.price_minor`,
    [variantId, priceMinor, effectiveFrom],
  );
  const schedule = await pool.query(
    "SELECT price_minor, effective_from FROM price_changes WHERE variant_id = $1 ORDER BY effective_from",
    [variantId],
  );
  return {
    variant_id: variantId,
    schedule: schedule.rows.map((row) => ({ price_minor: row.price_minor, effective_from: new Date(row.effective_from).toISOString() })),
  };
}
