// Schema bootstrap, baseline seeding and the repeatable reset used by the grader
import { PoolClient } from "pg";
import { pool, withTransaction } from "../config/db";
import { resetTables, schemaSql } from "../migrations/schema";
import {
  defaultStock,
  demoPassword,
  seedClubs,
  seedDiscountCodes,
  seedLeagues,
  seedPlayers,
  seedProducts,
  seedSports,
  seedTenants,
  seedUsers,
  seedVariants,
} from "../migrations/seedData";
import { hashPassword } from "./passwordService";

export interface ResetOptions {
  seed: number;
  stock: Record<string, number>;
}

const passwordHashes = new Map(seedUsers.map((user) => [user.email, hashPassword(demoPassword, user.user_id)]));

async function insertRows(client: PoolClient, table: string, rows: Record<string, unknown>[]): Promise<void> {
  for (const row of rows) {
    const columns = Object.keys(row);
    const placeholders = columns.map((_, index) => `$${index + 1}`).join(", ");
    const values = columns.map((column) => {
      const value = row[column];
      return value !== null && typeof value === "object" ? JSON.stringify(value) : value;
    });
    await client.query(`INSERT INTO ${table} (${columns.join(", ")}) VALUES (${placeholders})`, values);
  }
}

export async function migrate(): Promise<void> {
  await pool.query(schemaSql);
}

export async function resetBaseline(options: ResetOptions): Promise<Record<string, number>> {
  const stock = { ...defaultStock };
  for (const [variantId, quantity] of Object.entries(options.stock)) {
    if (variantId in stock) stock[variantId] = quantity;
  }
  await withTransaction(async (client) => {
    await client.query(`TRUNCATE ${resetTables.join(", ")} CASCADE`);
    await insertRows(client, "tenants", seedTenants);
    await insertRows(client, "sports", seedSports.map((sport) => ({ sport_id: sport.sport_id, config: sport })));
    await insertRows(client, "leagues", seedLeagues);
    await insertRows(client, "clubs", seedClubs);
    await insertRows(client, "players", seedPlayers);
    await insertRows(client, "users", seedUsers.map((user) => ({ ...user, password_hash: passwordHashes.get(user.email) })));
    await insertRows(client, "products", seedProducts);
    await insertRows(client, "variants", seedVariants.map((variant) => ({ ...variant, stock: stock[variant.variant_id] })));
    await insertRows(client, "discount_codes", seedDiscountCodes);
    await insertRows(client, "app_state", [{ key: "seed", value: options.seed }]);
  });
  return stock;
}

export async function isSeeded(): Promise<boolean> {
  const result = await pool.query("SELECT 1 FROM app_state WHERE key = 'seed'");
  return result.rowCount === 1;
}

export async function currentSeed(): Promise<number> {
  const result = await pool.query("SELECT value FROM app_state WHERE key = 'seed'");
  return result.rowCount === 1 ? Number(result.rows[0].value) : 42;
}
