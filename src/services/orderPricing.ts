// Pure order pricing and receipt payload construction in integer minor units (PKR)
export interface PricedItem {
  variant_id: string;
  quantity: number;
  unit_price_minor: number;
}

export interface ReceiptPayload {
  order_id: string;
  customer_id: string;
  items: PricedItem[];
  subtotal_minor: number;
  discount_minor: number;
  total_minor: number;
  currency: "PKR";
  paid_at: string;
}

export function priceOrder(items: PricedItem[], discountPercent: number): { subtotal_minor: number; discount_minor: number; total_minor: number } {
  const subtotal = items.reduce((sum, item) => sum + item.quantity * item.unit_price_minor, 0);
  const discount = Math.floor((subtotal * discountPercent) / 100);
  return { subtotal_minor: subtotal, discount_minor: discount, total_minor: subtotal - discount };
}

export function formatPkr(minor: number): string {
  return `PKR ${(minor / 100).toFixed(2)}`;
}

export function utcTimestamp(date: Date = new Date()): string {
  return date.toISOString().replace(/\.\d{3}Z$/, "Z");
}
