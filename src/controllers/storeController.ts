// HTTP handlers for checkout and variant inventory
import { Request, Response } from "express";
import { checkout, getInventory } from "../services/checkoutService";
import { checkoutSchema } from "../validators/checkoutValidator";
import { parseRequest } from "../validators/requestValidator";

export async function postCheckout(req: Request, res: Response): Promise<void> {
  const result = await checkout(parseRequest(checkoutSchema, req.body));
  res.status(result.created ? 201 : 200).json(result.body);
}

export async function getVariantInventory(req: Request, res: Response): Promise<void> {
  res.status(200).json(await getInventory(String(req.params.variant_id)));
}
