// Express app construction and router mounting (no listening, so tests can import it)
import express from "express";
import { errorHandler, notFoundHandler } from "./middleware/errorHandler";
import { rejectGuestWrites } from "./middleware/guestGuard";
import { day2AuditRoutes } from "./routes/day2AuditRoutes";
import { qrRoutes } from "./routes/qrRoutes";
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
import { webRoutes } from "./routes/webRoutes";

export const app = express();

app.disable("x-powered-by");
app.use(rejectGuestWrites);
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
app.use(qrRoutes);
app.use(day2AuditRoutes);
app.use(webRoutes);
app.use("/api/v1", apiRoutes);
app.use(notFoundHandler);
app.use(errorHandler);
