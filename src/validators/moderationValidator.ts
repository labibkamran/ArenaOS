// Request schema for the synchronous chat moderation probe (Part II 5.8)
import { z } from "zod";
import { idString } from "./requestValidator";

export const moderationSchema = z.object({
  chat_room_id: idString,
  incoming_messages: z
    .array(z.object({ message_id: z.string().min(1).max(128), sender: z.string().min(1).max(128), text: z.string().max(2000) }))
    .max(500),
  check_dlq: z.boolean().default(true),
  simulate_failed_notifications: z.number().int().min(0).max(100).default(0),
});

export type ModerationRequest = z.infer<typeof moderationSchema>;
