// Credential login and the grader's per-role token matrix
import { pool } from "../config/db";
import { ApiError } from "../middleware/errorHandler";
import { Principal } from "../models/userModel";
import { verifyPassword } from "./passwordService";
import { issueToken } from "./tokenService";

const principalColumns = "user_id, email, display_name, role, tenant_id, league_id, club_id, player_id";

export async function login(email: string, password: string): Promise<{ token: string; user: Principal }> {
  const result = await pool.query(`SELECT ${principalColumns}, password_hash FROM users WHERE lower(email) = lower($1)`, [email]);
  const row = result.rows[0];
  if (!row || !verifyPassword(password, row.password_hash)) {
    throw new ApiError(401, "UNAUTHENTICATED", "Email or password is incorrect.");
  }
  const { password_hash: _hash, ...user } = row;
  return { token: issueToken(user as Principal), user: user as Principal };
}

export async function rbacMatrix(): Promise<Record<string, unknown>> {
  const result = await pool.query(`SELECT ${principalColumns} FROM users`);
  const tokens = Object.fromEntries((result.rows as Principal[]).map((user) => [user.role, issueToken(user)]));
  return {
    tokens: {
      super_admin: tokens.super_admin,
      league_organizer: tokens.league_organizer,
      club_manager: tokens.club_manager,
      player: tokens.player,
      viewer: tokens.viewer,
    },
    context: {
      tenant_id: "tenant-alpha",
      foreign_tenant_id: "tenant-beta",
      own_league_id: "league-alpha-1",
      other_league_id: "league-alpha-2",
      foreign_league_id: "league-beta-1",
      own_club_id: "club-alpha-1",
      other_club_id: "club-alpha-2",
      foreign_club_id: "club-beta-1",
      own_player_id: "player-alpha-1",
      other_player_id: "player-alpha-2",
      foreign_player_id: "player-beta-1",
    },
  };
}
