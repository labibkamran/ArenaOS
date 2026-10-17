// HS256 JWT issue and verification (alg pinned, so alg:none and tampered tokens fail)
import jwt from "jsonwebtoken";
import { env } from "../config/env";
import { Principal } from "../models/userModel";

export function issueToken(principal: Principal): string {
  return jwt.sign({ ...principal }, env.jwtSecret, { algorithm: "HS256", expiresIn: "12h", subject: principal.user_id });
}

export function verifyToken(token: string): Principal | null {
  try {
    const claims = jwt.verify(token, env.jwtSecret, { algorithms: ["HS256"] }) as Principal & jwt.JwtPayload;
    return {
      user_id: claims.user_id,
      email: claims.email,
      display_name: claims.display_name,
      role: claims.role,
      tenant_id: claims.tenant_id,
      league_id: claims.league_id,
      club_id: claims.club_id,
      player_id: claims.player_id,
    };
  } catch {
    return null;
  }
}
