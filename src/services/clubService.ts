// Club profile read model (info, venue, staff, history, active roster) and roster squad options
import { pool } from "../config/db";
import { ApiError } from "../middleware/errorHandler";
import { RosterLeague, RosterPlayer } from "../models/rosterModel";
import { Principal } from "../models/userModel";
import { viewerTenant } from "./homeService";
import { authorize } from "./rbacPolicy";
import { asOfDate } from "./rosterRules";

export async function getClubProfile(principal: Principal, clubId: string): Promise<Record<string, unknown>> {
  await authorize(principal, "club.read", { kind: "club", id: clubId });
  const club = await pool.query("SELECT club_id, tenant_id, name, profile FROM clubs WHERE club_id = $1", [clubId]);
  const today = new Date().toISOString().slice(0, 10);
  const players = await pool.query("SELECT data FROM roster_players");
  const versions = await pool.query("SELECT player_id, count(*)::int AS version FROM roster_audit GROUP BY player_id");
  const versionOf = new Map(versions.rows.map((row) => [row.player_id as string, row.version as number]));
  const roster = players.rows
    .map((row) => asOfDate(row.data as RosterPlayer, today))
    .filter((player) => player.squad_id === clubId)
    .map(({ player_id, name, position, role, registration_type, parent_squad_id, loan_end_date, league_id }) => ({
      player_id,
      name,
      position,
      role,
      registration_type,
      parent_squad_id,
      loan_end_date,
      league_id,
      version: versionOf.get(player_id) ?? 0,
    }))
    .sort((a, b) => a.name.localeCompare(b.name));
  const { profile, ...info } = club.rows[0];
  return { ...info, ...profile, roster };
}

export async function getRosterOptions(principal: Principal): Promise<Record<string, unknown>> {
  const leagues = await pool.query("SELECT config FROM roster_leagues WHERE config->>'tenant_id' = $1", [viewerTenant(principal)]);
  if (leagues.rowCount === 0) throw new ApiError(404, "LEAGUE_NOT_FOUND", "No roster league is configured for your organisation.");
  const league = leagues.rows[0].config as RosterLeague;
  const squads = await pool.query("SELECT data FROM roster_squads WHERE league_id = $1 ORDER BY squad_id", [league.league_id]);
  return {
    league_id: league.league_id,
    transfer_window: league.transfer_window,
    max_squad_size: league.max_squad_size,
    squads: squads.rows.map((row) => ({ squad_id: row.data.squad_id, club_id: row.data.club_id, name: row.data.name })),
  };
}
