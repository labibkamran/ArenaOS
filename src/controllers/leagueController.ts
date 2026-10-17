// HTTP handlers for league registration and standings
import { Request, Response } from "express";
import { getStandings, registerLeague } from "../services/leagueService";
import { leagueSchema } from "../validators/leagueValidator";
import { parseRequest } from "../validators/requestValidator";

export async function postLeague(req: Request, res: Response): Promise<void> {
  res.status(201).json(await registerLeague(parseRequest(leagueSchema, req.body)));
}

export async function getLeagueStandings(req: Request, res: Response): Promise<void> {
  res.status(200).json(await getStandings(String(req.params.league_id)));
}
