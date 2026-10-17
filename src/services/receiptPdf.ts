// Server-side PDF receipt rendering with pdfkit, returned as a Buffer
import PDFDocument from "pdfkit";
import { formatPkr, ReceiptPayload } from "./orderPricing";

export function renderReceiptPdf(receipt: ReceiptPayload): Promise<Buffer> {
  return new Promise((resolve, reject) => {
    const doc = new PDFDocument({ size: "A5", margin: 40 });
    const chunks: Buffer[] = [];
    doc.on("data", (chunk: Buffer) => chunks.push(chunk));
    doc.on("end", () => resolve(Buffer.concat(chunks)));
    doc.on("error", reject);

    doc.fontSize(18).text("Payment Receipt");
    doc.moveDown().fontSize(11);
    doc.text(`Order: ${receipt.order_id}`);
    doc.text(`Customer: ${receipt.customer_id}`);
    doc.text(`Paid at: ${receipt.paid_at}`);
    doc.moveDown();
    for (const item of receipt.items) {
      doc.text(`${item.variant_id} x ${item.quantity} @ ${formatPkr(item.unit_price_minor)}`);
    }
    doc.moveDown();
    doc.text(`Subtotal: ${formatPkr(receipt.subtotal_minor)}`);
    doc.text(`Discount: ${formatPkr(receipt.discount_minor)}`);
    doc.fontSize(13).text(`Total: ${formatPkr(receipt.total_minor)}`);
    doc.end();
  });
}
