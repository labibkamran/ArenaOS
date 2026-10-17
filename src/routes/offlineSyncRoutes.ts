// Route for offline action replay
import { Router } from "express";
import { postOfflineSync } from "../controllers/offlineSyncController";

export const offlineSyncRoutes = Router();

offlineSyncRoutes.post("/audit/v1/offline-sync", postOfflineSync);
