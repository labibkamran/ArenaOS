// Right-to-erasure: anonymizes a user's or player's personal fields and wipes linked guest/viewer tokens in one transaction (NFR-9)
import { createHash } from "crypto";
import { withTransaction } from "../config/db";
import { ApiError } from "../middleware/errorHandler";

export async function eraseUser(userId: string): Promise<Record<string, unknown>> {
  const alias = `anon-${createHash("sha256").update(userId, "utf8").digest("hex").slice(0, 12)}`;
  return withTransaction(async (client) => {
    const users = await client.query(
      `UPDATE users SET display_name = 'Anonymized user', email = $2 || '@anonymized.invalid'
       WHERE user_id = $1 OR player_id = $1 RETURNING user_id`,
      [userId, alias],
    );
    const players = await client.query("UPDATE players SET name = 'Anonymized player' WHERE player_id = $1 RETURNING player_id", [userId]);
    if (users.rowCount === 0 && players.rowCount === 0) {
      throw new ApiError(404, "PLAYER_NOT_FOUND", `User ${userId} does not exist.`, { user_id: userId });
    }
    const linked = [userId, ...users.rows.map((row) => row.user_id as string)];
    await client.query(
      "UPDATE guest_tokens SET status = 'wiped', merged_user_id = NULL, merge_response = NULL, merge_key = NULL WHERE merged_user_id = ANY($1)",
      [linked],
    );
    await client.query("UPDATE chat_messages SET sender = $2 WHERE sender = ANY($1)", [linked, alias]);
    await client.query("DELETE FROM follows WHERE follower_id = ANY($1)", [linked]);
    return { user_id: userId, status: "anonymized", pii_retained: false, tokens_wiped: true };
  });
}
