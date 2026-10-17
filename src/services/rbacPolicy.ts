// Policy-as-code RBAC matrix: which role may perform which action on which scoped resource
import { pool } from "../config/db";
import { ApiError } from "../middleware/errorHandler";
import { Principal, Role } from "../models/userModel";

export type Action =
  | "tenant.create"
  | "league.fixtures.write"
  | "club.roster.write"
  | "club.products.write"
  | "player.update"
  | "club.read"
  | "league.read"
  | "platform.config";

type Scope = "own_league" | "own_club" | "own_club_player" | "self" | "same_tenant";

export const policyMatrix: Record<Action, Partial<Record<Exclude<Role, "super_admin">, Scope>>> = {
  "tenant.create": {},
  "league.fixtures.write": { league_organizer: "own_league" },
  "club.roster.write": { club_manager: "own_club" },
  "club.products.write": { club_manager: "own_club" },
  "player.update": { club_manager: "own_club_player", player: "self" },
  "club.read": {
    league_organizer: "same_tenant",
    club_manager: "same_tenant",
    player: "same_tenant",
    viewer: "same_tenant",
  },
  "league.read": {
    league_organizer: "same_tenant",
    club_manager: "same_tenant",
    player: "same_tenant",
    viewer: "same_tenant",
  },
  "platform.config": {},
};

export interface ResourceRef {
  kind: "league" | "club" | "player";
  id: string;
}

export interface Resource {
  tenant_id: string;
  league_id?: string;
  club_id?: string;
  player_id?: string;
}

const resourceQueries: Record<ResourceRef["kind"], string> = {
  league: "SELECT tenant_id, league_id FROM leagues WHERE league_id = $1",
  club: "SELECT tenant_id, club_id FROM clubs WHERE club_id = $1",
  player: "SELECT tenant_id, club_id, player_id FROM players WHERE player_id = $1",
};

const notFoundCodes: Record<ResourceRef["kind"], string> = {
  league: "LEAGUE_NOT_FOUND",
  club: "CLUB_NOT_FOUND",
  player: "PLAYER_NOT_FOUND",
};

async function loadResource(ref: ResourceRef): Promise<Resource> {
  const result = await pool.query(resourceQueries[ref.kind], [ref.id]);
  if (result.rowCount === 0) throw new ApiError(404, notFoundCodes[ref.kind], `${ref.kind} ${ref.id} does not exist.`, { [`${ref.kind}_id`]: ref.id });
  return result.rows[0] as Resource;
}

function scopeAllows(scope: Scope, principal: Principal, resource: Resource | null): boolean {
  if (!resource || resource.tenant_id !== principal.tenant_id) return false;
  switch (scope) {
    case "same_tenant":
      return true;
    case "own_league":
      return resource.league_id === principal.league_id;
    case "own_club":
    case "own_club_player":
      return resource.club_id !== undefined && resource.club_id === principal.club_id;
    case "self":
      return resource.player_id !== undefined && resource.player_id === principal.player_id;
  }
}

export function decide(principal: Principal, action: Action, resource: Resource | null): boolean {
  if (principal.role === "super_admin") return true;
  const scope = policyMatrix[action][principal.role];
  return scope !== undefined && scopeAllows(scope, principal, resource);
}

export async function isAuthorized(principal: Principal, action: Action, ref?: ResourceRef): Promise<boolean> {
  return decide(principal, action, ref ? await loadResource(ref) : null);
}

export async function authorize(principal: Principal, action: Action, ref?: ResourceRef): Promise<void> {
  if (!(await isAuthorized(principal, action, ref))) {
    throw new ApiError(403, "FORBIDDEN", "You are not allowed to perform this action.", { action });
  }
}
