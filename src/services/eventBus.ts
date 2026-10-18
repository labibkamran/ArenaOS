// Publishes structured domain events to the internal Redis Stream queue without blocking callers
import Redis from "ioredis";
import { env } from "../config/env";

export const domainEventStream = "domain-events";

let client: Redis | null = null;

function redis(): Redis {
  if (!client) {
    client = new Redis(env.redisUrl, { maxRetriesPerRequest: 1 });
    client.on("error", () => undefined);
  }
  return client;
}

export function publishDomainEvent(type: string, data: Record<string, unknown>): void {
  redis()
    .xadd(domainEventStream, "*", "type", type, "data", JSON.stringify(data), "at", new Date().toISOString())
    .catch((error: Error) => console.error(`Domain event ${type} not queued: ${error.message}`));
}

export async function isRedisUp(): Promise<boolean> {
  return Promise.race([
    redis().ping().then((reply) => reply === "PONG"),
    new Promise<boolean>((resolve) => setTimeout(() => resolve(false), 1500)),
  ]).catch(() => false);
}
