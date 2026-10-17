// In-memory rolling-window rate limiter keyed by client IP (100 requests per 10 s on /api/v1)
import { NextFunction, Request, Response } from "express";
import { ApiError } from "./errorHandler";

export function rollingWindowLimiter(limit: number, windowMs: number) {
  const hits = new Map<string, number[]>();
  return (req: Request, res: Response, next: NextFunction): void => {
    const now = Date.now();
    const key = req.ip ?? "unknown";
    const recent = (hits.get(key) ?? []).filter((time) => now - time < windowMs);
    if (recent.length >= limit) {
      hits.set(key, recent);
      res.setHeader("Retry-After", String(Math.max(1, Math.ceil((recent[0] + windowMs - now) / 1000))));
      return next(new ApiError(429, "RATE_LIMITED", "Too many requests. Please slow down and retry shortly."));
    }
    recent.push(now);
    hits.set(key, recent);
    next();
  };
}
