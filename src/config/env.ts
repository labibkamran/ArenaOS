// Runtime configuration read once from environment variables
import { randomBytes } from "crypto";

export const env = {
  port: Number(process.env.PORT ?? 8080),
  databaseUrl: process.env.DATABASE_URL ?? "postgres://nascon:nascon@localhost:5432/nascon",
  redisUrl: process.env.REDIS_URL ?? "redis://localhost:6379",
  signingSalt: process.env.SIGNING_SALT ?? "",
  liveSigningSalt: process.env.LIVE_SIGNING_SALT ?? "",
  publicHost: process.env.PUBLIC_HOST ?? "localhost",
  mediaApiUrl: process.env.MEDIA_API_URL ?? "",
  redisRequired: Boolean(process.env.REDIS_URL),
  storageUrl: process.env.STORAGE_URL ?? "",
  storageAccessKey: process.env.STORAGE_ACCESS_KEY ?? "",
  storageSecretKey: process.env.STORAGE_SECRET_KEY ?? "",
  recordingsDir: process.env.RECORDINGS_DIR ?? "/recordings",
  jwtSecret: process.env.JWT_SECRET || randomBytes(32).toString("hex"),
};
