import { getPool, hashSecret, setCorsHeaders } from "./_db.js";

const MAX_SAVE_BYTES = 65536;
const ID_REGEX = /^[a-zA-Z0-9_-]{8,64}$/;

function sanitizeName(raw) {
  const cleaned = String(raw || "Pemain").replace(/[\u0000-\u001F\u007F]/g, "").trim();
  return (cleaned || "Pemain").slice(0, 24);
}

export default async function handler(req, res) {
  setCorsHeaders(req, res);
  if (req.method === "OPTIONS") {
    return res.status(204).end();
  }

  try {
    const db = getPool();

    if (req.method === "GET") {
      const playerId = String(req.query.player_id || "").trim();
      const playerSecret = String(req.headers["x-player-secret"] || "").trim();
      if (!ID_REGEX.test(playerId) || playerSecret.length < 16) {
        return res.status(400).json({ error: "Identitas pemain tidak valid." });
      }
      const { rows } = await db.query(
        "select display_name, save_version, save_data, updated_at from public.lumber_saves where player_id = $1 and secret_hash = $2 limit 1",
        [playerId, hashSecret(playerSecret)]
      );
      if (rows.length === 0) {
        return res.status(404).json({ error: "Cloud save tidak ditemukan." });
      }
      return res.status(200).json(rows[0]);
    }

    if (req.method === "POST") {
      const body = typeof req.body === "string" ? JSON.parse(req.body) : (req.body || {});
      const playerId = String(body.player_id || "").trim();
      const playerSecret = String(req.headers["x-player-secret"] || body.player_secret || "").trim();
      const saveData = body.save_data;

      if (!ID_REGEX.test(playerId) || playerSecret.length < 16 || !saveData || typeof saveData !== "object") {
        return res.status(400).json({ error: "Payload cloud save tidak valid." });
      }

      const serialized = JSON.stringify(saveData);
      if (serialized.length > MAX_SAVE_BYTES) {
        return res.status(413).json({ error: "Ukuran save melebihi batas." });
      }

      const displayName = sanitizeName(body.display_name);
      const saveVersion = Math.max(1, Math.min(999, Number(saveData.save_version) || 5));
      const lifetimeEarned = Math.max(0, Math.floor(Number(saveData.lifetime_earned) || 0));
      const companyLevel = Math.max(1, Math.floor(Number(saveData.company_level) || 1));
      const prestigeCount = Math.max(0, Math.floor(Number(saveData.prestige_count) || 0));
      const secretHash = hashSecret(playerSecret);

      const { rows } = await db.query(
        `insert into public.lumber_saves
          (player_id, secret_hash, display_name, save_version, save_data, lifetime_earned, company_level, prestige_count, updated_at)
         values ($1, $2, $3, $4, $5::jsonb, $6, $7, $8, now())
         on conflict (player_id) do update set
           display_name = excluded.display_name,
           save_version = excluded.save_version,
           save_data = excluded.save_data,
           lifetime_earned = excluded.lifetime_earned,
           company_level = excluded.company_level,
           prestige_count = excluded.prestige_count,
           updated_at = now()
         where public.lumber_saves.secret_hash = excluded.secret_hash
         returning updated_at`,
        [playerId, secretHash, displayName, saveVersion, serialized, lifetimeEarned, companyLevel, prestigeCount]
      );

      if (rows.length === 0) {
        return res.status(403).json({ error: "Akses ditolak untuk player_id ini." });
      }

      return res.status(200).json({ ok: true, updated_at: rows[0].updated_at });
    }

    return res.status(405).json({ error: "Method not allowed" });
  } catch (err) {
    console.error("lumber /api/save error:", err?.message || err);
    return res.status(500).json({ error: "Gagal terhubung ke database." });
  }
}
