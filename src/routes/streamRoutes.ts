// Routes for creator stream keys, MediaMTX auth and recording hooks, and VOD playback
import { Router } from "express";
import { getVod, postMediaAuth, postRecording, postStreamKey } from "../controllers/streamController";

export const streamRoutes = Router();

streamRoutes.post("/audit/v1/stream/key", postStreamKey);
streamRoutes.post("/media/auth", postMediaAuth);
streamRoutes.post("/media/recordings", postRecording);
streamRoutes.get("/vod/:vod_id", getVod);
