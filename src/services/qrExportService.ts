// Renders an entity's stable short URL as an SVG, PNG or print-ready PDF poster (FR-4.1 exports)
import PDFDocument from "pdfkit";
import QRCode from "qrcode";
import { ApiError } from "../middleware/errorHandler";
import { qrShortUrl } from "./qrService";

export interface QrExport {
  contentType: string;
  body: Buffer;
}

function renderPoster(entityId: string, url: string, png: Buffer): Promise<Buffer> {
  return new Promise((resolve, reject) => {
    const doc = new PDFDocument({ size: "A4", margin: 56, info: { Title: `NaSCon QR ${entityId}`, Author: "NaSCon League" } });
    const chunks: Buffer[] = [];
    doc.on("data", (chunk: Buffer) => chunks.push(chunk));
    doc.on("end", () => resolve(Buffer.concat(chunks)));
    doc.on("error", reject);
    const width = doc.page.width - 112;
    doc.font("Helvetica-Bold").fontSize(26).fillColor("#0F172A").text("Scan to watch live", 56, 72, { width, align: "center" });
    doc.image(png, (doc.page.width - 360) / 2, 140, { width: 360 });
    doc.font("Helvetica-Bold").fontSize(16).fillColor("#111827").text(entityId, 56, 530, { width, align: "center" });
    doc.font("Helvetica").fontSize(12).fillColor("#5B6475").text(url, 56, 556, { width, align: "center" });
    doc.end();
  });
}

export async function exportQr(entityId: string, format: string): Promise<QrExport> {
  if (!["svg", "png", "pdf"].includes(format)) {
    throw new ApiError(400, "VALIDATION_ERROR", "Export format must be svg, png or pdf.", { fields: ["fmt"] });
  }
  const url = await qrShortUrl(entityId);
  if (format === "svg") {
    return { contentType: "image/svg+xml", body: Buffer.from(await QRCode.toString(url, { type: "svg", margin: 2 }), "utf8") };
  }
  const png = await QRCode.toBuffer(url, { type: "png", width: 720, margin: 2 });
  if (format === "png") return { contentType: "image/png", body: png };
  return { contentType: "application/pdf", body: await renderPoster(entityId, url, png) };
}
