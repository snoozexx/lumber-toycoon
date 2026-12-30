import {
  bigint,
  index,
  integer,
  jsonb,
  pgTable,
  text,
  timestamp,
} from "drizzle-orm/pg-core";

export const lumberSaves = pgTable(
  "lumber_saves",
  {
    playerId: text("player_id").primaryKey(),
    secretHash: text("secret_hash").notNull(),
    displayName: text("display_name").notNull().default("Pemain"),
    saveVersion: integer("save_version").notNull().default(5),
    saveData: jsonb("save_data").$type<Record<string, unknown>>().notNull(),
    lifetimeEarned: bigint("lifetime_earned", { mode: "number" })
      .notNull()
      .default(0),
    companyLevel: integer("company_level").notNull().default(1),
    prestigeCount: integer("prestige_count").notNull().default(0),
    updatedAt: timestamp("updated_at", { withTimezone: true })
      .notNull()
      .defaultNow(),
  },
  (table) => [
    index("idx_lumber_saves_leaderboard").on(
      table.lifetimeEarned,
      table.prestigeCount,
      table.updatedAt
    ),
  ]
);

export type LumberSaveRow = typeof lumberSaves.$inferSelect;
export type NewLumberSaveRow = typeof lumberSaves.$inferInsert;
