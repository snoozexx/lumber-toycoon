import { z } from "zod";

export const upsertSaveCommandSchema = z.object({
  playerId: z.string().regex(/^[a-zA-Z0-9_-]{8,64}$/, "player_id tidak valid"),
  playerSecret: z.string().min(16, "x-player-secret terlalu pendek").max(128),
  displayName: z
    .string()
    .transform((s) => s.replace(/[\u0000-\u001F\u007F]/g, "").trim().slice(0, 24))
    .transform((s) => (s.length > 0 ? s : "Pemain"))
    .default("Pemain"),
  saveData: z.record(z.unknown()),
});

export type UpsertSaveCommand = z.infer<typeof upsertSaveCommandSchema>;

export interface UpsertSaveResult {
  ok: true;
  updatedAt: string;
}
