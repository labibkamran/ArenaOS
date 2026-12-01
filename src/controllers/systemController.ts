// HTTP handlers for the readiness probe and the grader reset
import { Request, Response } from "express";
import { z } from "zod";
import { seedSports, seedTenants } from "../migrations/seedData";
import { env } from "../config/env";
import { ApiError } from "../middleware/errorHandler";
import { isRedisUp } from "../services/eventBus";
import { isMediaServerUp } from "../services/mediaService";
import { isSeeded, resetBaseline } from "../services/resetService";
import { parseRequest } from "../validators/requestValidator";

const resetSchema = z.object({
  seed: z.number().int().default(42),
  stock: z.record(z.string(), z.number().int().min(0)).default({}),
});

export async function getHealth(_req: Request, res: Response): Promise<void> {
  const [database, redis, media] = await Promise.all([
    isSeeded().catch(() => false),
    env.redisRequired ? isRedisUp() : true,
    env.mediaApiUrl ? isMediaServerUp() : true,
  ]);
  if (!database || !redis || !media) {
    throw new ApiError(503, "NOT_READY", "A dependency is not ready.", { database, redis, media_server: media });
  }
  res.status(200).json({ status: "ok" });
}

export async function postReset(req: Request, res: Response): Promise<void> {
  const options = parseRequest(resetSchema, req.body);
  const stock = await resetBaseline(options);
  res.status(200).json({
    status: "reset_complete",
    seed: options.seed,
    sports: seedSports.map((sport) => sport.sport_id),
    tenants: seedTenants.map((tenant) => tenant.tenant_id),
    stock,
  });
}
