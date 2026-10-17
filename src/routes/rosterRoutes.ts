// Routes for roster setup, transfers and history
import { Router } from "express";
import { getRosterHistory, postRosterSetup, postRosterTransfer } from "../controllers/rosterController";

export const rosterRoutes = Router();

rosterRoutes.post("/audit/v1/roster/setup", postRosterSetup);
rosterRoutes.post("/audit/v1/roster/transfer", postRosterTransfer);
rosterRoutes.get("/audit/v1/roster/history/:player_id", getRosterHistory);
