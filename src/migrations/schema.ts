// Idempotent schema creation and the table list wiped by reset
export const schemaSql = `
CREATE TABLE IF NOT EXISTS tenants (
  tenant_id TEXT PRIMARY KEY,
  name TEXT NOT NULL,
  logo_url TEXT NOT NULL,
  primary_color TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS sports (
  sport_id TEXT PRIMARY KEY,
  config JSONB NOT NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS leagues (
  league_id TEXT PRIMARY KEY,
  tenant_id TEXT REFERENCES tenants(tenant_id),
  sport_id TEXT NOT NULL REFERENCES sports(sport_id),
  name TEXT NOT NULL,
  config JSONB NOT NULL DEFAULT '{}'
);

CREATE TABLE IF NOT EXISTS clubs (
  club_id TEXT PRIMARY KEY,
  tenant_id TEXT NOT NULL REFERENCES tenants(tenant_id),
  name TEXT NOT NULL,
  profile JSONB NOT NULL DEFAULT '{}'
);

CREATE TABLE IF NOT EXISTS players (
  player_id TEXT PRIMARY KEY,
  tenant_id TEXT NOT NULL REFERENCES tenants(tenant_id),
  club_id TEXT NOT NULL REFERENCES clubs(club_id),
  name TEXT NOT NULL,
  position TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS users (
  user_id TEXT PRIMARY KEY,
  email TEXT NOT NULL UNIQUE,
  password_hash TEXT NOT NULL,
  display_name TEXT NOT NULL,
  role TEXT NOT NULL,
  tenant_id TEXT REFERENCES tenants(tenant_id),
  league_id TEXT REFERENCES leagues(league_id),
  club_id TEXT REFERENCES clubs(club_id),
  player_id TEXT REFERENCES players(player_id)
);

CREATE TABLE IF NOT EXISTS products (
  product_id TEXT PRIMARY KEY,
  tenant_id TEXT NOT NULL REFERENCES tenants(tenant_id),
  club_id TEXT NOT NULL REFERENCES clubs(club_id),
  name TEXT NOT NULL,
  category TEXT NOT NULL
);

CREATE TABLE IF NOT EXISTS variants (
  variant_id TEXT PRIMARY KEY,
  product_id TEXT NOT NULL REFERENCES products(product_id),
  size TEXT NOT NULL,
  color TEXT NOT NULL,
  price_minor INTEGER NOT NULL CHECK (price_minor >= 0),
  stock INTEGER NOT NULL CHECK (stock >= 0),
  reserved INTEGER NOT NULL DEFAULT 0 CHECK (reserved >= 0)
);

CREATE TABLE IF NOT EXISTS discount_codes (
  code TEXT PRIMARY KEY,
  percent INTEGER NOT NULL CHECK (percent BETWEEN 1 AND 100)
);

CREATE TABLE IF NOT EXISTS matches (
  match_id TEXT PRIMARY KEY,
  sport_id TEXT NOT NULL REFERENCES sports(sport_id),
  league_id TEXT,
  home_team_id TEXT NOT NULL,
  away_team_id TEXT NOT NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS match_events (
  event_id TEXT PRIMARY KEY,
  match_id TEXT NOT NULL REFERENCES matches(match_id),
  sequence INTEGER NOT NULL,
  type TEXT NOT NULL,
  payload JSONB NOT NULL,
  signature TEXT NOT NULL,
  request_key TEXT NOT NULL,
  response JSONB NOT NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  UNIQUE (match_id, sequence)
);

CREATE TABLE IF NOT EXISTS orders (
  order_id TEXT PRIMARY KEY,
  customer_id TEXT NOT NULL,
  status TEXT NOT NULL,
  total_minor INTEGER NOT NULL,
  request_key TEXT NOT NULL,
  response JSONB NOT NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS roster_leagues (
  league_id TEXT PRIMARY KEY,
  config JSONB NOT NULL
);

CREATE TABLE IF NOT EXISTS roster_squads (
  squad_id TEXT PRIMARY KEY,
  league_id TEXT NOT NULL,
  data JSONB NOT NULL
);

CREATE TABLE IF NOT EXISTS roster_players (
  player_id TEXT PRIMARY KEY,
  league_id TEXT NOT NULL,
  initial_squad_id TEXT,
  data JSONB NOT NULL
);

CREATE TABLE IF NOT EXISTS roster_audit (
  seq BIGSERIAL PRIMARY KEY,
  audit_id TEXT NOT NULL UNIQUE,
  player_id TEXT NOT NULL,
  league_id TEXT NOT NULL,
  entry JSONB NOT NULL
);

CREATE TABLE IF NOT EXISTS roster_requests (
  request_id TEXT PRIMARY KEY,
  league_id TEXT NOT NULL,
  request_key TEXT NOT NULL,
  response JSONB NOT NULL
);

ALTER TABLE matches ADD COLUMN IF NOT EXISTS scheduled_at TIMESTAMPTZ;
ALTER TABLE matches ADD COLUMN IF NOT EXISTS venue TEXT;

CREATE TABLE IF NOT EXISTS match_pins (
  match_id TEXT PRIMARY KEY REFERENCES matches(match_id),
  product_id TEXT NOT NULL REFERENCES products(product_id)
);

CREATE TABLE IF NOT EXISTS price_changes (
  variant_id TEXT NOT NULL REFERENCES variants(variant_id),
  price_minor INTEGER NOT NULL CHECK (price_minor >= 0),
  effective_from TIMESTAMPTZ NOT NULL,
  PRIMARY KEY (variant_id, effective_from)
);

CREATE TABLE IF NOT EXISTS order_transitions (
  seq BIGSERIAL PRIMARY KEY,
  order_id TEXT NOT NULL REFERENCES orders(order_id),
  from_status TEXT NOT NULL,
  to_status TEXT NOT NULL,
  changed_by TEXT NOT NULL,
  refund_id TEXT,
  changed_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS offline_actions (
  device_id TEXT NOT NULL,
  action_id TEXT NOT NULL,
  result JSONB NOT NULL,
  PRIMARY KEY (device_id, action_id)
);

CREATE TABLE IF NOT EXISTS app_state (
  key TEXT PRIMARY KEY,
  value JSONB NOT NULL
);
`;

export const resetTables = [
  "order_transitions",
  "price_changes",
  "offline_actions",
  "roster_requests",
  "roster_audit",
  "roster_players",
  "roster_squads",
  "roster_leagues",
  "orders",
  "match_pins",
  "match_events",
  "matches",
  "app_state",
  "discount_codes",
  "variants",
  "products",
  "users",
  "players",
  "clubs",
  "leagues",
  "sports",
  "tenants",
];
