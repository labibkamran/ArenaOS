// Store checks: discount math, PKR formatting, mock gateway outcomes and PDF receipt rendering
import { describe, expect, it } from "vitest";
import { formatPkr, priceOrder, utcTimestamp } from "../src/services/orderPricing";
import { chargeWithMockGateway } from "../src/services/paymentGateway";
import { renderReceiptPdf } from "../src/services/receiptPdf";

describe("orderPricing", () => {
  it("floors a 10% discount on the subtotal", () => {
    expect(priceOrder([{ variant_id: "v", quantity: 3, unit_price_minor: 333 }], 10)).toEqual({
      subtotal_minor: 999,
      discount_minor: 99,
      total_minor: 900,
    });
    expect(priceOrder([{ variant_id: "v", quantity: 1, unit_price_minor: 450000 }], 0).total_minor).toBe(450000);
  });

  it("formats PKR in major units without thousands separators and timestamps without millis", () => {
    expect(formatPkr(450000)).toBe("PKR 4500.00");
    expect(formatPkr(405000)).toBe("PKR 4050.00");
    expect(utcTimestamp(new Date("2026-10-17T11:20:05.123Z"))).toBe("2026-10-17T11:20:05Z");
  });
});

describe("mock payment gateway", () => {
  it("captures tok_success, declines tok_declined and voids tok_capture_fail", () => {
    expect(chargeWithMockGateway("tok_success")).toMatchObject({ ok: true });
    expect(chargeWithMockGateway("tok_declined")).toMatchObject({ ok: false, code: "PAYMENT_DECLINED" });
    expect(chargeWithMockGateway("tok_capture_fail")).toMatchObject({ ok: false, code: "PAYMENT_CAPTURE_FAILED", voided: true });
  });
});

describe("renderReceiptPdf", () => {
  it("produces a PDF document", async () => {
    const pdf = await renderReceiptPdf({
      order_id: "ord-001",
      customer_id: "cust-<script>",
      items: [{ variant_id: "var-jersey-001-M", quantity: 1, unit_price_minor: 450000 }],
      subtotal_minor: 450000,
      discount_minor: 0,
      total_minor: 450000,
      currency: "PKR",
      paid_at: "2026-10-17T11:20:05Z",
    });
    expect(pdf.subarray(0, 4).toString()).toBe("%PDF");
  });
});
