// Request schema for stream key generate / rotate / revoke (Part II 5.4)
import { z } from "zod";
import { idString } from "./requestValidator";

export const streamKeySchema = z.object({
  action: z.enum(["generate", "rotate", "revoke"]),
  player_id: idString,
  label: z.string().min(1).max(64).optional(),
  stream_key_override: z.string().regex(/^[A-Za-z0-9_-]{1,128}$/).optional(),
});

export type StreamKeyRequest = z.infer<typeof streamKeySchema>;
