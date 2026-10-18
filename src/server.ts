// Process entry: waits for the database, migrates, seeds once and starts listening
import { app } from "./app";
import { env } from "./config/env";
import { attachLiveSockets } from "./services/liveSocketService";
import { isSeeded, migrate, resetBaseline } from "./services/resetService";

async function waitForDatabase(attempts = 60): Promise<void> {
  for (let attempt = 1; ; attempt++) {
    try {
      await migrate();
      return;
    } catch (error) {
      if (attempt >= attempts) throw error;
      await new Promise((resolve) => setTimeout(resolve, 1000));
    }
  }
}

async function start(): Promise<void> {
  await waitForDatabase();
  if (!(await isSeeded())) await resetBaseline({ seed: 42, stock: {} });
  const server = app.listen(env.port, "0.0.0.0", () => console.log(`API listening on ${env.port}`));
  attachLiveSockets(server);
}

start().catch((error) => {
  console.error(error);
  process.exit(1);
});
