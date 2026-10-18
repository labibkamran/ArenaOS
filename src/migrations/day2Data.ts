// Part II baseline seeded by every reset: match-m1, default QR mappings and the read-only guest token
export const day2Match = {
  match_id: "match-m1",
  home: "club-alpha-1",
  away: "club-alpha-2",
  scheduled_at: "2026-10-18T10:00:00Z",
  venue: "Alpha Arena",
  events: [
    ["match_start", {}],
    ["score", { team_id: "club-alpha-1", event_type: "goal" }],
  ] as [string, Record<string, unknown>][],
};

export const day2Pin = { match_id: "match-m1", product_id: "prod-jersey-001" };

export const day2QrCodes = [
  { entity_id: "match-m1", short_code: "m1-live" },
  { entity_id: "player-alpha-1", short_code: "p-alpha-1" },
  { entity_id: "club-alpha-1", short_code: "c-alpha-1" },
];

export const day2GuestTokens = [{ guest_token: "guest_anon_tok_7721" }];
