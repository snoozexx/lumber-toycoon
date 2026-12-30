import { Router } from "express";
import { upsertSaveCommandSchema } from "./commands/upsert-save.command.js";
import { handleUpsertSaveCommand } from "./commands/upsert-save.handler.js";
import { getSaveQuerySchema } from "./queries/get-save.query.js";
import { handleGetSaveQuery } from "./queries/get-save.handler.js";
import { getLeaderboardQuerySchema } from "./queries/get-leaderboard.query.js";
import { handleGetLeaderboardQuery } from "./queries/get-leaderboard.handler.js";

export const saveRouter = Router();

// QUERY: GET /api/save?player_id=...
saveRouter.get("/save", async (req, res, next) => {
  try {
    const query = getSaveQuerySchema.parse({
      playerId: req.query.player_id,
      playerSecret: req.header("x-player-secret") ?? "",
    });
    const result = await handleGetSaveQuery(query);
    res.status(200).json(result);
  } catch (err) {
    next(err);
  }
});

// COMMAND: POST /api/save
saveRouter.post("/save", async (req, res, next) => {
  try {
    const body = (req.body ?? {}) as Record<string, unknown>;
    const cmd = upsertSaveCommandSchema.parse({
      playerId: body.player_id,
      playerSecret: req.header("x-player-secret") ?? body.player_secret ?? "",
      displayName: body.display_name,
      saveData: body.save_data,
    });
    const result = await handleUpsertSaveCommand(cmd);
    res.status(200).json(result);
  } catch (err) {
    next(err);
  }
});

// QUERY: GET /api/leaderboard?limit=10
saveRouter.get("/leaderboard", async (req, res, next) => {
  try {
    const query = getLeaderboardQuerySchema.parse({
      limit: req.query.limit,
    });
    const result = await handleGetLeaderboardQuery(query);
    res.status(200).json(result);
  } catch (err) {
    next(err);
  }
});
