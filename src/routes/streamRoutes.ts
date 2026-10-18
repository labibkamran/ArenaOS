// Routes for creator stream keys and the MediaMTX HTTP auth hook
import { Router } from "express";
import { postMediaAuth, postStreamKey } from "../controllers/streamController";

export const streamRoutes = Router();

streamRoutes.post("/audit/v1/stream/key", postStreamKey);
streamRoutes.post("/media/auth", postMediaAuth);
