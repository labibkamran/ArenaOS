// HTTP handlers for the Part II audit probes: co-stream, guest cart merge, moderation, metrics and privacy erasure
import { Request, Response } from "express";
import { startCostream } from "../services/costreamService";
import { mergeGuestCart } from "../services/guestCartService";
import { runModeration } from "../services/moderationService";
import { metricsContentType, renderMetrics } from "../services/observabilityService";
import { eraseUser } from "../services/privacyService";
import { costreamSchema } from "../validators/costreamValidator";
import { cartMergeSchema } from "../validators/guestValidator";
import { moderationSchema } from "../validators/moderationValidator";
import { parseRequest } from "../validators/requestValidator";

export async function postCostreamSession(req: Request, res: Response): Promise<void> {
  const result = await startCostream(parseRequest(costreamSchema, req.body));
  res.status(result.created ? 201 : 200).json(result.body);
}

export async function postCartMerge(req: Request, res: Response): Promise<void> {
  res.status(200).json(await mergeGuestCart(parseRequest(cartMergeSchema, req.body)));
}

export async function postModerationTest(req: Request, res: Response): Promise<void> {
  res.status(200).json(await runModeration(parseRequest(moderationSchema, req.body)));
}

export async function getMetrics(_req: Request, res: Response): Promise<void> {
  const body = await renderMetrics();
  res.status(200).setHeader("Content-Type", metricsContentType);
  res.end(body);
}

export async function deletePrivacyUser(req: Request, res: Response): Promise<void> {
  res.status(200).json(await eraseUser(String(req.params.user_id)));
}
