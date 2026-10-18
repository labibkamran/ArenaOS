// HTTP handlers for host co-stream controls: signed invites, invite-based joining and mute/spotlight/kick
import { Request, Response } from "express";
import { z } from "zod";
import { currentPrincipal } from "../middleware/authenticate";
import { createInvite, joinWithInvite, moderateParticipant } from "../services/costreamControlService";
import { idString, parseRequest } from "../validators/requestValidator";

export async function postInvite(req: Request, res: Response): Promise<void> {
  const { player_id: playerId } = parseRequest(z.object({ player_id: idString }), req.body);
  res.status(201).json(await createInvite(currentPrincipal(res), String(req.params.session_id), playerId));
}

export async function postJoin(req: Request, res: Response): Promise<void> {
  const { invite_token: token } = parseRequest(z.object({ invite_token: z.string().min(1).max(256) }), req.body);
  res.json(await joinWithInvite(currentPrincipal(res), String(req.params.session_id), token));
}

export async function postModerate(req: Request, res: Response): Promise<void> {
  const body = parseRequest(z.object({ action: z.enum(["mute", "unmute", "spotlight", "kick"]), player_id: idString }), req.body);
  res.json(await moderateParticipant(currentPrincipal(res), String(req.params.session_id), body.action, body.player_id));
}
