// Stream recording pipeline: MediaMTX segment-complete hook uploads the fMP4 segment to MinIO and indexes it as VOD (FR-3.2)
import { readFile } from "fs/promises";
import path from "path";
import { pool } from "../config/db";
import { env } from "../config/env";
import { ApiError } from "../middleware/errorHandler";
import { getObject, putObject, storageConfigured } from "./objectStorage";

export const vodBucket = "nascon-vod";

export async function indexRecording(streamPath: string, segmentPath: string): Promise<Record<string, unknown>> {
  if (!storageConfigured()) throw new ApiError(503, "STORAGE_UNAVAILABLE", "Object storage is not configured.");
  const streamKey = streamPath.replace(/^live\//, "");
  const key = await pool.query("SELECT player_id FROM stream_keys WHERE stream_key = $1", [streamKey]);
  if (key.rowCount === 0) throw new ApiError(404, "STREAM_NOT_FOUND", "Recording does not belong to a known stream key.", { stream_key: streamKey });
  const resolved = path.resolve(segmentPath);
  if (!resolved.startsWith(path.resolve(env.recordingsDir) + path.sep)) {
    throw new ApiError(400, "VALIDATION_ERROR", "Segment path is outside the recordings directory.", { fields: ["segment"] });
  }
  const body = await readFile(resolved);
  const objectKey = `${streamKey}/${path.basename(resolved)}`;
  await putObject(vodBucket, objectKey, body, "video/mp4");
  const row = await pool.query(
    `INSERT INTO vod_recordings (stream_key, player_id, object_key, bytes) VALUES ($1, $2, $3, $4)
     ON CONFLICT (object_key) DO UPDATE SET bytes = EXCLUDED.bytes RETURNING vod_id, recorded_at`,
    [streamKey, key.rows[0].player_id, objectKey, body.length],
  );
  return { vod_id: Number(row.rows[0].vod_id), player_id: key.rows[0].player_id, object_key: objectKey, bytes: body.length, url: `/vod/${row.rows[0].vod_id}` };
}

export async function vodArchive(playerId: string): Promise<Record<string, unknown>[]> {
  const rows = await pool.query("SELECT vod_id, bytes, recorded_at FROM vod_recordings WHERE player_id = $1 ORDER BY recorded_at DESC LIMIT 50", [playerId]);
  return rows.rows.map((row) => ({ vod_id: Number(row.vod_id), bytes: Number(row.bytes), recorded_at: new Date(row.recorded_at).toISOString(), url: `/vod/${row.vod_id}` }));
}

export async function openVod(vodId: string): Promise<Response> {
  const row = await pool.query("SELECT object_key FROM vod_recordings WHERE vod_id = $1", [Number(vodId) || 0]);
  if (row.rowCount === 0) throw new ApiError(404, "STREAM_NOT_FOUND", `Recording ${vodId} does not exist.`, { vod_id: vodId });
  const object = await getObject(vodBucket, row.rows[0].object_key);
  if (!object.ok || !object.body) throw new ApiError(502, "STORAGE_UNAVAILABLE", "Recording could not be read from storage.");
  return object;
}
