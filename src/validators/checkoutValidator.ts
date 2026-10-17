// Request schema for checkout (contract 5.12)
import { z } from "zod";
import { idString } from "./requestValidator";

export const checkoutSchema = z.object({
  order_id: idString,
  customer_id: z.string().min(1).max(200),
  items: z
    .array(z.object({ variant_id: idString, quantity: z.number().int().min(1).max(10) }))
    .min(1)
    .max(10)
    .refine((items) => new Set(items.map((item) => item.variant_id)).size === items.length),
  discount_code: z.string().max(64).nullable().default(null),
  payment: z.object({ token: z.string().min(1).max(64) }),
});

export type CheckoutRequest = z.infer<typeof checkoutSchema>;
