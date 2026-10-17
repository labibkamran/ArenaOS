// Rate-limited production API used by the mobile app (/api/v1)
import { Router } from "express";
import { getMe, getPing, postLogin } from "../controllers/authController";
import { requireAuth } from "../middleware/authenticate";
import { rollingWindowLimiter } from "../middleware/rateLimiter";

export const apiRoutes = Router();

apiRoutes.use(rollingWindowLimiter(100, 10_000));
apiRoutes.get("/ping", getPing);
apiRoutes.post("/auth/login", postLogin);
apiRoutes.get("/auth/me", requireAuth, getMe);
