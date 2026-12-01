// Request schema for the offline action replay envelope (contract 5.14)
import { z } from "zod";
import { idString } from "./requestValidator";

export const offlineSyncSchema = z.object({
  device_id: idString,
  actions: z
    .array(
      z.object({
        action_id: idString,
        type: z.enum(["score_event", "roster_transfer"]),
        queued_at: z.string().regex(/^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(\.\d+)?Z$/),
        base_version: z.number().int().min(0),
        payload: z.record(z.string(), z.unknown()),
      }),
    )
    .min(1)
    .max(100),
});

export type OfflineSyncRequest = z.infer<typeof offlineSyncSchema>;
export type OfflineAction = OfflineSyncRequest["actions"][number];
