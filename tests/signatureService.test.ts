// Signature and drawing-of-lots checks against the Appendix A test vectors
import { describe, expect, it } from "vitest";
import { canonicalJson, lotsKey, signRecord } from "../src/services/signatureService";

describe("signatureService", () => {
  it("matches Appendix A test vector 1", () => {
    const payload = { team_id: "t1", event_type: "goal" };
    expect(canonicalJson(payload)).toBe('{"event_type":"goal","team_id":"t1"}');
    expect(signRecord("evt-1", payload, "demo-salt")).toBe(
      "972a8b558690b19121cc5bea84978f85e8eb15a3735018db36616bab1d7ec501",
    );
  });

  it("matches Appendix A test vector 2", () => {
    expect(lotsKey(42, "lg-1", "t1")).toBe("0613316991ce0ac31e88d6003e3ff4d5e21bb072ac5f81b42c0cdc6598453293");
    expect(lotsKey(42, "lg-1", "t2")).toBe("e3e3a14e22727f936e1f288cf5d02a8a9362b1da13c5432725fc10b2c7955dd9");
    expect(lotsKey(42, "lg-1", "t3")).toBe("c8f28e3c2f1eb6c4f636b4f57050e3362a2b39c07fda9b61742a26dd20397028");
  });

  it("sorts nested keys, keeps array order and leaves non-ASCII unescaped", () => {
    expect(canonicalJson({ b: [3, { z: 1, a: null }], a: "café", c: true })).toBe(
      '{"a":"café","b":[3,{"a":null,"z":1}],"c":true}',
    );
  });

  it("matches the Part II Appendix A stream key vectors with the reference salt", () => {
    const full = { action: "rotate", player_id: "player-alpha-1", status: "active", stream_key: "sk_live_9f83a1b2c3d4e5f6" };
    expect(signRecord("sk_live_9f83a1b2c3d4e5f6", full, "T01D27ad7ffff12e")).toBe(
      "9bd054eb746844b4701c6f158209c315ef2b16f392efd733bdf0715940610289",
    );
    expect(signRecord("sk_live_101", { action: "rotate", player_id: "player-alpha-1" }, "T01D27ad7ffff12e")).toBe(
      "830b24eb2c795c02c54c17516b0e96870f5b65d98d28c2f0a15619ec3e076188",
    );
  });
});
