// Route for fixture generation
import { Router } from "express";
import { postFixtures } from "../controllers/fixtureController";

export const fixtureRoutes = Router();

fixtureRoutes.post("/audit/v1/fixtures", postFixtures);
