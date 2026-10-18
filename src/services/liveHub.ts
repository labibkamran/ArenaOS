// In-process pub/sub that notifies SSE subscribers when a match log or its pinned product changes
import { EventEmitter } from "events";

const hub = new EventEmitter();
hub.setMaxListeners(0);

export function notifyMatchChanged(matchId: string): void {
  hub.emit(`match:${matchId}`);
  hub.emit("match:any", matchId);
}

export function onAnyMatchChanged(listener: (matchId: string) => void): void {
  hub.on("match:any", listener);
}

export function onMatchChanged(matchId: string, listener: () => void): () => void {
  hub.on(`match:${matchId}`, listener);
  return () => hub.off(`match:${matchId}`, listener);
}

let liveConnections = 0;

export function trackLiveConnection(): () => void {
  liveConnections += 1;
  let open = true;
  return () => {
    if (open) liveConnections -= 1;
    open = false;
  };
}

export function activeLiveConnections(): number {
  return liveConnections;
}
