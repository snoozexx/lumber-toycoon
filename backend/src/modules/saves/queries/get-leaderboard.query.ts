import { z } from "zod";

export const getLeaderboardQuerySchema = z.object({
  limit: z.coerce.number().int().min(1).max(20).default(10),
});

export type GetLeaderboardQuery = z.infer<typeof getLeaderboardQuerySchema>;

export interface LeaderboardEntryDto {
  display_name: string;
  lifetime_earned: number;
  company_level: number;
  prestige_count: number;
  updated_at: string;
}

export interface GetLeaderboardResult {
  entries: LeaderboardEntryDto[];
}
