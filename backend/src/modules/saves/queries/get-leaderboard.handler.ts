import { desc } from "drizzle-orm";
import { getDb } from "../../../db/index.js";
import { lumberSaves } from "../../../db/schema.js";
import type {
  GetLeaderboardQuery,
  GetLeaderboardResult,
} from "./get-leaderboard.query.js";

export async function handleGetLeaderboardQuery(
  query: GetLeaderboardQuery
): Promise<GetLeaderboardResult> {
  const db = getDb();
  const rows = await db
    .select({
      displayName: lumberSaves.displayName,
      lifetimeEarned: lumberSaves.lifetimeEarned,
      companyLevel: lumberSaves.companyLevel,
      prestigeCount: lumberSaves.prestigeCount,
      updatedAt: lumberSaves.updatedAt,
    })
    .from(lumberSaves)
    .orderBy(
      desc(lumberSaves.lifetimeEarned),
      desc(lumberSaves.prestigeCount),
      desc(lumberSaves.updatedAt)
    )
    .limit(query.limit);

  return {
    entries: rows.map((row) => ({
      display_name: row.displayName,
      lifetime_earned: row.lifetimeEarned,
      company_level: row.companyLevel,
      prestige_count: row.prestigeCount,
      updated_at: row.updatedAt.toISOString(),
    })),
  };
}
