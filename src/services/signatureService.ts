// Canonical JSON, Day 1 and Day 2 HMAC signatures (contract 5.3 / Part II 5.3) and drawing-of-lots keys
import { createHash, createHmac } from "crypto";
import { env } from "../config/env";

function compareCodePoints(a: string, b: string): number {
  const left = Array.from(a);
  const right = Array.from(b);
  for (let i = 0; i < Math.min(left.length, right.length); i++) {
    const diff = left[i].codePointAt(0)! - right[i].codePointAt(0)!;
    if (diff !== 0) return diff;
  }
  return left.length - right.length;
}

export function canonicalJson(value: unknown): string {
  if (value === null || typeof value !== "object") return JSON.stringify(value);
  if (Array.isArray(value)) return `[${value.map(canonicalJson).join(",")}]`;
  const record = value as Record<string, unknown>;
  const keys = Object.keys(record).filter((key) => record[key] !== undefined).sort(compareCodePoints);
  return `{${keys.map((key) => `${JSON.stringify(key)}:${canonicalJson(record[key])}`).join(",")}}`;
}

export function signRecord(id: string, payload: unknown, salt: string = env.signingSalt): string {
  return createHmac("sha256", Buffer.from(salt, "utf8"))
    .update(Buffer.from(`${id}|${canonicalJson(payload)}`, "utf8"))
    .digest("hex");
}

export function signLive(id: string, payload: unknown): string {
  return signRecord(id, payload, env.liveSigningSalt);
}

export function lotsKey(seed: number, leagueId: string, teamId: string): string {
  return createHash("sha256").update(`${seed}|${leagueId}|${teamId}`, "utf8").digest("hex");
}
