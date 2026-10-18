// Rate-limited production API used by the mobile app (/api/v1)
import { Router } from "express";
import { getMe, getPing, postLogin } from "../controllers/authController";
import {
  getClub,
  getFixtures,
  getHomeView,
  getMatch,
  getOrders,
  postOrderStatus,
  postPriceSchedule,
  getProducts,
  getRosterSquads,
  getStandingsView,
  postMobileCheckout,
  postPin,
  postSync,
  streamMatch,
} from "../controllers/mobileController";
import {
  getChatHistory,
  getGuestCart,
  getGuestClub,
  getGuestCostream,
  getGuestMatch,
  getGuestPlayer,
  deleteFollow,
  postFollow,
  postCartMerge,
  postChat,
  postGuestCartItem,
  postGuestToken,
} from "../controllers/guestController";
import { postInvite, postJoin, postModerate } from "../controllers/costreamController";
import { getPlayers, getScan, postMyCostream, postMyStreamKey } from "../controllers/memberLiveController";
import { requireAuth } from "../middleware/authenticate";
import { rollingWindowLimiter } from "../middleware/rateLimiter";

export const apiRoutes = Router();

apiRoutes.use(rollingWindowLimiter(100, 10_000));
apiRoutes.get("/ping", getPing);
apiRoutes.post("/auth/login", postLogin);
apiRoutes.get("/auth/me", requireAuth, getMe);
apiRoutes.get("/home", requireAuth, getHomeView);
apiRoutes.get("/leagues/:league_id/fixtures", requireAuth, getFixtures);
apiRoutes.get("/leagues/:league_id/standings", requireAuth, getStandingsView);
apiRoutes.get("/matches/:match_id", requireAuth, getMatch);
apiRoutes.get("/matches/:match_id/stream", requireAuth, streamMatch);
apiRoutes.post("/matches/:match_id/pin", requireAuth, postPin);
apiRoutes.get("/clubs/:club_id", requireAuth, getClub);
apiRoutes.get("/roster/squads", requireAuth, getRosterSquads);
apiRoutes.get("/products", requireAuth, getProducts);
apiRoutes.post("/checkout", requireAuth, postMobileCheckout);
apiRoutes.post("/sync", requireAuth, postSync);
apiRoutes.get("/orders", requireAuth, getOrders);
apiRoutes.post("/orders/:order_id/status", requireAuth, postOrderStatus);
apiRoutes.post("/variants/:variant_id/price-schedule", requireAuth, postPriceSchedule);
apiRoutes.post("/guest/token", postGuestToken);
apiRoutes.get("/guest/cart", getGuestCart);
apiRoutes.post("/guest/cart", postGuestCartItem);
apiRoutes.get("/chat/:room_id", getChatHistory);
apiRoutes.post("/chat", requireAuth, postChat);
apiRoutes.post("/cart/merge", requireAuth, postCartMerge);
apiRoutes.post("/stream/key", requireAuth, postMyStreamKey);
apiRoutes.post("/costream", requireAuth, postMyCostream);
apiRoutes.get("/guest/qr/:short_code", getScan);
apiRoutes.get("/guest/players", getPlayers);
apiRoutes.post("/costream/:session_id/invites", requireAuth, postInvite);
apiRoutes.post("/costream/:session_id/join", requireAuth, postJoin);
apiRoutes.post("/costream/:session_id/moderate", requireAuth, postModerate);
apiRoutes.get("/guest/matches/:match_id", getGuestMatch);
apiRoutes.get("/guest/costream/:session_id", getGuestCostream);
apiRoutes.get("/guest/players/:player_id", getGuestPlayer);
apiRoutes.post("/athletes/:player_id/follow", requireAuth, postFollow);
apiRoutes.delete("/athletes/:player_id/follow", requireAuth, deleteFollow);
apiRoutes.get("/guest/clubs/:club_id", getGuestClub);
