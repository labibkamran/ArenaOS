// Authenticated principal carried in JWT claims and attached to requests
export type Role = "super_admin" | "league_organizer" | "club_manager" | "player" | "viewer";

export interface Principal {
  user_id: string;
  email: string;
  display_name: string;
  role: Role;
  tenant_id: string | null;
  league_id: string | null;
  club_id: string | null;
  player_id: string | null;
}
