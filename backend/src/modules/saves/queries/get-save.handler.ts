import { and, eq } from "drizzle-orm";
import { getDb } from "../../../db/index.js";
import { lumberSaves } from "../../../db/schema.js";
import { hashSecret } from "../../../shared/crypto.js";
import { AppError } from "../../../shared/errors.js";
import type { GetSaveQuery, GetSaveResult } from "./get-save.query.js";

export async function handleGetSaveQuery(
  query: GetSaveQuery
): Promise<GetSaveResult> {
  const db = getDb();
  const [row] = await db
    .select({
      displayName: lumberSaves.displayName,
      saveVersion: lumberSaves.saveVersion,
      saveData: lumberSaves.saveData,
      updatedAt: lumberSaves.updatedAt,
    })
    .from(lumberSaves)
    .where(
      and(
        eq(lumberSaves.playerId, query.playerId),
        eq(lumberSaves.secretHash, hashSecret(query.playerSecret))
      )
    )
    .limit(1);

  if (!row) {
    throw new AppError(404, "Cloud save tidak ditemukan.");
  }

  return {
    display_name: row.displayName,
    save_version: row.saveVersion,
    save_data: row.saveData,
    updated_at: row.updatedAt.toISOString(),
  };
}
