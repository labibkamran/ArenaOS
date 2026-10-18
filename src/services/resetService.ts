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
import {
  demoClubs,
  demoFixtures,
  demoLeagueConfig,
  demoLeagueId,
  demoPins,
  demoProducts,
  demoRosterLeague,
  demoRosterPlayers,
  demoSquads,
  demoVariants,
} from "../migrations/demoData";
import { day2GuestTokens, day2Match, day2Pin, day2QrCodes } from "../migrations/day2Data";
import { clearQrCache } from "./qrService";
import { hashPassword } from "./passwordService";
import { canonicalJson, signRecord } from "./signatureService";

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
    await seedDemo(client);
    await seedDay2(client);
  });
  clearQrCache();
  return stock;
}

type SeedFixture = { match_id: string; home: string; away: string; scheduled_at: string; venue: string; events: [string, Record<string, unknown>][] };

async function insertFixture(client: PoolClient, fixture: SeedFixture): Promise<void> {
  await insertRows(client, "matches", [
    {
      match_id: fixture.match_id,
      sport_id: "football",
      league_id: demoLeagueId,
      home_team_id: fixture.home,
      away_team_id: fixture.away,
      scheduled_at: fixture.scheduled_at,
      venue: fixture.venue,
    },
  ]);
  for (const [index, [type, payload]] of fixture.events.entries()) {
    const eventId = `${fixture.match_id}-e${index + 1}`;
    const signature = signRecord(eventId, payload);
    const response = { event_id: eventId, match_id: fixture.match_id, type, sequence: index + 1, match_version: index + 1, signature };
    await insertRows(client, "match_events", [
      {
        event_id: eventId,
        match_id: fixture.match_id,
        sequence: index + 1,
        type,
        payload,
        signature,
        request_key: canonicalJson({ match_id: fixture.match_id, type, payload }),
        response,
      },
    ]);
  }
}

async function seedDay2(client: PoolClient): Promise<void> {
  await insertFixture(client, day2Match);
  await insertRows(client, "match_pins", [day2Pin]);
  await insertRows(client, "qr_codes", day2QrCodes);
  await insertRows(client, "guest_tokens", day2GuestTokens);
}

async function seedDemo(client: PoolClient): Promise<void> {
  await insertRows(client, "clubs", demoClubs);
  await client.query("UPDATE leagues SET config = $2 WHERE league_id = $1", [demoLeagueId, JSON.stringify(demoLeagueConfig)]);
  for (const fixture of demoFixtures) await insertFixture(client, fixture);
  await insertRows(client, "products", demoProducts);
  await insertRows(client, "variants", demoVariants);
  await insertRows(client, "match_pins", demoPins);
  await insertRows(client, "roster_leagues", [{ league_id: demoLeagueId, config: demoRosterLeague }]);
  await insertRows(client, "roster_squads", demoSquads.map((squad) => ({ squad_id: squad.squad_id, league_id: demoLeagueId, data: squad })));
  await insertRows(
    client,
    "roster_players",
    demoRosterPlayers.map((player) => ({
      player_id: player.player_id,
      league_id: demoLeagueId,
      initial_squad_id: player.squad_id,
      data: { ...player, league_id: demoLeagueId, parent_squad_id: null, registration_type: "initial", start_date: null, loan_end_date: null },
    })),
  );
}

export async function isSeeded(): Promise<boolean> {
  const result = await pool.query("SELECT 1 FROM app_state WHERE key = 'seed'");
  return result.rowCount === 1;
}

export async function currentSeed(): Promise<number> {
  const result = await pool.query("SELECT value FROM app_state WHERE key = 'seed'");
  return result.rowCount === 1 ? Number(result.rows[0].value) : 42;
}
