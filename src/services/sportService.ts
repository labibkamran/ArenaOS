// Sport catalogue persistence: create from JSON rules and look up by id
import { pool, Queryable } from "../config/db";
import { ApiError } from "../middleware/errorHandler";
import { SportConfig } from "../models/sportModel";

export async function createSport(config: SportConfig): Promise<SportConfig> {
  const result = await pool.query(
    "INSERT INTO sports (sport_id, config) VALUES ($1, $2) ON CONFLICT (sport_id) DO NOTHING",
    [config.sport_id, JSON.stringify(config)],
  );
  if (result.rowCount === 0) throw new ApiError(409, "SPORT_EXISTS", `Sport ${config.sport_id} already exists.`, { sport_id: config.sport_id });
  return config;
}

export async function findSport(sportId: string, db: Queryable = pool): Promise<SportConfig | null> {
  const result = await db.query("SELECT config FROM sports WHERE sport_id = $1", [sportId]);
  return result.rowCount === 1 ? (result.rows[0].config as SportConfig) : null;
}

export async function requireSport(sportId: string, db: Queryable = pool): Promise<SportConfig> {
  const sport = await findSport(sportId, db);
  if (!sport) throw new ApiError(404, "SPORT_NOT_FOUND", `Sport ${sportId} does not exist.`, { sport_id: sportId });
  return sport;
}
