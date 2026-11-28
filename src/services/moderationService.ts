// Moderation pipeline: applies the pure rules, persists sequenced room chat and idempotent sanctions, broadcasts, reports the DLQ (Part II 5.8)
import { randomUUID } from "crypto";
import { pool } from "../config/db";
import { ApiError } from "../middleware/errorHandler";
import { ModerationRequest } from "../validators/moderationValidator";
import { moderateBatch, ModeratedMessage } from "./chatModeration";
import { dispatch, dlqStatus } from "./notificationService";
import { signLive } from "./signatureService";

async function persistMessages(roomId: string, messages: ModeratedMessage[]): Promise<void> {
  if (messages.length === 0) return;
  const counter = await pool.query(
    `INSERT INTO app_state (key, value) VALUES ($1, to_jsonb($2::int)) ON CONFLICT (key)
     DO UPDATE SET value = to_jsonb((app_state.value)::int + $2::int) RETURNING (value)::int AS last`,
    [`chat-seq:${roomId}`, messages.length],
  );
  const first = counter.rows[0].last - messages.length + 1;
  const inserted = await pool.query(
    `INSERT INTO chat_messages (chat_room_id, sequence, message_id, sender, text, flagged, reason)
     SELECT $1, seq, message_id, sender, text, flagged, reason
     FROM unnest($2::int[], $3::text[], $4::text[], $5::text[], $6::bool[], $7::text[]) AS m(seq, message_id, sender, text, flagged, reason)
     ON CONFLICT DO NOTHING RETURNING sequence, message_id, sender, text, flagged, reason`,
    [
      roomId,
      messages.map((_, index) => first + index),
      messages.map((message) => message.message_id),
      messages.map((message) => message.sender),
      messages.map((message) => message.text),
      messages.map((message) => message.flagged),
      messages.map((message) => message.reason),
    ],
  );
  for (const row of inserted.rows) await dispatch(roomId, { type: "chat_message", chat_room_id: roomId, ...row });
}

async function persistSanctions(roomId: string, users: string[], kind: "kicked" | "muted", reason: string): Promise<void> {
  for (const user of [...users].sort()) {
    await pool.query("INSERT INTO chat_sanctions (chat_room_id, user_id, kind, reason) VALUES ($1, $2, $3, $4) ON CONFLICT DO NOTHING", [
      roomId,
      user,
      kind,
      reason,
    ]);
  }
}

export async function runModeration(request: ModerationRequest): Promise<Record<string, unknown>> {
  const roomId = request.chat_room_id;
  const outcome = moderateBatch(request.incoming_messages);
  await persistMessages(roomId, outcome.filtered);
  await persistSanctions(roomId, outcome.kicked, "kicked", "profanity_leetspeak");
  await persistSanctions(roomId, outcome.muted, "muted", "flood_character_repeat");
  for (let failed = 0; failed < request.simulate_failed_notifications; failed++) {
    await dispatch(roomId, { type: "moderation_notice", chat_room_id: roomId }, true);
  }
  const dlq = await dlqStatus();
  return {
    chat_room_id: roomId,
    filtered_messages: outcome.filtered,
    kicked_users: outcome.kicked,
    muted_users: outcome.muted,
    flagged_count: outcome.flaggedCount,
    dlq_status: dlq,
    signature: signLive(roomId, {
      chat_room_id: roomId,
      flagged_count: outcome.flaggedCount,
      kicked_users: outcome.kicked,
      queue_depth: dlq.queue_depth,
    }),
  };
}

export async function roomHistory(roomId: string, limit = 50): Promise<Record<string, unknown>[]> {
  const rows = await pool.query(
    "SELECT sequence, message_id, sender, text, flagged, reason FROM chat_messages WHERE chat_room_id = $1 ORDER BY sequence DESC LIMIT $2",
    [roomId, limit],
  );
  return rows.rows.reverse();
}

export async function postChatMessage(roomId: string, sender: string, text: string): Promise<Record<string, unknown>> {
  const sanction = await pool.query("SELECT kind FROM chat_sanctions WHERE chat_room_id = $1 AND user_id = $2 LIMIT 1", [roomId, sender]);
  if (sanction.rowCount === 1) {
    throw new ApiError(403, "FORBIDDEN", `You were ${sanction.rows[0].kind} from this chat by moderation.`, { chat_room_id: roomId });
  }
  const outcome = moderateBatch([{ message_id: `msg-${randomUUID()}`, sender, text }]);
  await persistMessages(roomId, outcome.filtered);
  await persistSanctions(roomId, outcome.kicked, "kicked", "profanity_leetspeak");
  await persistSanctions(roomId, outcome.muted, "muted", "flood_character_repeat");
  return { chat_room_id: roomId, message: outcome.filtered[0] ?? null, blocked: outcome.blocked[0] ?? null };
}
