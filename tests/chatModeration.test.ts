// Pure moderation rule checks: leetspeak masking, flood and per-batch rate rules, dedup ordering
import { describe, expect, it } from "vitest";
import { isFlood, isProfane, maskProfanity, moderateBatch } from "../src/services/chatModeration";

describe("chatModeration", () => {
  it("normalizes leetspeak and separators against the dictionary", () => {
    for (const word of ["b@d_w0rd", "bad_word", "p.0.r.n", "p0rn", "s!c@m", "sc@m", "f*u*c*k", "a$$h0le", "sh1t", "BITCH", "idiot_spam"]) {
      expect(isProfane(word), word).toBe(true);
    }
    for (const word of ["Clean", "now!", "GOAL!", "scamper", "commentary"]) expect(isProfane(word), word).toBe(false);
  });

  it("masks tokens in place and keeps trailing punctuation", () => {
    expect(maskProfanity("Watch this illegal stream b@d_w0rd now!")).toEqual({ text: "Watch this illegal stream *** now!", flagged: true });
    expect(maskProfanity("what a sc@m!").text).toBe("what a ***!");
    expect(maskProfanity("zero​width b​adword").text).toBe("zero​width ***");
    expect(maskProfanity("Clean sports commentary")).toEqual({ text: "Clean sports commentary", flagged: false });
  });

  it("detects floods by repeated characters or punctuation runs", () => {
    expect(isFlood("GOAL! AAAA!!!")).toBe(true);
    expect(isFlood("goooooal")).toBe(true);
    expect(isFlood("aaAA")).toBe(true);
    expect(isFlood("what???")).toBe(true);
    expect(isFlood("GOAL!!")).toBe(false);
    expect(isFlood("Nice    pass")).toBe(false);
  });

  it("reproduces the contract example and dedupes sanctions in violation order", () => {
    const outcome = moderateBatch([
      { message_id: "msg-1", sender: "user-guest-1", text: "Clean sports commentary" },
      { message_id: "msg-2", sender: "user-spammer", text: "Watch this illegal stream b@d_w0rd now!" },
      { message_id: "msg-3", sender: "user-flooder", text: "GOAL! AAAA!!!" },
      { message_id: "msg-4", sender: "user-spammer", text: "p0rn" },
    ]);
    expect(outcome.filtered.map((message) => message.message_id)).toEqual(["msg-1", "msg-2", "msg-4"]);
    expect(outcome.filtered[1]).toEqual({
      message_id: "msg-2",
      sender: "user-spammer",
      text: "Watch this illegal stream *** now!",
      flagged: true,
      reason: "profanity_leetspeak",
    });
    expect(outcome.kicked).toEqual(["user-spammer"]);
    expect(outcome.muted).toEqual(["user-flooder"]);
    expect(outcome.flaggedCount).toBe(3);
  });

  it("blocks a sender's fourth message in one batch as rate limited", () => {
    const messages = [1, 2, 3, 4].map((n) => ({ message_id: `m${n}`, sender: "fast", text: `hello ${n}` }));
    const outcome = moderateBatch(messages);
    expect(outcome.filtered).toHaveLength(3);
    expect(outcome.blocked[0]).toMatchObject({ message_id: "m4", reason: "rate_limit_exceeded" });
    expect(outcome.muted).toEqual(["fast"]);
  });
});
