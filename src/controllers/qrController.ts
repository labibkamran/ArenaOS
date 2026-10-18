// HTTP handlers for QR metadata resolution, exports and the public short-link redirect
import { Request, Response } from "express";
import { exportQr } from "../services/qrExportService";
import { resolveQr, resolveShortCode } from "../services/qrService";

export async function getQr(req: Request, res: Response): Promise<void> {
  const inspect = req.query.inspect === "true";
  res.status(200).json(await resolveQr(String(req.params.entity_id), { inspect, userAgent: req.get("user-agent") }));
}

export async function getQrExport(req: Request, res: Response): Promise<void> {
  const file = await exportQr(String(req.params.entity_id), String(req.params.fmt));
  res.status(200).setHeader("Content-Type", file.contentType);
  res.end(file.body);
}

export async function getShortLink(req: Request, res: Response): Promise<void> {
  const target = await resolveShortCode(String(req.params.short_code), req.get("user-agent"));
  res.setHeader("Cache-Control", "no-store");
  res.redirect(302, target);
}
