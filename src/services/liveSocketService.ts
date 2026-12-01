// WebSocket fan-out: /ws/matches/:id score, /ws/chat/:room chat, /ws/costream/:id host presence (handoff on drop), /ws/notifications per user (NFR-1, FR-3.3, FR-5.2)
import { IncomingMessage, Server } from "http";
import { Duplex } from "stream";
import { WebSocket, WebSocketServer } from "ws";
import { dropParticipant } from "./costreamControlService";
import { getScore } from "./eventService";
import { onMatchChanged, trackLiveConnection } from "./liveHub";
import { subscribe } from "./notificationService";
import { verifyToken } from "./tokenService";

// Sockets are server-to-client only (chat is posted over HTTP), so cap inbound frames well below ws's 100 MiB default
const sockets = new WebSocketServer({ noServer: true, maxPayload: 4 * 1024 });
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

export const presenceHeartbeatMs = 500;

function joinPresence(sessionId: string, playerId: string, socket: WebSocket): void {
  let alive = true;
  socket.on("pong", () => (alive = true));
  const heartbeat = setInterval(() => {
    if (!alive) {
      socket.terminate();
      return;
    }
    alive = false;
    socket.ping();
  }, presenceHeartbeatMs);
  socket.on("close", () => {
    clearInterval(heartbeat);
    dropParticipant(sessionId, playerId).catch(() => undefined);
  });
  socket.send(JSON.stringify({ type: "presence", session_id: sessionId, player_id: playerId }));
}

function joinNotifications(channels: string[], socket: WebSocket): void {
  const unsubscribers = channels.map((channel) =>
    subscribe(channel, (notification) => socket.readyState === WebSocket.OPEN && socket.send(JSON.stringify(notification.payload))),
  );
  socket.on("close", () => unsubscribers.forEach((unsubscribe) => unsubscribe()));
}

export function attachLiveSockets(server: Server): void {
  server.on("upgrade", (request: IncomingMessage, socket: Duplex, head: Buffer) => {
    const url = new URL(request.url ?? "/", "http://localhost");
    const match = /^\/ws\/matches\/([A-Za-z0-9_.:-]{1,64})$/.exec(url.pathname);
    const chat = /^\/ws\/chat\/([A-Za-z0-9_.:-]{1,64})$/.exec(url.pathname);
    const presence = /^\/ws\/costream\/([A-Za-z0-9_.:-]{1,64})$/.exec(url.pathname);
    const notifications = url.pathname === "/ws/notifications";
    const principal = presence || notifications ? verifyToken(url.searchParams.get("token") ?? "") : null;
    const authorized = match || chat || (principal && (notifications || principal.player_id));
    if (!authorized) {
      socket.write("HTTP/1.1 401 Unauthorized\r\n\r\n");
      socket.destroy();
      return;
    }
    sockets.handleUpgrade(request, socket, head, (client) => {
      const untrack = trackLiveConnection();
      client.on("close", untrack);
      if (match) joinMatch(match[1], client);
      else if (chat) joinChat(chat[1], client);
      else if (presence) joinPresence(presence[1], principal!.player_id!, client);
      else joinNotifications([`user:${principal!.user_id}`, ...(principal!.player_id ? [`user:${principal!.player_id}`] : [])], client);
    });
  });
}
