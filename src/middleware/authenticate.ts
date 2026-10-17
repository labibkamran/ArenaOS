// Bearer-token authentication that attaches the verified principal to res.locals
import { NextFunction, Request, Response } from "express";
import { Principal } from "../models/userModel";
import { verifyToken } from "../services/tokenService";
import { ApiError } from "./errorHandler";

export function requireAuth(req: Request, res: Response, next: NextFunction): void {
  const header = req.header("authorization") ?? "";
  const match = /^Bearer\s+(\S+)$/i.exec(header);
  const principal = match ? verifyToken(match[1]) : null;
  if (!principal) return next(new ApiError(401, "UNAUTHENTICATED", "A valid bearer token is required."));
  res.locals.principal = principal;
  next();
}

export function currentPrincipal(res: Response): Principal {
  return res.locals.principal as Principal;
}
