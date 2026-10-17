// Demo content for the mobile app (extra clubs, fixtures with events, roster, catalogue) layered on the contract baseline
export const demoClubs = [
  {
    club_id: "club-alpha-3",
    tenant_id: "tenant-alpha",
    name: "Alpha Falcons",
    profile: {
      venue: { name: "Falcon Park", lat: 24.9263, lng: 67.1121 },
      social: { x: "@alphafalcons" },
      staff: [{ role: "coach", name: "Nadia Hussain" }, { role: "physio", name: "Omar Farooq" }],
      history: [{ season: "2025", played: 18, won: 7, drawn: 5, lost: 6 }],
    },
  },
  {
    club_id: "club-alpha-4",
    tenant_id: "tenant-alpha",
    name: "Alpha Strikers",
    profile: {
      venue: { name: "Strikers Field", lat: 24.8138, lng: 67.0300 },
      social: { instagram: "@alphastrikers" },
      staff: [{ role: "coach", name: "Kamran Javed" }, { role: "manager", name: "Ayesha Noor" }],
      history: [{ season: "2025", played: 18, won: 5, drawn: 4, lost: 9 }],
    },
  },
];

export const demoLeagueId = "league-alpha-1";

export const demoLeagueTeams = ["club-alpha-1", "club-alpha-2", "club-alpha-3", "club-alpha-4"];

type DemoEvent = [type: string, payload: Record<string, unknown>];

const goal = (team: string): DemoEvent => ["score", { team_id: team, event_type: "goal" }];

export const demoFixtures: {
  match_id: string;
  home: string;
  away: string;
  scheduled_at: string;
  venue: string;
  events: DemoEvent[];
}[] = [
  {
    match_id: "fx-alpha-01",
    home: "club-alpha-1",
    away: "club-alpha-2",
    scheduled_at: "2026-10-10T14:00:00Z",
    venue: "Alpha Arena",
    events: [["match_start", {}], goal("club-alpha-1"), goal("club-alpha-2"), goal("club-alpha-1"), ["match_end", {}]],
  },
  {
    match_id: "fx-alpha-02",
    home: "club-alpha-3",
    away: "club-alpha-4",
    scheduled_at: "2026-10-10T17:00:00Z",
    venue: "Falcon Park",
    events: [["match_start", {}], ["discipline", { team_id: "club-alpha-4", points: -1 }], ["match_end", {}]],
  },
  {
    match_id: "fx-alpha-03",
    home: "club-alpha-1",
    away: "club-alpha-3",
    scheduled_at: "2026-10-17T10:00:00Z",
    venue: "Alpha Arena",
    events: [["match_start", {}], goal("club-alpha-1")],
  },
  { match_id: "fx-alpha-04", home: "club-alpha-2", away: "club-alpha-4", scheduled_at: "2026-10-18T14:00:00Z", venue: "Rovers Ground", events: [] },
  { match_id: "fx-alpha-05", home: "club-alpha-4", away: "club-alpha-1", scheduled_at: "2026-10-24T14:00:00Z", venue: "Strikers Field", events: [] },
  { match_id: "fx-alpha-06", home: "club-alpha-2", away: "club-alpha-3", scheduled_at: "2026-10-24T17:00:00Z", venue: "Rovers Ground", events: [] },
];

export const demoLeagueConfig = {
  teams: demoLeagueTeams,
  fixtures: demoFixtures.map(({ match_id, home, away }) => ({ match_id, home, away })),
  points: { win: 3, draw: 1, loss: 0 },
  tie_break_order: ["h2h_points", "h2h_diff", "overall_diff", "scored", "fair_play", "draw_lots"],
  qualification_spots: 2,
  lots_seed: 42,
};

export const demoPins = [{ match_id: "fx-alpha-03", product_id: "prod-jersey-001" }];

export const demoRosterLeague = {
  league_id: demoLeagueId,
  tenant_id: "tenant-alpha",
  sport_id: "football",
  transfer_window: { open: "2026-01-01", close: "2026-12-31" },
  max_squad_size: 25,
  required_positions: { gk: 1 },
  matches_in_progress: [],
};

const squadNames: Record<string, string> = {
  "club-alpha-1": "Alpha United",
  "club-alpha-2": "Alpha Rovers",
  "club-alpha-3": "Alpha Falcons",
  "club-alpha-4": "Alpha Strikers",
};

export const demoSquads = demoLeagueTeams.map((clubId) => ({
  squad_id: clubId,
  league_id: demoLeagueId,
  club_id: clubId,
  tenant_id: "tenant-alpha",
  name: squadNames[clubId],
}));

export const demoRosterPlayers: { player_id: string; name: string; position: string; squad_id: string; role: string }[] = [
  { player_id: "player-alpha-1", name: "Ali Raza", position: "gk", squad_id: "club-alpha-1", role: "captain" },
  { player_id: "pl-a1-02", name: "Hassan Ali", position: "gk", squad_id: "club-alpha-1", role: "substitute" },
  { player_id: "pl-a1-03", name: "Zain Abbas", position: "df", squad_id: "club-alpha-1", role: "vice_captain" },
  { player_id: "pl-a1-04", name: "Faisal Mehmood", position: "mf", squad_id: "club-alpha-1", role: "starter" },
  { player_id: "pl-a1-05", name: "Saad Akhtar", position: "fw", squad_id: "club-alpha-1", role: "starter" },
  { player_id: "player-alpha-2", name: "Bilal Khan", position: "gk", squad_id: "club-alpha-2", role: "captain" },
  { player_id: "pl-a2-02", name: "Rehan Shah", position: "fw", squad_id: "club-alpha-2", role: "starter" },
  { player_id: "pl-a3-01", name: "Junaid Iqbal", position: "gk", squad_id: "club-alpha-3", role: "captain" },
  { player_id: "pl-a3-02", name: "Ahmed Raza", position: "df", squad_id: "club-alpha-3", role: "starter" },
  { player_id: "pl-a4-01", name: "Taha Siddiqui", position: "gk", squad_id: "club-alpha-4", role: "captain" },
  { player_id: "pl-a4-02", name: "Usman Ghani", position: "mf", squad_id: "club-alpha-4", role: "starter" },
];

export const demoProducts = [
  { product_id: "prod-scarf-001", tenant_id: "tenant-alpha", club_id: "club-alpha-1", name: "Alpha United Scarf", category: "accessories" },
  { product_id: "prod-wallpaper-001", tenant_id: "tenant-alpha", club_id: "club-alpha-1", name: "Matchday Phone Wallpaper", category: "digital" },
];

export const demoVariants = [
  { variant_id: "var-scarf-001-OS", product_id: "prod-scarf-001", size: "One size", color: "Blue", price_minor: 150000, stock: 20 },
  { variant_id: "var-wallpaper-001-HD", product_id: "prod-wallpaper-001", size: "HD", color: "Digital", price_minor: 20000, stock: 999 },
];
