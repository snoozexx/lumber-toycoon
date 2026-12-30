import pg from "pg";
import crypto from "node:crypto";

const { Pool } = pg;

let pool = null;

export function getPool() {
  const connectionString = process.env.DATABASE_URL;
  if (!connectionString) {
    throw new Error("DATABASE_URL is not configured in environment variables");
  }
  if (!pool) {
    pool = new Pool({
      connectionString,
      max: 3,
      idleTimeoutMillis: 15000,
      connectionTimeoutMillis: 8000,
      ssl: { rejectUnauthorized: false },
    });
  }
  return pool;
}

export function hashSecret(secret) {
  return crypto.createHash("sha256").update(String(secret)).digest("hex");
}

export function setCorsHeaders(req, res) {
  const allowedOrigin = process.env.ALLOWED_ORIGIN || "https://lumber.snoozex.my.id";
  const reqOrigin = req.headers.origin || "";
  const isLocal = reqOrigin.startsWith("http://localhost:") || reqOrigin.startsWith("http://127.0.0.1:");
  res.setHeader("Access-Control-Allow-Origin", isLocal ? reqOrigin : allowedOrigin);
  res.setHeader("Access-Control-Allow-Methods", "GET, POST, OPTIONS");
  res.setHeader("Access-Control-Allow-Headers", "Content-Type, x-player-secret");
  res.setHeader("Vary", "Origin");
}
