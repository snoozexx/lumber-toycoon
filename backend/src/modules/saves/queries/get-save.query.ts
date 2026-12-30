import { z } from "zod";

export const getSaveQuerySchema = z.object({
  playerId: z.string().regex(/^[a-zA-Z0-9_-]{8,64}$/, "player_id tidak valid"),
  playerSecret: z.string().min(16, "x-player-secret terlalu pendek").max(128),
});

export type GetSaveQuery = z.infer<typeof getSaveQuerySchema>;

export interface GetSaveResult {
  display_name: string;
  save_version: number;
  save_data: Record<string, unknown>;
  updated_at: string;
}
