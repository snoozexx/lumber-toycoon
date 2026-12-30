import { eq, sql } from "drizzle-orm";
import { getDb } from "../../../db/index.js";
import { lumberSaves } from "../../../db/schema.js";
import { hashSecret } from "../../../shared/crypto.js";
import { AppError } from "../../../shared/errors.js";
import type {
  UpsertSaveCommand,
  UpsertSaveResult,
} from "./upsert-save.command.js";

const MAX_SAVE_BYTES = 65536;

export async function handleUpsertSaveCommand(
  cmd: UpsertSaveCommand
): Promise<UpsertSaveResult> {
  const serialized = JSON.stringify(cmd.saveData);
  if (serialized.length > MAX_SAVE_BYTES) {
    throw new AppError(413, "Ukuran save melebihi batas maksimum.");
  }

  const saveVersion = Math.max(
    1,
    Math.min(999, Number(cmd.saveData.save_version) || 5)
  );
  const lifetimeEarned = Math.max(
    0,
    Math.floor(Number(cmd.saveData.lifetime_earned) || 0)
  );
  const companyLevel = Math.max(
    1,
    Math.floor(Number(cmd.saveData.company_level) || 1)
  );
  const prestigeCount = Math.max(
    0,
    Math.floor(Number(cmd.saveData.prestige_count) || 0)
  );
  const secretHash = hashSecret(cmd.playerSecret);
  const db = getDb();

  const existing = await db
    .select({ secretHash: lumberSaves.secretHash })
    .from(lumberSaves)
    .where(eq(lumberSaves.playerId, cmd.playerId))
    .limit(1);

  const firstExisting = existing[0];
  if (firstExisting && firstExisting.secretHash !== secretHash) {
    throw new AppError(403, "Akses ditolak untuk player_id ini.");
  }

  const [saved] = await db
    .insert(lumberSaves)
    .values({
      playerId: cmd.playerId,
      secretHash,
      displayName: cmd.displayName,
      saveVersion,
      saveData: cmd.saveData,
      lifetimeEarned,
      companyLevel,
      prestigeCount,
      updatedAt: new Date(),
    })
    .onConflictDoUpdate({
      target: lumberSaves.playerId,
      set: {
        displayName: cmd.displayName,
        saveVersion,
        saveData: cmd.saveData,
        lifetimeEarned,
        companyLevel,
        prestigeCount,
        updatedAt: sql`now()`,
      },
      setWhere: eq(lumberSaves.secretHash, secretHash),
    })
    .returning({ updatedAt: lumberSaves.updatedAt });

  if (!saved) {
    throw new AppError(403, "Akses ditolak untuk player_id ini.");
  }

  return {
    ok: true,
    updatedAt: saved.updatedAt.toISOString(),
  };
}
