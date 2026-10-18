// Pure co-stream rule checks: ordered validation, layout capacity and deterministic host-drop handoff
import { describe, expect, it } from "vitest";
import { checkSessionRules, planSession } from "../src/services/costreamService";
import { costreamSchema } from "../src/validators/costreamValidator";

const four = ["player-alpha-1", "player-alpha-2", "player-beta-1", "player-beta-2"];
const known = new Set([...four, "player-x"]);
const request = (overrides: Record<string, unknown> = {}) =>
  costreamSchema.parse({ session_id: "cs-session-101", host_player_id: "player-alpha-1", participants: four, ...overrides });
const codeOf = (fn: () => void) => {
  try {
    fn();
    return null;
  } catch (error) {
    return (error as { code: string }).code;
  }
};

describe("costream rules", () => {
  it("hands off to the next participant in array order", () => {
    expect(planSession(request({ simulate_host_drop: true }))).toMatchObject({
      status: "active",
      active_host: "player-alpha-2",
      handoff_occurred: true,
      participant_count: 3,
      active_participants: ["player-alpha-2", "player-beta-1", "player-beta-2"],
      layout: "grid_4",
      composite_playback_url: "http://localhost:8888/costream/cs-session-101/index.m3u8",
      chat_room_id: "chat-cs-session-101",
    });
  });

  it("keeps the host without a drop and terminates a solo drop", () => {
    expect(planSession(request())).toMatchObject({ active_host: "player-alpha-1", handoff_occurred: false, participant_count: 4 });
    expect(planSession(request({ participants: ["player-alpha-1"], layout: "solo", simulate_host_drop: true }))).toMatchObject({
      status: "terminated",
      active_host: null,
      handoff_occurred: false,
      participant_count: 0,
      active_participants: [],
    });
  });

  it("checks existence, membership, capacity, then layout in that order", () => {
    expect(codeOf(() => checkSessionRules(request({ participants: [...four, "player-zz"] }), known))).toBe("PLAYER_NOT_FOUND");
    expect(codeOf(() => checkSessionRules(request({ host_player_id: "player-x" }), known))).toBe("VALIDATION_ERROR");
    expect(codeOf(() => checkSessionRules(request({ participants: [...four, "player-x"], layout: "solo" }), known))).toBe("COSTREAM_SESSION_FULL");
    expect(codeOf(() => checkSessionRules(request({ layout: "grid_2" }), known))).toBe("UNSUPPORTED_LAYOUT");
    expect(codeOf(() => checkSessionRules(request({ layout: "grid_2", participants: four.slice(0, 3), simulate_host_drop: true }), known))).toBeNull();
    expect(codeOf(() => checkSessionRules(request({ layout: "solo", participants: four.slice(0, 2), simulate_host_drop: true }), known))).toBeNull();
  });

  it("rejects duplicate participants and unknown layouts at schema level", () => {
    expect(costreamSchema.safeParse({ session_id: "s", host_player_id: "a", participants: ["a", "a"] }).success).toBe(false);
    expect(costreamSchema.safeParse({ session_id: "s", host_player_id: "a", participants: ["a"], layout: "grid_9" }).success).toBe(false);
    expect(costreamSchema.safeParse({ session_id: "s", host_player_id: "a", participants: [] }).success).toBe(false);
  });
});
