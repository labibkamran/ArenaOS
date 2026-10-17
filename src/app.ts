// Express app construction and router mounting (no listening, so tests can import it)
import express from "express";
import { errorHandler, notFoundHandler } from "./middleware/errorHandler";
import { scoringRoutes } from "./routes/scoringRoutes";
import { systemRoutes } from "./routes/systemRoutes";

export const app = express();

app.disable("x-powered-by");
app.use(express.json({ limit: "1mb" }));
app.use(systemRoutes);
app.use(scoringRoutes);
app.use(notFoundHandler);
app.use(errorHandler);
