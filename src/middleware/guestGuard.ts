// Zero-trust guest boundary: any state-mutating request carrying a guest_anon_tok_* bearer is rejected with 403 (FR-4.3)
import { NextFunction, Request, Response } from "express";
import { ApiError } from "./errorHandler";

const readOnlyMethods = new Set(["GET", "HEAD", "OPTIONS"]);
const guestStagingPaths = [/^\/api\/v1\/guest\//, /^\/api\/v1\/auth\/login$/, /^\/audit\/v1\/guest\/cart-merge$/];

export function bearerToken(req: Request): string | null {
  const header = req.headers.authorization ?? "";
  return header.startsWith("Bearer ") ? header.slice(7).trim() : null;
}

export function isGuestToken(token: string | null): token is string {
  return token !== null && token.startsWith("guest_");
}

export function guestWriteForbidden(guestToken: string): ApiError {
  return new ApiError(403, "GUEST_WRITE_FORBIDDEN", "Anonymous guest tokens cannot perform write mutations.", { guest_token: guestToken });
}

export function rejectGuestWrites(req: Request, _res: Response, next: NextFunction): void {
  const token = bearerToken(req);
  if (readOnlyMethods.has(req.method) || !isGuestToken(token) || guestStagingPaths.some((path) => path.test(req.path))) {
    next();
    return;
  }
  next(guestWriteForbidden(token));
}
