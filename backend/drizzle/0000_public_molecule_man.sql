CREATE TABLE "lumber_saves" (
	"player_id" text PRIMARY KEY NOT NULL,
	"secret_hash" text NOT NULL,
	"display_name" text DEFAULT 'Pemain' NOT NULL,
	"save_version" integer DEFAULT 5 NOT NULL,
	"save_data" jsonb NOT NULL,
	"lifetime_earned" bigint DEFAULT 0 NOT NULL,
	"company_level" integer DEFAULT 1 NOT NULL,
	"prestige_count" integer DEFAULT 0 NOT NULL,
	"updated_at" timestamp with time zone DEFAULT now() NOT NULL
);
--> statement-breakpoint
CREATE INDEX "idx_lumber_saves_leaderboard" ON "lumber_saves" USING btree ("lifetime_earned","prestige_count","updated_at");