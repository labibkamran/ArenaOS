// HTTP handler for stateless fixture and bracket generation
import { Request, Response } from "express";
import { generateFixtures } from "../services/fixtureService";
import { fixtureSchema } from "../validators/fixtureValidator";
import { parseRequest } from "../validators/requestValidator";

export function postFixtures(req: Request, res: Response): void {
  res.status(200).json(generateFixtures(parseRequest(fixtureSchema, req.body)));
}
