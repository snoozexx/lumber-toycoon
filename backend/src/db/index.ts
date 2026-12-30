import { drizzle } from "drizzle-orm/postgres-js";
import postgres from "postgres";
import { env } from "../config/env.js";
import * as schema from "./schema.js";

let client: ReturnType<typeof postgres> | null = null;
let database: ReturnType<typeof drizzle<typeof schema>> | null = null;

export function getDb() {
  if (!env.databaseUrl) {
    throw new Error("DATABASE_URL belum diatur di file .env");
  }
  if (!client) {
    // prepare: false is required for Supabase PgBouncer transaction pooler (port 6543)
    client = postgres(env.databaseUrl, {
      max: 5,
      prepare: false,
      idle_timeout: 20,
      connect_timeout: 10,
      ssl: "require",
    });
    database = drizzle(client, { schema });
  }
  return database!;
}
