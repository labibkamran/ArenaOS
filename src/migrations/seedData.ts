// Baseline records recreated by every reset (exact ids from the Part I contract)
export const fullTieBreakOrder = ["h2h_points", "h2h_diff", "overall_diff", "scored", "fair_play", "draw_lots"];

export const seedSports = [
  {
    sport_id: "football",
    name: "Football",
    scoring_model: "event",
    periods: { count: 2, duration_minutes: 45 },
    scoring_events: { goal: { points: 1 } },
    draw_allowed: true,
    overtime: { policy: "none" },
    tie_break_order: fullTieBreakOrder,
    roster: { min_squad_size: 11, max_squad_size: 25, required_positions: { gk: 1 } },
  },
  {
    sport_id: "basketball",
    name: "Basketball",
    scoring_model: "event",
    periods: { count: 4, duration_minutes: 12 },
    scoring_events: { free_throw: { points: 1 }, two_pointer: { points: 2 }, three_pointer: { points: 3 } },
    draw_allowed: false,
    overtime: { policy: "extra_time", duration_minutes: 5 },
    tie_break_order: fullTieBreakOrder,
    roster: { min_squad_size: 5, max_squad_size: 15, required_positions: {} },
  },
  {
    sport_id: "cricket",
    name: "Cricket",
    scoring_model: "innings",
    periods: { innings_per_team: 1, overs_per_innings: 20, balls_per_over: 6, wickets_per_innings: 10 },
    scoring_events: {
      dot_ball: { runs: 0, legal_ball: true, wicket: false },
      single: { runs: 1, legal_ball: true, wicket: false },
      two: { runs: 2, legal_ball: true, wicket: false },
      four: { runs: 4, legal_ball: true, wicket: false },
      six: { runs: 6, legal_ball: true, wicket: false },
      wide: { runs: 1, legal_ball: false, wicket: false },
      no_ball: { runs: 1, legal_ball: false, wicket: false },
      wicket: { runs: 0, legal_ball: true, wicket: true },
    },
    draw_allowed: true,
    overtime: { policy: "super_over" },
    tie_break_order: fullTieBreakOrder,
    roster: { min_squad_size: 11, max_squad_size: 18, required_positions: { wicketkeeper: 1 } },
  },
  {
    sport_id: "esports",
    name: "Esports",
    scoring_model: "round",
    periods: { best_of: 3 },
    scoring_events: { round_win: { rounds: 1 } },
    draw_allowed: false,
    overtime: { policy: "none" },
    tie_break_order: fullTieBreakOrder,
    roster: { min_squad_size: 5, max_squad_size: 8, required_positions: {} },
  },
];

export const seedTenants = [
  { tenant_id: "tenant-alpha", name: "Alpha Sports", logo_url: "/assets/tenant-alpha.png", primary_color: "#1E5AA8" },
  { tenant_id: "tenant-beta", name: "Beta Athletics", logo_url: "/assets/tenant-beta.png", primary_color: "#B3261E" },
];

export const seedLeagues = [
  { league_id: "league-alpha-1", tenant_id: "tenant-alpha", sport_id: "football", name: "Alpha Premier League" },
  { league_id: "league-alpha-2", tenant_id: "tenant-alpha", sport_id: "basketball", name: "Alpha Hoops League" },
  { league_id: "league-beta-1", tenant_id: "tenant-beta", sport_id: "football", name: "Beta Championship" },
];

export const seedClubs = [
  {
    club_id: "club-alpha-1",
    tenant_id: "tenant-alpha",
    name: "Alpha United",
    profile: {
      venue: { name: "Alpha Arena", lat: 24.8607, lng: 67.0011 },
      social: { x: "@alphaunited", instagram: "@alphaunited" },
      staff: [
        { role: "coach", name: "Imran Siddiqui" },
        { role: "manager", name: "Sara Malik" },
        { role: "physio", name: "Hamza Qureshi" },
      ],
      history: [{ season: "2025", played: 18, won: 11, drawn: 4, lost: 3 }],
    },
  },
  {
    club_id: "club-alpha-2",
    tenant_id: "tenant-alpha",
    name: "Alpha Rovers",
    profile: {
      venue: { name: "Rovers Ground", lat: 24.9056, lng: 67.0822 },
      social: { x: "@alpharovers" },
      staff: [{ role: "coach", name: "Bilal Ahmed" }],
      history: [],
    },
  },
  {
    club_id: "club-beta-1",
    tenant_id: "tenant-beta",
    name: "Beta City",
    profile: {
      venue: { name: "Beta Stadium", lat: 31.5204, lng: 74.3587 },
      social: { x: "@betacity" },
      staff: [{ role: "coach", name: "Usman Tariq" }],
      history: [],
    },
  },
];

export const seedPlayers = [
  { player_id: "player-alpha-1", tenant_id: "tenant-alpha", club_id: "club-alpha-1", name: "Ali Raza", position: "gk" },
  { player_id: "player-alpha-2", tenant_id: "tenant-alpha", club_id: "club-alpha-2", name: "Bilal Khan", position: "df" },
  { player_id: "player-beta-1", tenant_id: "tenant-beta", club_id: "club-beta-1", name: "Danish Iqbal", position: "fw" },
  { player_id: "player-beta-2", tenant_id: "tenant-beta", club_id: "club-beta-1", name: "Faisal Mehmood", position: "mf" },
];

export const demoPassword = "ArenaOS@26";

export const seedUsers = [
  { user_id: "user-admin", email: "admin@arenaos.test", display_name: "Platform Admin", role: "super_admin", tenant_id: null, league_id: null, club_id: null, player_id: null },
  { user_id: "user-organizer", email: "organizer@arenaos.test", display_name: "League Organizer", role: "league_organizer", tenant_id: "tenant-alpha", league_id: "league-alpha-1", club_id: null, player_id: null },
  { user_id: "user-manager", email: "manager@arenaos.test", display_name: "Club Manager", role: "club_manager", tenant_id: "tenant-alpha", league_id: null, club_id: "club-alpha-1", player_id: null },
  { user_id: "user-player", email: "player@arenaos.test", display_name: "Ali Raza", role: "player", tenant_id: "tenant-alpha", league_id: null, club_id: "club-alpha-1", player_id: "player-alpha-1" },
  { user_id: "user-viewer", email: "viewer@arenaos.test", display_name: "General Viewer", role: "viewer", tenant_id: "tenant-alpha", league_id: null, club_id: null, player_id: null },
];

export const seedProducts = [
  { product_id: "prod-jersey-001", tenant_id: "tenant-alpha", club_id: "club-alpha-1", name: "Alpha United Home Jersey", category: "apparel" },
];

export const defaultStock: Record<string, number> = { "var-jersey-001-M": 1, "var-jersey-001-L": 5 };

export const seedVariants = [
  { variant_id: "var-jersey-001-M", product_id: "prod-jersey-001", size: "M", color: "Blue", price_minor: 450000 },
  { variant_id: "var-jersey-001-L", product_id: "prod-jersey-001", size: "L", color: "Blue", price_minor: 450000 },
];

export const seedDiscountCodes = [{ code: "WELCOME10", percent: 10 }];
