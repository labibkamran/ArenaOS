// HTTP handlers for anonymous guest tokens, guest cart staging and room chat read/post
import { Request, Response } from "express";
import { z } from "zod";
import { currentPrincipal } from "../middleware/authenticate";
import { ApiError } from "../middleware/errorHandler";
import { bearerToken, isGuestToken } from "../middleware/guestGuard";
import { guestCart, issueGuestToken, stageGuestItem } from "../services/guestCartService";
import { postChatMessage, roomHistory } from "../services/moderationService";
import { guestCartItemSchema } from "../validators/guestValidator";
import { idString, parseRequest } from "../validators/requestValidator";

function requireGuest(req: Request): string {
  const token = bearerToken(req);
  if (!isGuestToken(token)) throw new ApiError(401, "UNAUTHENTICATED", "A guest token is required.");
  return token;
}

export async function postGuestToken(_req: Request, res: Response): Promise<void> {
  res.status(201).json(await issueGuestToken());
}

export async function getGuestCart(req: Request, res: Response): Promise<void> {
  res.json(await guestCart(requireGuest(req)));
}

export async function postGuestCartItem(req: Request, res: Response): Promise<void> {
  const token = requireGuest(req);
  res.status(201).json(await stageGuestItem(token, parseRequest(guestCartItemSchema, req.body)));
}

export async function getChatHistory(req: Request, res: Response): Promise<void> {
  const roomId = String(req.params.room_id);
  res.json({ chat_room_id: roomId, messages: await roomHistory(roomId) });
}

export async function postChat(req: Request, res: Response): Promise<void> {
  const { chat_room_id: roomId, text } = parseRequest(z.object({ chat_room_id: idString, text: z.string().min(1).max(500) }), req.body);
  res.status(201).json(await postChatMessage(roomId, currentPrincipal(res).user_id, text));
}
