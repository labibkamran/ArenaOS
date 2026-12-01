// Request schema for appending match events, with per-type payload shapes (contract 5.9)
import { z } from "zod";
import { idString } from "./requestValidator";

const teamPayload = z.object({ team_id: idString });

const payloadByType = {
  match_init: z.object({
    sport_id: z.string().min(1).max(64),
    home_team_id: idString,
    away_team_id: idString,
    league_id: idString.optional(),
  }),
  match_start: z.object({}),
  score: teamPayload.extend({ event_type: z.string().min(1).max(64) }),
  discipline: teamPayload.extend({ points: z.number().int() }),
  tiebreak_winner: teamPayload,
  match_end: z.object({}),
  compensation: z.object({ compensates: idString, reason: z.string().max(500) }),
  match_postpone: z.object({ reason: z.string().max(500).optional() }),
  match_abandon: z.object({ reason: z.string().max(500).optional() }),
  match_cancel: z.object({ reason: z.string().max(500).optional() }),
  match_reschedule: z.object({
    scheduled_at: z.string().regex(/^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}Z$/),
    venue: z.string().min(1).max(120).optional(),
  }),
};

export const eventSchema = z
  .object({
    event_id: idString,
    match_id: idString,
    type: z.enum([
      "match_init",
      "match_start",
      "score",
      "discipline",
      "tiebreak_winner",
      "match_end",
      "compensation",
      "match_postpone",
      "match_abandon",
      "match_cancel",
      "match_reschedule",
    ]),
    payload: z.record(z.string(), z.unknown()),
  })
  .superRefine((event, ctx) => {
    const result = payloadByType[event.type].safeParse(event.payload);
    if (!result.success) {
      for (const issue of result.error.issues) ctx.addIssue({ code: "custom", path: ["payload", ...issue.path] });
    }
  });

export type EventRequest = z.infer<typeof eventSchema>;
