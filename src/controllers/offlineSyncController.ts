// HTTP handler for offline action replay
import { Request, Response } from "express";
import { syncOfflineActions } from "../services/offlineSyncService";
import { offlineSyncSchema } from "../validators/offlineSyncValidator";
import { parseRequest } from "../validators/requestValidator";

export async function postOfflineSync(req: Request, res: Response): Promise<void> {
  res.status(200).json(await syncOfflineActions(parseRequest(offlineSyncSchema, req.body)));
}
