// Routes for the RBAC matrix and the seven authorization probes (P1-P7)
import { Router } from "express";
import { postRbacMatrix, probe } from "../controllers/rbacController";
import { requireAuth } from "../middleware/authenticate";

export const rbacRoutes = Router();

rbacRoutes.post("/audit/v1/rbac-matrix", postRbacMatrix);
rbacRoutes.post("/audit/v1/rbac/tenants", requireAuth, probe("tenant.create"));
rbacRoutes.post("/audit/v1/rbac/leagues/:league_id/fixtures", requireAuth, probe("league.fixtures.write", "league", "league_id"));
rbacRoutes.post("/audit/v1/rbac/clubs/:club_id/roster", requireAuth, probe("club.roster.write", "club", "club_id"));
rbacRoutes.post("/audit/v1/rbac/clubs/:club_id/products", requireAuth, probe("club.products.write", "club", "club_id"));
rbacRoutes.patch("/audit/v1/rbac/players/:player_id", requireAuth, probe("player.update", "player", "player_id"));
rbacRoutes.get("/audit/v1/rbac/clubs/:club_id", requireAuth, probe("club.read", "club", "club_id"));
rbacRoutes.get("/audit/v1/rbac/platform/config", requireAuth, probe("platform.config"));
