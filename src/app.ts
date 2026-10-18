// Express app construction and router mounting (no listening, so tests can import it)
import express from "express";
import { errorHandler, notFoundHandler } from "./middleware/errorHandler";
import { apiRoutes } from "./routes/apiRoutes";
import { fixtureRoutes } from "./routes/fixtureRoutes";
import { leagueRoutes } from "./routes/leagueRoutes";
import { rbacRoutes } from "./routes/rbacRoutes";
import { offlineSyncRoutes } from "./routes/offlineSyncRoutes";
import { rosterRoutes } from "./routes/rosterRoutes";
import { scoringRoutes } from "./routes/scoringRoutes";
import { storeRoutes } from "./routes/storeRoutes";
import { streamRoutes } from "./routes/streamRoutes";
import { systemRoutes } from "./routes/systemRoutes";

export const app = express();

app.disable("x-powered-by");
app.use(express.json({ limit: "1mb" }));
app.use(systemRoutes);
app.use(scoringRoutes);
app.use(leagueRoutes);
app.use(fixtureRoutes);
app.use(rbacRoutes);
app.use(storeRoutes);
app.use(rosterRoutes);
app.use(offlineSyncRoutes);
app.use(streamRoutes);
app.use("/api/v1", apiRoutes);
app.use(notFoundHandler);
app.use(errorHandler);
