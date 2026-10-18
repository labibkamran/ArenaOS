// Serves the Guest Web Player: static assets, the vendored hls.js build and the HTML shell for every /web/* route
import express, { Router } from "express";
import path from "path";

const webRoot = path.join(process.cwd(), "web");
const hlsBuild = path.join(process.cwd(), "node_modules", "hls.js", "dist", "hls.min.js");

export const webRoutes = Router();

webRoutes.use("/web/assets", express.static(path.join(webRoot, "assets"), { fallthrough: false }));
webRoutes.get("/web/vendor/hls.min.js", (_req, res) => res.sendFile(hlsBuild));
webRoutes.get(/^\/web(\/.*)?$/, (_req, res) => res.sendFile(path.join(webRoot, "index.html")));
