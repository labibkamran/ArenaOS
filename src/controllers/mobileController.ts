// HTTP handlers for the authenticated mobile API (/api/v1): read models, live stream, checkout and sync
import { Request, Response } from "express";
import { z } from "zod";
import { pool } from "../config/db";
import { currentPrincipal } from "../middleware/authenticate";
import { Principal } from "../models/userModel";
import { listProducts } from "../services/catalogService";
import { checkout } from "../services/checkoutService";
import { getClubProfile, getRosterOptions } from "../services/clubService";
import { loadMatch } from "../services/eventService";
import { getHome } from "../services/homeService";
import { onMatchChanged } from "../services/liveHub";
import { getMatchView, leagueStandingsView, listLeagueFixtures, pinProduct } from "../services/matchViewService";
import { syncOfflineActions } from "../services/offlineSyncService";
import { authorize } from "../services/rbacPolicy";
import { OfflineAction, offlineSyncSchema } from "../validators/offlineSyncValidator";
import { idString, parseRequest } from "../validators/requestValidator";

const mobileCheckoutSchema = z.object({
  order_id: idString,
  items: z.array(z.object({ variant_id: idString, quantity: z.number().int().min(1).max(10) })).min(1).max(10),
  discount_code: z.string().max(64).nullable().default(null),
  payment_token: z.string().min(1).max(64),
});

export async function getHomeView(_req: Request, res: Response): Promise<void> {
  res.json(await getHome(currentPrincipal(res)));
}

export async function getFixtures(req: Request, res: Response): Promise<void> {
  res.json(await listLeagueFixtures(currentPrincipal(res), String(req.params.league_id)));
}

export async function getStandingsView(req: Request, res: Response): Promise<void> {
  res.json(await leagueStandingsView(currentPrincipal(res), String(req.params.league_id)));
}

export async function getMatch(req: Request, res: Response): Promise<void> {
  res.json(await getMatchView(currentPrincipal(res), String(req.params.match_id)));
}

export async function streamMatch(req: Request, res: Response): Promise<void> {
  const principal = currentPrincipal(res);
  const matchId = String(req.params.match_id);
  const first = await getMatchView(principal, matchId);
  res.writeHead(200, { "Content-Type": "text/event-stream", "Cache-Control": "no-cache", Connection: "keep-alive" });
  res.write(`data: ${JSON.stringify(first)}\n\n`);
  const push = () => {
    getMatchView(principal, matchId)
      .then((view) => res.write(`data: ${JSON.stringify(view)}\n\n`))
      .catch(() => undefined);
  };
  const unsubscribe = onMatchChanged(matchId, push);
  const heartbeat = setInterval(() => res.write(": keep-alive\n\n"), 15_000);
  req.on("close", () => {
    clearInterval(heartbeat);
    unsubscribe();
  });
}

export async function postPin(req: Request, res: Response): Promise<void> {
  const { product_id } = parseRequest(z.object({ product_id: idString }), req.body);
  res.json(await pinProduct(currentPrincipal(res), String(req.params.match_id), product_id));
}

export async function getClub(req: Request, res: Response): Promise<void> {
  res.json(await getClubProfile(currentPrincipal(res), String(req.params.club_id)));
}

export async function getRosterSquads(_req: Request, res: Response): Promise<void> {
  res.json(await getRosterOptions(currentPrincipal(res)));
}

export async function getProducts(_req: Request, res: Response): Promise<void> {
  res.json(await listProducts(currentPrincipal(res)));
}

export async function postMobileCheckout(req: Request, res: Response): Promise<void> {
  const principal = currentPrincipal(res);
  const body = parseRequest(mobileCheckoutSchema, req.body);
  const result = await checkout({
    order_id: body.order_id,
    customer_id: principal.user_id,
    items: body.items,
    discount_code: body.discount_code,
    payment: { token: body.payment_token },
  });
  res.status(result.created ? 201 : 200).json(result.body);
}

function actionGuard(principal: Principal) {
  return async (action: OfflineAction): Promise<void> => {
    if (action.type === "score_event") {
      const match = await loadMatch(pool, String(action.payload.match_id));
      if (match?.league_id) await authorize(principal, "league.fixtures.write", { kind: "league", id: match.league_id });
      else await authorize(principal, "platform.config");
      return;
    }
    const squad = await pool.query("SELECT data->>'club_id' AS club_id FROM roster_squads WHERE squad_id = $1", [String(action.payload.from_squad_id)]);
    if (squad.rowCount === 1) await authorize(principal, "club.roster.write", { kind: "club", id: squad.rows[0].club_id });
    else await authorize(principal, "platform.config");
  };
}

export async function postSync(req: Request, res: Response): Promise<void> {
  const principal = currentPrincipal(res);
  res.json(await syncOfflineActions(parseRequest(offlineSyncSchema, req.body), actionGuard(principal)));
}
