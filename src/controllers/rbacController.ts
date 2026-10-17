// HTTP handlers for the RBAC token matrix and the authorization-only probe routes
import { Request, Response } from "express";
import { currentPrincipal } from "../middleware/authenticate";
import { rbacMatrix } from "../services/authService";
import { Action, authorize, ResourceRef } from "../services/rbacPolicy";

export async function postRbacMatrix(_req: Request, res: Response): Promise<void> {
  res.status(200).json(await rbacMatrix());
}

export function probe(action: Action, kind?: ResourceRef["kind"], param?: string) {
  return async (req: Request, res: Response): Promise<void> => {
    const ref = kind && param ? { kind, id: String(req.params[param]) } : undefined;
    await authorize(currentPrincipal(res), action, ref);
    res.status(200).json({ authorized: true });
  };
}
