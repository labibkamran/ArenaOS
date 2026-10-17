// In-process pub/sub that notifies SSE subscribers when a match log or its pinned product changes
import { EventEmitter } from "events";

const hub = new EventEmitter();
hub.setMaxListeners(0);

export function notifyMatchChanged(matchId: string): void {
  hub.emit(`match:${matchId}`);
}

export function onMatchChanged(matchId: string, listener: () => void): () => void {
  hub.on(`match:${matchId}`, listener);
  return () => hub.off(`match:${matchId}`, listener);
}
