// Read-only public view models for the Guest Web Player: match, co-stream, player and club pages
import { pool } from "../config/db";
import { ApiError } from "../middleware/errorHandler";
import { getScore } from "./eventService";
import { teamNames } from "./homeService";
import { playbackUrl } from "./streamKeyService";

const defaultMerchProduct = "prod-jersey-001";

async function pinnedMerch(productId: string | null): Promise<Record<string, unknown> | null> {
  if (!productId) return null;
  const product = await pool.query("SELECT product_id, name FROM products WHERE product_id = $1", [productId]);
  if (product.rowCount === 0) return null;
  const variants = await pool.query("SELECT variant_id, size, price_minor, stock FROM variants WHERE product_id = $1 ORDER BY variant_id", [productId]);
  return { ...product.rows[0], variants: variants.rows };
}

async function pinnedProductId(matchId: string): Promise<string | null> {
  const pin = await pool.query("SELECT product_id FROM match_pins WHERE match_id = $1", [matchId]);
  return pin.rows[0]?.product_id ?? null;
}

async function liveStreamFor(clubIds: string[]): Promise<string | null> {
  const key = await pool.query(
    `SELECT sk.stream_key FROM stream_keys sk JOIN players p ON p.player_id = sk.player_id
     WHERE sk.status = 'active' AND p.club_id = ANY($1) ORDER BY sk.created_at DESC LIMIT 1`,
    [clubIds],
  );
  return key.rowCount === 0 ? null : playbackUrl(key.rows[0].stream_key);
}

export async function guestMatchView(matchId: string): Promise<Record<string, unknown>> {
  const score = await getScore(matchId);
  const names = await teamNames([score.home.team_id, score.away.team_id]);
  return {
    match_id: matchId,
    status: score.status,
    home: { team_id: score.home.team_id, name: names[score.home.team_id] ?? score.home.team_id, score: score.home.score },
    away: { team_id: score.away.team_id, name: names[score.away.team_id] ?? score.away.team_id, score: score.away.score },
    score_text: `${score.home.score} - ${score.away.score}`,
    playback_url: await liveStreamFor([score.home.team_id, score.away.team_id]),
    chat_room_id: `chat-${matchId}`,
    pinned_merch: await pinnedMerch(await pinnedProductId(matchId)),
  };
}

export async function guestCostreamView(sessionId: string): Promise<Record<string, unknown>> {
  const session = await pool.query("SELECT state FROM costream_sessions WHERE session_id = $1", [sessionId]);
  if (session.rowCount === 0) throw new ApiError(404, "STREAM_NOT_FOUND", `Co-stream ${sessionId} does not exist.`, { session_id: sessionId });
  const state = session.rows[0].state;
  return { ...state, playback_url: state.composite_playback_url, pinned_merch: await pinnedMerch(defaultMerchProduct) };
}

export async function guestPlayerView(playerId: string): Promise<Record<string, unknown>> {
  const player = await pool.query(
    "SELECT p.player_id, p.name, p.position, p.club_id, c.name AS club_name FROM players p JOIN clubs c ON c.club_id = p.club_id WHERE p.player_id = $1",
    [playerId],
  );
  if (player.rowCount === 0) throw new ApiError(404, "PLAYER_NOT_FOUND", `Player ${playerId} does not exist.`, { player_id: playerId });
  const followers = await pool.query("SELECT count(*)::int AS total FROM follows WHERE athlete_id = $1", [playerId]);
  return { ...player.rows[0], followers: followers.rows[0].total };
}

export async function guestClubView(clubId: string): Promise<Record<string, unknown>> {
  const club = await pool.query("SELECT club_id, name, profile FROM clubs WHERE club_id = $1", [clubId]);
  if (club.rowCount === 0) throw new ApiError(404, "CLUB_NOT_FOUND", `Club ${clubId} does not exist.`, { club_id: clubId });
  const players = await pool.query("SELECT player_id, name, position FROM players WHERE club_id = $1 ORDER BY name", [clubId]);
  return { club_id: clubId, name: club.rows[0].name, venue: club.rows[0].profile?.venue?.name ?? null, players: players.rows };
}
