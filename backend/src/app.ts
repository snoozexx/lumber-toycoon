import cors from "cors";
import express from "express";
import { ZodError } from "zod";
import { env } from "./config/env.js";
import { saveRouter } from "./modules/saves/save.routes.js";
import { AppError } from "./shared/errors.js";

export function createApp() {
  const app = express();

  app.disable("x-powered-by");
  app.use(
    cors({
      origin(origin, callback) {
        if (!origin) {
          callback(null, true);
          return;
        }
        const isLocal =
          origin.startsWith("http://localhost:") ||
          origin.startsWith("http://127.0.0.1:");
        if (isLocal || origin === env.allowedOrigin) {
          callback(null, true);
          return;
        }
        callback(new AppError(403, "Origin tidak diizinkan."));
      },
      allowedHeaders: ["Content-Type", "x-player-secret"],
      methods: ["GET", "POST", "OPTIONS"],
    })
  );
  app.use(express.json({ limit: "128kb" }));

  app.get("/health", (_req, res) => {
    res.status(200).json({ ok: true, service: "lumber-toycoon-backend" });
  });

  app.use("/api", saveRouter);

  app.use((err: unknown, _req: express.Request, res: express.Response, _next: express.NextFunction) => {
    if (err instanceof ZodError) {
      res.status(400).json({
        error: "Validasi gagal.",
        details: err.issues.map((issue) => issue.message),
      });
      return;
    }
    if (err instanceof AppError) {
      res.status(err.statusCode).json({ error: err.message });
      return;
    }
    console.error("Unhandled backend error:", err);
    res.status(500).json({ error: "Terjadi kesalahan pada server." });
  });

  return app;
}
