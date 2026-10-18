// Request schema for co-stream session initialization (Part II 5.5, rule 1)
import { z } from "zod";
import { idString } from "./requestValidator";

export const costreamSchema = z.object({
  session_id: idString,
  host_player_id: idString,
  participants: z.array(idString).min(1).refine((list) => new Set(list).size === list.length, "participants must be unique"),
  layout: z.enum(["solo", "grid_2", "grid_4", "spotlight"]).default("grid_4"),
  simulate_host_drop: z.boolean().default(false),
});

export type CostreamRequest = z.infer<typeof costreamSchema>;
