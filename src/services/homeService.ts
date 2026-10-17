// Role-aware home payload for the mobile app: tenant branding, leagues, clubs and capabilities
import { pool } from "../config/db";
import { Principal } from "../models/userModel";

export function viewerTenant(principal: Principal): string {
  return principal.tenant_id ?? "tenant-alpha";
}

export async function teamNames(teamIds: string[]): Promise<Record<string, string>> {
  const rows = await pool.query("SELECT club_id, name FROM clubs WHERE club_id = ANY($1)", [teamIds]);
  const names: Record<string, string> = Object.fromEntries(teamIds.map((id) => [id, id]));
  for (const row of rows.rows) names[row.club_id] = row.name;
  return names;
}

export async function getHome(principal: Principal): Promise<Record<string, unknown>> {
  const tenantId = viewerTenant(principal);
  const tenant = await pool.query("SELECT tenant_id, name, logo_url, primary_color FROM tenants WHERE tenant_id = $1", [tenantId]);
  const leagues = await pool.query("SELECT league_id, name, sport_id FROM leagues WHERE tenant_id = $1 ORDER BY league_id", [tenantId]);
  const clubs = await pool.query("SELECT club_id, name FROM clubs WHERE tenant_id = $1 ORDER BY club_id", [tenantId]);
  const role = principal.role;
  return {
    user: principal,
    tenant: tenant.rows[0] ?? null,
    leagues: leagues.rows,
    clubs: clubs.rows,
    capabilities: {
      can_score: role === "super_admin" || role === "league_organizer",
      can_manage_roster: role === "super_admin" || role === "club_manager",
      can_buy: true,
    },
  };
}
