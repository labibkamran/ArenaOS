// Routes for checkout and inventory
import { Router } from "express";
import { getVariantInventory, postCheckout } from "../controllers/storeController";

export const storeRoutes = Router();

storeRoutes.post("/audit/v1/checkout", postCheckout);
storeRoutes.get("/audit/v1/inventory/:variant_id", getVariantInventory);
