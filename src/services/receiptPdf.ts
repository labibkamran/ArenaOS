// Server-side PDF receipt: branded header, order details, itemised table, totals, PAID stamp and signature footer
import PDFDocument from "pdfkit";
import { formatPkr, ReceiptPayload } from "./orderPricing";

const colors = { night: "#0F172A", steel: "#4A5D7E", ink: "#111827", muted: "#5B6475", line: "#DDE3EA", band: "#F4F6F9", paid: "#15803D" };

export function renderReceiptPdf(receipt: ReceiptPayload, signature = ""): Promise<Buffer> {
  return new Promise((resolve, reject) => {
    const doc = new PDFDocument({ size: "A4", margin: 48, info: { Title: `Receipt ${receipt.order_id}`, Author: "NaSCon League" } });
    const chunks: Buffer[] = [];
    doc.on("data", (chunk: Buffer) => chunks.push(chunk));
    doc.on("end", () => resolve(Buffer.concat(chunks)));
    doc.on("error", reject);

    const left = 48;
    const right = doc.page.width - 48;
    const width = right - left;

    doc.rect(0, 0, doc.page.width, 120).fill(colors.night);
    doc.rect(0, 116, doc.page.width, 4).fill(colors.steel);
    doc.fillColor("#FFFFFF").font("Helvetica-Bold").fontSize(24).text("NaSCon League", left, 38);
    doc.font("Helvetica").fontSize(11).fillColor("#CBD5E1").text("Official club store receipt", left, 70);
    doc.font("Helvetica-Bold").fontSize(20).fillColor("#FFFFFF").text("RECEIPT", left, 40, { width, align: "right" });
    doc.font("Helvetica").fontSize(10).fillColor("#CBD5E1").text(`Order ${receipt.order_id}`, left, 70, { width, align: "right" });

    let y = 150;
    const detail = (label: string, value: string, x: number) => {
      doc.font("Helvetica").fontSize(9).fillColor(colors.muted).text(label, x, y);
      doc.font("Helvetica-Bold").fontSize(11).fillColor(colors.ink).text(value, x, y + 13, { width: width / 2 - 12 });
    };
    detail("ORDER ID", receipt.order_id, left);
    detail("PAID AT (UTC)", receipt.paid_at.replace("T", " ").replace("Z", ""), left + width / 2);
    y += 44;
    detail("CUSTOMER", receipt.customer_id, left);
    detail("CURRENCY", receipt.currency, left + width / 2);

    doc.save().rotate(-12, { origin: [right - 70, 205] });
    doc.roundedRect(right - 120, 185, 100, 36, 6).lineWidth(2.5).strokeColor(colors.paid).stroke();
    doc.font("Helvetica-Bold").fontSize(18).fillColor(colors.paid).text("PAID", right - 120, 194, { width: 100, align: "center" });
    doc.restore();

    y += 64;
    const columns = { item: left + 12, qty: left + width * 0.55, unit: left + width * 0.66, amount: left + width * 0.82 };
    doc.rect(left, y, width, 28).fill(colors.band);
    doc.font("Helvetica-Bold").fontSize(9).fillColor(colors.muted);
    doc.text("ITEM", columns.item, y + 10);
    doc.text("QTY", columns.qty, y + 10, { width: 40, align: "center" });
    doc.text("UNIT PRICE", columns.unit, y + 10, { width: width * 0.15, align: "right" });
    doc.text("AMOUNT", columns.amount, y + 10, { width: width * 0.18 - 12, align: "right" });
    y += 28;

    for (const item of receipt.items) {
      doc.font("Helvetica-Bold").fontSize(11).fillColor(colors.ink).text(item.variant_id, columns.item, y + 12, { width: width * 0.5 });
      doc.font("Helvetica").fontSize(11).fillColor(colors.ink);
      doc.text(String(item.quantity), columns.qty, y + 12, { width: 40, align: "center" });
      doc.text(formatPkr(item.unit_price_minor), columns.unit, y + 12, { width: width * 0.15, align: "right" });
      doc.text(formatPkr(item.unit_price_minor * item.quantity), columns.amount, y + 12, { width: width * 0.18 - 12, align: "right" });
      y += 38;
      doc.moveTo(left, y).lineTo(right, y).lineWidth(0.8).strokeColor(colors.line).stroke();
    }

    y += 18;
    const totalsX = left + width * 0.5;
    const totalsWidth = width * 0.5;
    const totalRow = (label: string, value: string, bold = false) => {
      doc.font(bold ? "Helvetica-Bold" : "Helvetica").fontSize(bold ? 13 : 11).fillColor(colors.ink);
      doc.text(label, totalsX + 12, y, { width: totalsWidth / 2 });
      doc.text(value, totalsX, y, { width: totalsWidth - 12, align: "right" });
      y += bold ? 26 : 20;
    };
    totalRow("Subtotal", formatPkr(receipt.subtotal_minor));
    totalRow("Discount", receipt.discount_minor > 0 ? `- ${formatPkr(receipt.discount_minor)}` : formatPkr(0));
    doc.rect(totalsX, y - 4, totalsWidth, 38).fill(colors.night);
    y += 8;
    doc.font("Helvetica-Bold").fontSize(13).fillColor("#FFFFFF");
    doc.text("Total paid", totalsX + 12, y, { width: totalsWidth / 2 });
    doc.text(formatPkr(receipt.total_minor), totalsX, y, { width: totalsWidth - 12, align: "right" });

    const footerY = doc.page.height - 140;
    doc.moveTo(left, footerY).lineTo(right, footerY).lineWidth(0.8).strokeColor(colors.line).stroke();
    doc.font("Helvetica-Bold").fontSize(10).fillColor(colors.ink).text("Thank you for supporting your club.", left, footerY + 14);
    doc.font("Helvetica").fontSize(9).fillColor(colors.muted).text("Payment processed by the NaSCon mock payment gateway. Keep this receipt for returns and refunds.", left, footerY + 30, { width });
    if (signature) {
      doc.font("Helvetica-Bold").fontSize(8).fillColor(colors.muted).text("RECEIPT SIGNATURE (HMAC-SHA256)", left, footerY + 58);
      doc.font("Courier").fontSize(8).fillColor(colors.ink).text(signature, left, footerY + 70, { width });
    }
    doc.end();
  });
}
