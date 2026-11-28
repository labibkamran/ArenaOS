// HTTP handlers for signed-in creators: own stream key, starting a co-stream as host, scanned QR resolution and player directory
import { randomBytes } from "crypto";
import { Request, Response } from "express";
import { z } from "zod";
import { currentPrincipal } from "../middleware/authenticate";
import { ApiError } from "../middleware/errorHandler";
import { startCostream } from "../services/costreamService";
import { listPlayers } from "../services/guestViewService";
import { scanShortCode } from "../services/qrService";
import { manageStreamKey } from "../services/streamKeyService";
import { parseRequest } from "../validators/requestValidator";

function requirePlayer(res: Response): string {
  const playerId = currentPrincipal(res).player_id;
  if (!playerId) throw new ApiError(403, "FORBIDDEN", "Only players can broadcast or host a co-stream.");
  return playerId;
}

export async function postMyStreamKey(req: Request, res: Response): Promise<void> {
  const { action } = parseRequest(z.object({ action: z.enum(["generate", "rotate", "revoke"]) }), req.body);
  const result = await manageStreamKey({ action, player_id: requirePlayer(res), label: "ArenaOS app" });
  res.status(result.status).json(result.body);
}

export async function postMyCostream(_req: Request, res: Response): Promise<void> {
  const host = requirePlayer(res);
  const sessionId = `cs-session-${randomBytes(3).toString("hex")}`;
  const result = await startCostream({ session_id: sessionId, host_player_id: host, participants: [host], layout: "grid_4", simulate_host_drop: false });
  res.status(201).json(result.body);
}

export async function getScan(req: Request, res: Response): Promise<void> {
  res.json(await scanShortCode(String(req.params.short_code), req.get("user-agent")));
}

export async function getPlayers(_req: Request, res: Response): Promise<void> {
  res.json({ players: await listPlayers() });
}
