// Queue worker: consumes order domain events from the Redis Stream and logs them
import Redis from "ioredis";
import { env } from "./config/env";
import { domainEventStream } from "./services/eventBus";

async function consume(): Promise<void> {
  const redis = new Redis(env.redisUrl);
  let lastId = "$";
  for (;;) {
    const batch = await redis.xread("BLOCK", 0, "STREAMS", domainEventStream, lastId);
    for (const [, entries] of batch ?? []) {
      for (const [id, fields] of entries) {
        lastId = id;
        console.log(`domain event ${id}: ${fields.join(" ")}`);
      }
    }
  }
}

consume().catch((error) => {
  console.error(error);
  process.exit(1);
});
