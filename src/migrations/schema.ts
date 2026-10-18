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

CREATE TABLE IF NOT EXISTS stream_keys (
  stream_key TEXT PRIMARY KEY,
  player_id TEXT NOT NULL REFERENCES players(player_id),
  label TEXT NOT NULL,
  status TEXT NOT NULL CHECK (status IN ('active', 'revoked')),
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  revoked_at TIMESTAMPTZ
);
CREATE UNIQUE INDEX IF NOT EXISTS stream_keys_one_active ON stream_keys (player_id) WHERE status = 'active';

CREATE TABLE IF NOT EXISTS costream_sessions (
  session_id TEXT PRIMARY KEY,
  request_key TEXT NOT NULL,
  state JSONB NOT NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

ALTER TABLE costream_sessions ADD COLUMN IF NOT EXISTS controls JSONB NOT NULL DEFAULT '{}';

CREATE TABLE IF NOT EXISTS qr_codes (
  entity_id TEXT PRIMARY KEY,
  short_code TEXT NOT NULL UNIQUE,
  scan_count INTEGER NOT NULL DEFAULT 0
);

CREATE TABLE IF NOT EXISTS qr_scan_buckets (
  entity_id TEXT NOT NULL REFERENCES qr_codes(entity_id),
  device_family TEXT NOT NULL CHECK (device_family IN ('mobile', 'desktop')),
  hour_bucket TIMESTAMPTZ NOT NULL,
  scans INTEGER NOT NULL DEFAULT 0,
  PRIMARY KEY (entity_id, device_family, hour_bucket)
);

CREATE TABLE IF NOT EXISTS guest_tokens (
  guest_token TEXT PRIMARY KEY,
  status TEXT NOT NULL DEFAULT 'active' CHECK (status IN ('active', 'merged', 'wiped')),
  merged_user_id TEXT,
  merge_key TEXT,
  merge_response JSONB,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  expires_at TIMESTAMPTZ NOT NULL DEFAULT now() + interval '12 hours'
);

CREATE TABLE IF NOT EXISTS guest_cart_items (
  guest_token TEXT NOT NULL REFERENCES guest_tokens(guest_token) ON DELETE CASCADE,
  variant_id TEXT NOT NULL REFERENCES variants(variant_id),
  quantity INTEGER NOT NULL CHECK (quantity > 0),
  PRIMARY KEY (guest_token, variant_id)
);

CREATE TABLE IF NOT EXISTS cart_items (
  user_id TEXT NOT NULL,
  variant_id TEXT NOT NULL REFERENCES variants(variant_id),
  quantity INTEGER NOT NULL CHECK (quantity > 0),
  PRIMARY KEY (user_id, variant_id)
);

CREATE TABLE IF NOT EXISTS chat_sanctions (
  chat_room_id TEXT NOT NULL,
  user_id TEXT NOT NULL,
  kind TEXT NOT NULL CHECK (kind IN ('kicked', 'muted')),
  reason TEXT NOT NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  PRIMARY KEY (chat_room_id, user_id, kind)
);

CREATE TABLE IF NOT EXISTS chat_messages (
  chat_room_id TEXT NOT NULL,
  sequence INTEGER NOT NULL,
  message_id TEXT NOT NULL,
  sender TEXT NOT NULL,
  text TEXT NOT NULL,
  flagged BOOLEAN NOT NULL,
  reason TEXT,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  PRIMARY KEY (chat_room_id, sequence),
  UNIQUE (chat_room_id, message_id)
);

CREATE TABLE IF NOT EXISTS notification_dlq (
  dlq_id BIGSERIAL PRIMARY KEY,
  event_id TEXT NOT NULL UNIQUE,
  channel TEXT NOT NULL,
  payload JSONB NOT NULL,
  attempts INTEGER NOT NULL,
  last_error TEXT NOT NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS vod_recordings (
  vod_id BIGSERIAL PRIMARY KEY,
  stream_key TEXT NOT NULL,
  player_id TEXT NOT NULL REFERENCES players(player_id),
  object_key TEXT NOT NULL UNIQUE,
  bytes BIGINT NOT NULL,
  recorded_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS follows (
  follower_id TEXT NOT NULL,
  athlete_id TEXT NOT NULL REFERENCES players(player_id),
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  PRIMARY KEY (follower_id, athlete_id)
);
`;

export const resetTables = [
  "vod_recordings",
  "follows",
  "notification_dlq",
  "chat_messages",
  "chat_sanctions",
  "cart_items",
  "guest_cart_items",
  "guest_tokens",
  "qr_scan_buckets",
  "qr_codes",
  "costream_sessions",
  "stream_keys",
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
