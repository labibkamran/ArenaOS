// HTTP handlers for stream key management and the media-server publish authorization hook
import { Request, Response } from "express";
import { ApiError } from "../middleware/errorHandler";
import { manageStreamKey, streamKeyStatus } from "../services/streamKeyService";
import { parseRequest } from "../validators/requestValidator";
import { streamKeySchema } from "../validators/streamValidator";

export async function postStreamKey(req: Request, res: Response): Promise<void> {
  const result = await manageStreamKey(parseRequest(streamKeySchema, req.body));
  res.status(result.status).json(result.body);
}

export async function postMediaAuth(req: Request, res: Response): Promise<void> {
  const { action, path } = (req.body ?? {}) as { action?: string; path?: string };
  if (action !== "publish") {
    res.status(200).json({ allowed: true });
    return;
  }
  const streamKey = String(path ?? "").replace(/^live\//, "");
  const status = await streamKeyStatus(streamKey);
  if (status === "revoked") throw new ApiError(409, "KEY_REVOKED", "Stream key has been revoked.", { stream_key: streamKey });
  if (status !== "active") throw new ApiError(404, "STREAM_NOT_FOUND", "Unknown stream key.", { stream_key: streamKey });
  res.status(200).json({ allowed: true });
}
