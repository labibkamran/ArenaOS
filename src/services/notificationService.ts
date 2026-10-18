// Notification bus: in-process fan-out to live subscribers with bounded exponential retry and a persistent DLQ (FR-5.2)
import { randomUUID } from "crypto";
import { EventEmitter } from "events";
import { pool } from "../config/db";

export interface Notification {
  event_id: string;
  channel: string;
  payload: Record<string, unknown>;
}

export const maxDeliveryAttempts = 3;
const baseBackoffMs = 5;
const bus = new EventEmitter();
bus.setMaxListeners(0);

export function subscribe(channel: string, listener: (notification: Notification) => void): () => void {
  bus.on(channel, listener);
  return () => bus.off(channel, listener);
}

export function subscriberCount(): number {
  return bus.eventNames().reduce((sum, name) => sum + bus.listenerCount(name), 0);
}

function deliverOnce(notification: Notification, simulateFailure: boolean): void {
  if (simulateFailure) throw new Error("simulated downstream delivery failure");
  bus.emit(notification.channel, notification);
}

export async function dispatch(channel: string, payload: Record<string, unknown>, simulateFailure = false): Promise<"delivered" | "dead_lettered"> {
  const notification: Notification = { event_id: `ntf-${randomUUID()}`, channel, payload };
  let lastError = "";
  for (let attempt = 1; attempt <= maxDeliveryAttempts; attempt++) {
    try {
      deliverOnce(notification, simulateFailure);
      return "delivered";
    } catch (error) {
      lastError = (error as Error).message;
      if (attempt < maxDeliveryAttempts) await new Promise((resolve) => setTimeout(resolve, baseBackoffMs * 2 ** (attempt - 1)));
    }
  }
  await pool.query(
    "INSERT INTO notification_dlq (event_id, channel, payload, attempts, last_error) VALUES ($1, $2, $3, $4, $5)",
    [notification.event_id, channel, JSON.stringify(payload), maxDeliveryAttempts, lastError],
  );
  return "dead_lettered";
}

export async function dlqStatus(): Promise<{ queue_depth: number; undelivered_events: Record<string, unknown>[] }> {
  const rows = await pool.query(
    "SELECT event_id, channel, attempts, last_error, created_at FROM notification_dlq ORDER BY dlq_id DESC LIMIT 50",
  );
  const depth = await dlqDepth();
  return {
    queue_depth: depth,
    undelivered_events: rows.rows.map((row) => ({
      event_id: row.event_id,
      channel: row.channel,
      attempts: row.attempts,
      last_error: row.last_error,
      failed_at: new Date(row.created_at).toISOString(),
    })),
  };
}

export async function dlqDepth(): Promise<number> {
  const count = await pool.query("SELECT count(*)::int AS depth FROM notification_dlq");
  return count.rows[0].depth;
}
