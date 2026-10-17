// Routes for health and reset
import { Router } from "express";
import { getHealth, postReset } from "../controllers/systemController";

export const systemRoutes = Router();

systemRoutes.get("/health", getHealth);
systemRoutes.post("/audit/v1/reset", postReset);
