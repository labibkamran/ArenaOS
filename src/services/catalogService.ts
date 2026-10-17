// Tenant-scoped merchandise catalogue with variants, prices and live stock
import { pool } from "../config/db";
import { Principal } from "../models/userModel";
import { viewerTenant } from "./homeService";

export async function listProducts(principal: Principal): Promise<Record<string, unknown>> {
  const rows = await pool.query(
    `SELECT p.product_id, p.name, p.category, p.club_id, v.variant_id, v.size, v.color, v.price_minor, v.stock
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
