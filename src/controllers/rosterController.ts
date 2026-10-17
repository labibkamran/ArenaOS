// HTTP handlers for roster setup, transfers and player history
import { Request, Response } from "express";
import { validationError } from "../middleware/errorHandler";
import { playerHistory, setupRoster, transferPlayer } from "../services/rosterService";
import { dateString, parseRequest } from "../validators/requestValidator";
import { rosterSetupSchema, transferSchema } from "../validators/rosterValidator";

export async function postRosterSetup(req: Request, res: Response): Promise<void> {
  res.status(201).json(await setupRoster(parseRequest(rosterSetupSchema, req.body)));
}

export async function postRosterTransfer(req: Request, res: Response): Promise<void> {
  const result = await transferPlayer(parseRequest(transferSchema, req.body));
  res.status(result.created ? 201 : 200).json(result.body);
}

export async function getRosterHistory(req: Request, res: Response): Promise<void> {
  const asOf = req.query.as_of === undefined ? new Date().toISOString().slice(0, 10) : String(req.query.as_of);
  if (!dateString.safeParse(asOf).success) throw validationError(["as_of"]);
  res.status(200).json(await playerHistory(String(req.params.player_id), asOf));
}
