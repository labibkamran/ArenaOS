// Routes for sports, match events and score projections
import { Router } from "express";
import { getMatchScore, postEvent, postSport } from "../controllers/scoringController";

export const scoringRoutes = Router();

scoringRoutes.post("/audit/v1/sports", postSport);
scoringRoutes.post("/audit/v1/events", postEvent);
scoringRoutes.get("/audit/v1/score/:match_id", getMatchScore);
