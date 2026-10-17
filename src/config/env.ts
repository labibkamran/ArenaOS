// Runtime configuration read once from environment variables
import { randomBytes } from "crypto";

export const env = {
  port: Number(process.env.PORT ?? 8080),
  databaseUrl: process.env.DATABASE_URL ?? "postgres://nascon:nascon@localhost:5432/nascon",
  day1Salt: process.env.DAY1_SALT ?? "",
  jwtSecret: process.env.JWT_SECRET || randomBytes(32).toString("hex"),
};
