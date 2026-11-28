// Dynamic QR deep links: stable short codes, state-dependent target routes, privacy-safe scan telemetry (FR-4.1)
import { createHash } from "crypto";
import { pool } from "../config/db";
import { env } from "../config/env";
import { ApiError } from "../middleware/errorHandler";
import { getScore } from "./eventService";
import { onAnyMatchChanged } from "./liveHub";
import { signLive } from "./signatureService";

type EntityType = "match" | "player" | "club" | "costream";

interface QrEntry {
  entityId: string;
  entityType: EntityType;
  entityStatus: string;
  shortCode: string;
  scanCount: number;
}

const cache = new Map<string, Promise<QrEntry>>();
let scansTotal = 0;

onAnyMatchChanged((matchId) => cache.delete(matchId));

export function forgetQrEntity(entityId: string): void {
  cache.delete(entityId);
}

export function clearQrCache(): void {
  cache.clear();
  scansTotal = 0;
}

export function qrScansTotal(): number {
  return scansTotal;
}

export function targetRoute(type: EntityType, entityId: string, status: string): string {
  if (type === "player") return `/web/players/${entityId}`;
  if (type === "club") return `/web/clubs/${entityId}`;
  if (type === "costream") return `/web/costream/${entityId}`;
  if (status === "upcoming") return `/web/matches/${entityId}/preview`;
  if (status === "in_progress") return `/web/matches/${entityId}/live`;
  if (status === "completed") return `/web/matches/${entityId}/vod`;
  return `/web/matches/${entityId}/notice?state=${status}`;
}

export function deviceFamily(userAgent: string | undefined): "mobile" | "desktop" {
  return /mobi|android|iphone|ipad|ipod/i.test(userAgent ?? "") ? "mobile" : "desktop";
}

async function lookupEntity(entityId: string): Promise<{ type: EntityType; status: string } | null> {
  const found = await pool.query(
    `SELECT 'match' AS type, NULL::jsonb AS state FROM matches WHERE match_id = $1
     UNION ALL SELECT 'player', NULL FROM players WHERE player_id = $1
     UNION ALL SELECT 'club', NULL FROM clubs WHERE club_id = $1
     UNION ALL SELECT 'costream', state FROM costream_sessions WHERE session_id = $1
     LIMIT 1`,
    [entityId],
  );
  if (found.rowCount === 0) return null;
  const { type, state } = found.rows[0] as { type: EntityType; state: { status: string } | null };
  if (type === "match") return { type, status: (await getScore(entityId)).status };
  if (type === "costream") return { type, status: state?.status ?? "active" };
  return { type, status: "active" };
}

function loadEntry(entityId: string): Promise<QrEntry> {
  const cached = cache.get(entityId);
  if (cached) return cached;
  const pending = fetchEntry(entityId);
  cache.set(entityId, pending);
  pending.catch(() => cache.delete(entityId));
  return pending;
}

async function fetchEntry(entityId: string): Promise<QrEntry> {
  const entity = await lookupEntity(entityId);
  if (!entity) throw new ApiError(404, "QR_NOT_FOUND", `No dynamic QR mapping for ${entityId}.`, { entity_id: entityId });
  const generated = `q-${createHash("sha256").update(entityId, "utf8").digest("hex").slice(0, 10)}`;
  await pool.query("INSERT INTO qr_codes (entity_id, short_code) VALUES ($1, $2) ON CONFLICT (entity_id) DO NOTHING", [entityId, generated]);
  const mapping = await pool.query("SELECT short_code, scan_count FROM qr_codes WHERE entity_id = $1", [entityId]);
  const entry: QrEntry = {
    entityId,
    entityType: entity.type,
    entityStatus: entity.status,
    shortCode: mapping.rows[0].short_code,
    scanCount: mapping.rows[0].scan_count,
  };
  return entry;
}

async function recordScan(entry: QrEntry, userAgent: string | undefined): Promise<void> {
  const updated = await pool.query("UPDATE qr_codes SET scan_count = scan_count + 1 WHERE entity_id = $1 RETURNING scan_count", [entry.entityId]);
  entry.scanCount = updated.rows[0].scan_count;
  scansTotal += 1;
  await pool.query(
    `INSERT INTO qr_scan_buckets (entity_id, device_family, hour_bucket, scans) VALUES ($1, $2, date_trunc('hour', now() AT TIME ZONE 'UTC'), 1)
     ON CONFLICT (entity_id, device_family, hour_bucket) DO UPDATE SET scans = qr_scan_buckets.scans + 1`,
    [entry.entityId, deviceFamily(userAgent)],
  );
}

function shortUrl(shortCode: string): string {
  return `http://${env.publicHost}:8080/q/${shortCode}`;
}

function describe(entry: QrEntry): Record<string, unknown> {
  const url = shortUrl(entry.shortCode);
  const route = targetRoute(entry.entityType, entry.entityId, entry.entityStatus);
  const exportBase = `http://${env.publicHost}:8080/audit/v1/qr/${entry.entityId}/export`;
  return {
    entity_id: entry.entityId,
    entity_type: entry.entityType,
    entity_status: entry.entityStatus,
    short_url: url,
    target_route: route,
    deep_link_uri: `arenaos://entity/${entry.entityId}`,
    scan_count: entry.scanCount,
    export_formats: { svg: `${exportBase}.svg`, png: `${exportBase}.png`, pdf: `${exportBase}.pdf` },
    signature: signLive(entry.entityId, { entity_id: entry.entityId, short_url: url, target_route: route }),
  };
}

export async function resolveQr(entityId: string, options: { inspect: boolean; userAgent?: string }): Promise<Record<string, unknown>> {
  const entry = await loadEntry(entityId);
  if (!options.inspect) await recordScan(entry, options.userAgent);
  return describe(entry);
}

export async function scanShortCode(shortCode: string, userAgent: string | undefined): Promise<Record<string, unknown>> {
  const mapping = await pool.query("SELECT entity_id FROM qr_codes WHERE short_code = $1", [shortCode]);
  if (mapping.rowCount === 0) throw new ApiError(404, "QR_NOT_FOUND", `No dynamic QR mapping for short code ${shortCode}.`, { short_code: shortCode });
  return resolveQr(mapping.rows[0].entity_id, { inspect: false, userAgent });
}

export async function resolveShortCode(shortCode: string, userAgent: string | undefined): Promise<string> {
  return (await scanShortCode(shortCode, userAgent)).target_route as string;
}

export async function qrShortUrl(entityId: string): Promise<string> {
  return shortUrl((await loadEntry(entityId)).shortCode);
}
