// MediaMTX control-API client: liveness probe, active stream count and severing revoked publishers
import { env } from "../config/env";

interface MediaConnection {
  id: string;
  path: string;
  state: string;
}

async function mediaRequest(path: string, method = "GET"): Promise<Record<string, unknown> | null> {
  if (!env.mediaApiUrl) return null;
  try {
    const response = await fetch(`${env.mediaApiUrl}${path}`, { method, signal: AbortSignal.timeout(1500) });
    if (!response.ok) return null;
    const text = await response.text();
    return text ? (JSON.parse(text) as Record<string, unknown>) : {};
  } catch {
    return null;
  }
}

export async function isMediaServerUp(): Promise<boolean> {
  return (await mediaRequest("/v3/paths/list")) !== null;
}

export async function activeStreamPaths(): Promise<string[]> {
  const list = await mediaRequest("/v3/paths/list");
  const items = (list?.items ?? []) as { name: string; ready: boolean }[];
  return items.filter((item) => item.ready).map((item) => item.name);
}

export async function disconnectPublisher(streamKey: string): Promise<void> {
  const target = `live/${streamKey}`;
  for (const kind of ["rtmpconns", "webrtcsessions"]) {
    const list = await mediaRequest(`/v3/${kind}/list`);
    const items = (list?.items ?? []) as MediaConnection[];
    await Promise.all(
      items.filter((item) => item.path === target).map((item) => mediaRequest(`/v3/${kind}/kick/${item.id}`, "POST")),
    );
  }
}
