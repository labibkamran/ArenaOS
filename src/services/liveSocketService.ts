// WebSocket fan-out on /ws/matches/:id (score, computed once per change) and /ws/chat/:room (moderated messages) (NFR-1)
import { IncomingMessage, Server } from "http";
import { Duplex } from "stream";
import { WebSocket, WebSocketServer } from "ws";
import { getScore } from "./eventService";
import { onMatchChanged, trackLiveConnection } from "./liveHub";
import { subscribe } from "./notificationService";

const sockets = new WebSocketServer({ noServer: true });
const matchRooms = new Map<string, { clients: Set<WebSocket>; unsubscribe: () => void }>();

export async function scoreMessage(matchId: string): Promise<string> {
  const score = await getScore(matchId);
  return JSON.stringify({
    type: "score",
    match_id: matchId,
    status: score.status,
    home: { team_id: score.home.team_id, score: score.home.score },
    away: { team_id: score.away.team_id, score: score.away.score },
    score_text: `${score.home.score} - ${score.away.score}`,
    version: score.version,
  });
}

function broadcast(clients: Set<WebSocket>, message: string): void {
  for (const client of clients) if (client.readyState === WebSocket.OPEN) client.send(message);
}

function joinMatch(matchId: string, socket: WebSocket): void {
  let room = matchRooms.get(matchId);
  if (!room) {
    const clients = new Set<WebSocket>();
    const unsubscribe = onMatchChanged(matchId, () => {
      scoreMessage(matchId).then((message) => broadcast(clients, message), () => undefined);
    });
    room = { clients, unsubscribe };
    matchRooms.set(matchId, room);
  }
  const joined = room;
  joined.clients.add(socket);
  socket.on("close", () => {
    joined.clients.delete(socket);
    if (joined.clients.size === 0) {
      joined.unsubscribe();
      matchRooms.delete(matchId);
    }
  });
  scoreMessage(matchId).then((message) => socket.send(message), () => socket.close(4404, "match not found"));
}

function joinChat(roomId: string, socket: WebSocket): void {
  const unsubscribe = subscribe(roomId, (notification) => {
    if (socket.readyState === WebSocket.OPEN) socket.send(JSON.stringify(notification.payload));
  });
  socket.on("close", unsubscribe);
}

export function attachLiveSockets(server: Server): void {
  server.on("upgrade", (request: IncomingMessage, socket: Duplex, head: Buffer) => {
    const path = (request.url ?? "").split("?")[0];
    const match = /^\/ws\/matches\/([A-Za-z0-9_.:-]{1,64})$/.exec(path);
    const chat = /^\/ws\/chat\/([A-Za-z0-9_.:-]{1,64})$/.exec(path);
    if (!match && !chat) {
      socket.destroy();
      return;
    }
    sockets.handleUpgrade(request, socket, head, (client) => {
      const untrack = trackLiveConnection();
      client.on("close", untrack);
      if (match) joinMatch(match[1], client);
      else joinChat(chat![1], client);
    });
  });
}
