// HTTP handlers for mobile login, current user and the rate-limit ping
import { Request, Response } from "express";
import { z } from "zod";
import { currentPrincipal } from "../middleware/authenticate";
import { login } from "../services/authService";
import { parseRequest } from "../validators/requestValidator";

const loginSchema = z.object({ email: z.string().email().max(200), password: z.string().min(1).max(200) });

export async function postLogin(req: Request, res: Response): Promise<void> {
  const { email, password } = parseRequest(loginSchema, req.body);
  res.status(200).json(await login(email, password));
}

export function getMe(_req: Request, res: Response): void {
  res.status(200).json({ user: currentPrincipal(res) });
}

export function getPing(_req: Request, res: Response): void {
  res.status(200).json({ pong: true });
}
