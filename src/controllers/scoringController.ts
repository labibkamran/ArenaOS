// HTTP handlers for sport creation, event appends and score projection
import { Request, Response } from "express";
import { appendEvent, getScore } from "../services/eventService";
import { createSport } from "../services/sportService";
import { eventSchema } from "../validators/eventValidator";
import { parseRequest } from "../validators/requestValidator";
import { sportSchema } from "../validators/sportValidator";

export async function postSport(req: Request, res: Response): Promise<void> {
  const config = await createSport(parseRequest(sportSchema, req.body));
  res.status(201).json({ sport_id: config.sport_id, status: "created", config });
}

export async function postEvent(req: Request, res: Response): Promise<void> {
  const request = parseRequest(eventSchema, req.body);
  const result = await appendEvent(request, req.body.payload);
  res.status(result.created ? 201 : 200).json(result.body);
}

export async function getMatchScore(req: Request, res: Response): Promise<void> {
  res.status(200).json(await getScore(String(req.params.match_id)));
}
