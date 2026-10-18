// Routes for the Part II audit probes and the Prometheus metrics endpoint
import { Router } from "express";
import {
  deletePrivacyUser,
  getMetrics,
  postCartMerge,
  postCostreamSession,
  postModerationTest,
} from "../controllers/day2AuditController";

export const day2AuditRoutes = Router();

day2AuditRoutes.post("/audit/v1/costream/session", postCostreamSession);
day2AuditRoutes.post("/audit/v1/guest/cart-merge", postCartMerge);
day2AuditRoutes.post("/audit/v1/moderation/test", postModerationTest);
day2AuditRoutes.delete("/audit/v1/privacy/user/:user_id", deletePrivacyUser);
day2AuditRoutes.get("/metrics", getMetrics);
