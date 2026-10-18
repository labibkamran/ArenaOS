// Request schemas for guest cart merge (Part II 5.7) and guest cart staging
import { z } from "zod";
import { idString } from "./requestValidator";

export const guestTokenString = z.string().min(7).max(128).regex(/^guest_[A-Za-z0-9_-]+$/);

const cartItem = z.object({ variant_id: idString, quantity: z.number().int().min(1).max(1000) });

export const cartMergeSchema = z.object({
  guest_token: guestTokenString,
  registered_user_id: idString,
  guest_cart: z.array(cartItem).min(1).max(10),
  test_write_block: z.boolean().default(true),
});

export const guestCartItemSchema = cartItem;

export type CartMergeRequest = z.infer<typeof cartMergeSchema>;
export type CartItemRequest = z.infer<typeof cartItem>;
