// Routes for league registration and standings
import { Router } from "express";
import { getLeagueStandings, postLeague } from "../controllers/leagueController";

export const leagueRoutes = Router();

leagueRoutes.post("/audit/v1/leagues", postLeague);
leagueRoutes.get("/audit/v1/standings/:league_id", getLeagueStandings);
