import { getPool, setCorsHeaders } from "./_db.js";

export default async function handler(req, res) {
  setCorsHeaders(req, res);
  if (req.method === "OPTIONS") {
    return res.status(204).end();
  }
  if (req.method !== "GET") {
    return res.status(405).json({ error: "Method not allowed" });
  }

  try {
    const db = getPool();
    const { rows } = await db.query(
      "select display_name, lifetime_earned, company_level, prestige_count, updated_at from public.lumber_leaderboard limit 10"
    );
    return res.status(200).json({ entries: rows });
  } catch (err) {
    console.error("lumber /api/leaderboard error:", err?.message || err);
    return res.status(500).json({ error: "Gagal mengambil leaderboard." });
  }
}
