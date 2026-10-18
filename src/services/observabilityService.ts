// Prometheus text exposition (version 0.0.4) for live connections, streams, bitrate, DLQ depth and QR scans (NFR-6)
import { pool } from "../config/db";
import { activeLiveConnections } from "./liveHub";
import { mediaPathStats } from "./mediaService";
import { dlqDepth } from "./notificationService";

export const metricsContentType = "text/plain; version=0.0.4";

let lastBytes: { total: number; at: number } | null = null;

function bitrateKbps(totalBytes: number): number {
  const now = Date.now();
  const previous = lastBytes;
  lastBytes = { total: totalBytes, at: now };
  if (!previous || now <= previous.at || totalBytes < previous.total) return 0;
  return Math.round(((totalBytes - previous.total) * 8) / (now - previous.at));
}

function metric(name: string, type: "gauge" | "counter", help: string, value: number): string {
  return `# HELP ${name} ${help}\n# TYPE ${name} ${type}\n${name} ${value}\n`;
}

export async function renderMetrics(): Promise<string> {
  const [paths, depth, scans] = await Promise.all([
    mediaPathStats(),
    dlqDepth(),
    pool.query("SELECT COALESCE(SUM(scan_count), 0)::int AS total FROM qr_codes"),
  ]);
  const ready = paths.filter((path) => path.ready);
  return [
    metric("nascon_active_ws_connections", "gauge", "Open WebSocket and SSE live-update connections.", activeLiveConnections()),
    metric("nascon_active_streams_total", "gauge", "Media server paths with an active publisher.", ready.length),
    metric("nascon_stream_bitrate_kbps", "gauge", "Aggregate ingest bitrate across active streams.", bitrateKbps(ready.reduce((sum, path) => sum + path.bytesReceived, 0))),
    metric("nascon_dlq_depth", "gauge", "Notifications parked in the dead-letter queue.", depth),
    metric("nascon_qr_scans_total", "counter", "Dynamic QR scans recorded since the last reset.", scans.rows[0].total),
  ].join("");
}
