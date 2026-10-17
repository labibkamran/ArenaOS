// Self-built mock payment gateway: authorize, capture, void and refund keyed by test tokens
import { randomUUID } from "crypto";

export type GatewayResult =
  | { ok: true; authorization_id: string; capture_id: string }
  | { ok: false; code: "PAYMENT_DECLINED" | "PAYMENT_CAPTURE_FAILED"; authorization_id: string | null; voided: boolean };

function shortId(prefix: string): string {
  return `${prefix}_${randomUUID().replace(/-/g, "").slice(0, 12)}`;
}

export function chargeWithMockGateway(token: string): GatewayResult {
  if (token !== "tok_success" && token !== "tok_capture_fail") {
    return { ok: false, code: "PAYMENT_DECLINED", authorization_id: null, voided: false };
  }
  const authorizationId = shortId("auth");
  if (token === "tok_capture_fail") return { ok: false, code: "PAYMENT_CAPTURE_FAILED", authorization_id: authorizationId, voided: true };
  return { ok: true, authorization_id: authorizationId, capture_id: shortId("cap") };
}

export function refundWithMockGateway(captureId: string): { refund_id: string; capture_id: string; state: "refunded" } {
  return { refund_id: shortId("ref"), capture_id: captureId, state: "refunded" };
}
