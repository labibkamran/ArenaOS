// Request schemas for roster scenario setup and transfer/loan/release requests (contract 5.11)
import { z } from "zod";
import { dateString, idString } from "./requestValidator";

const role = z.enum(["captain", "vice_captain", "starter", "substitute"]);

export const rosterSetupSchema = z
  .object({
    league: z.object({
      league_id: idString,
      tenant_id: idString,
      sport_id: z.string().min(1).max(64),
      transfer_window: z.object({ open: dateString, close: dateString }),
      max_squad_size: z.number().int().min(1).optional(),
      required_positions: z.record(z.string(), z.number().int().min(0)).optional(),
    }),
    squads: z.array(z.object({ squad_id: idString, club_id: idString, tenant_id: idString, name: z.string().min(1).max(120) })),
    players: z.array(
      z.object({ player_id: idString, name: z.string().min(1).max(120), position: z.string().min(1).max(40), squad_id: idString, role }),
    ),
    matches_in_progress: z.array(z.object({ match_id: idString, home_squad_id: idString, away_squad_id: idString })).default([]),
  })
  .superRefine((setup, ctx) => {
    const squadIds = new Set(setup.squads.map((squad) => squad.squad_id));
    setup.players.forEach((player, index) => {
      if (!squadIds.has(player.squad_id)) ctx.addIssue({ code: "custom", path: ["players", index, "squad_id"] });
    });
    if (setup.league.transfer_window.open > setup.league.transfer_window.close) {
      ctx.addIssue({ code: "custom", path: ["league", "transfer_window"] });
    }
  });

export const transferSchema = z
  .object({
    request_id: idString,
    league_id: idString,
    player_id: idString,
    type: z.enum(["transfer", "loan", "release"]),
    from_squad_id: idString,
    to_squad_id: idString.nullable().optional(),
    effective_date: dateString,
    loan_end_date: dateString.nullable().optional(),
    reason: z.string().max(500).default(""),
    requested_by: z.string().min(1).max(120),
  })
  .superRefine((request, ctx) => {
    if (request.type !== "release" && !request.to_squad_id) ctx.addIssue({ code: "custom", path: ["to_squad_id"] });
    if (request.type === "loan" && (!request.loan_end_date || request.loan_end_date <= request.effective_date)) {
      ctx.addIssue({ code: "custom", path: ["loan_end_date"] });
    }
  });

export type RosterSetupRequest = z.infer<typeof rosterSetupSchema>;
export type TransferRequest = z.infer<typeof transferSchema>;
