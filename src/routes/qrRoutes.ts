// Routes for dynamic QR metadata, SVG/PNG/PDF exports and the /q short-link redirect
import { Router } from "express";
import { getQr, getQrExport, getShortLink } from "../controllers/qrController";

export const qrRoutes = Router();

qrRoutes.get("/audit/v1/qr/:entity_id/export.:fmt", getQrExport);
qrRoutes.get("/audit/v1/qr/:entity_id", getQr);
qrRoutes.get("/q/:short_code", getShortLink);
