// HTTP handlers for stream key management, the media-server publish/recording hooks and VOD playback
import { Request, Response } from "express";
import { ApiError } from "../middleware/errorHandler";
import { Readable } from "stream";
import { indexRecording, openVod } from "../services/recordingService";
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

export async function postRecording(req: Request, res: Response): Promise<void> {
  const streamPath = String(req.query.path ?? "");
  const segment = String(req.query.segment ?? "");
  if (!streamPath || !segment) throw new ApiError(400, "VALIDATION_ERROR", "path and segment are required.", { fields: ["path", "segment"] });
  res.status(201).json(await indexRecording(streamPath, segment));
}

export async function getVod(req: Request, res: Response): Promise<void> {
  const object = await openVod(String(req.params.vod_id));
  res.status(200).setHeader("Content-Type", "video/mp4");
  Readable.fromWeb(object.body as import("stream/web").ReadableStream).pipe(res);
}
