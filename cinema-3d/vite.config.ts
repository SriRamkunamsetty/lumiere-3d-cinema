import fs from "node:fs";
import path from "node:path";
import type { ServerResponse } from "node:http";
import { defineConfig, type Plugin } from "vite";

interface TrailerMeta {
  url: string;
  title: string;
  updatedAt: string;
}

interface SeatOverride {
  status: "available" | "held" | "booked" | "unavailable";
  owner?: string;
  expiresAt?: number;
  bookingCode?: string;
}

function lumiereRealtimePlugin(): Plugin {
  const sseClients = new Set<ServerResponse>();
  const videosDir = path.resolve(__dirname, "public/videos");
  const activeMetaPath = path.join(videosDir, "active-trailer.json");
  const seatState = new Map<string, SeatOverride>(); // key = `${showId}::${seatCode}`

  fs.mkdirSync(videosDir, { recursive: true });

  const broadcast = (event: string, data: unknown) => {
    const payload = `event: ${event}\ndata: ${JSON.stringify(data)}\n\n`;
    for (const res of sseClients) {
      try {
        res.write(payload);
      } catch {
        sseClients.delete(res);
      }
    }
  };

  const readActiveTrailer = (): TrailerMeta | null => {
    try {
      if (fs.existsSync(activeMetaPath)) {
        return JSON.parse(fs.readFileSync(activeMetaPath, "utf8")) as TrailerMeta;
      }
    } catch {
      // ignore corrupted file
    }
    return null;
  };

  const writeActiveTrailer = (meta: TrailerMeta) => {
    fs.writeFileSync(activeMetaPath, JSON.stringify(meta, null, 2));
    broadcast("trailer-updated", meta);
  };

  const cleanupExpiredHolds = () => {
    const now = Date.now();
    let changed = false;
    for (const [key, val] of seatState.entries()) {
      if (val.status === "held" && val.expiresAt && val.expiresAt < now) {
        seatState.set(key, { status: "available" });
        changed = true;
      }
    }
    if (changed) {
      broadcast("seats-updated", serializeSeats());
    }
  };

  const serializeSeats = () => {
    const out: Record<string, SeatOverride> = {};
    for (const [k, v] of seatState.entries()) out[k] = v;
    return out;
  };

  return {
    name: "lumiere-realtime-media-plugin",
    configureServer(server) {
      const timer = setInterval(cleanupExpiredHolds, 5000);
      server.httpServer?.on("close", () => clearInterval(timer));

      server.middlewares.use((req, res, next) => {
        const urlObj = new URL(req.url || "/", "http://localhost:5173");
        if (!urlObj.pathname.startsWith("/api/")) {
          next();
          return;
        }

        res.setHeader("Access-Control-Allow-Origin", "*");
        res.setHeader("Access-Control-Allow-Methods", "GET, POST, OPTIONS");
        res.setHeader(
          "Access-Control-Allow-Headers",
          "Content-Type, X-Filename, X-Title",
        );

        if (req.method === "OPTIONS") {
          res.statusCode = 204;
          res.end();
          return;
        }

        // SSE stream for instant real-time updates to all 3D viewers & admin dashboards
        if (urlObj.pathname === "/api/events" && req.method === "GET") {
          res.writeHead(200, {
            "Content-Type": "text/event-stream",
            "Cache-Control": "no-cache",
            Connection: "keep-alive",
          });
          res.write(`event: connected\ndata: {"ok":true}\n\n`);
          const active = readActiveTrailer();
          if (active) {
            res.write(`event: trailer-updated\ndata: ${JSON.stringify(active)}\n\n`);
          }
          res.write(`event: seats-updated\ndata: ${JSON.stringify(serializeSeats())}\n\n`);
          sseClients.add(res);
          req.on("close", () => sseClients.delete(res));
          return;
        }

        if (urlObj.pathname === "/api/active-trailer" && req.method === "GET") {
          res.setHeader("Content-Type", "application/json");
          res.end(JSON.stringify(readActiveTrailer()));
          return;
        }

        if (urlObj.pathname === "/api/videos" && req.method === "GET") {
          const files = fs
            .readdirSync(videosDir)
            .filter((f) => /\.(mp4|webm|mov|m4v)$/i.test(f))
            .map((f) => ({
              name: f,
              url: `./videos/${encodeURIComponent(f)}`,
            }));
          res.setHeader("Content-Type", "application/json");
          res.end(JSON.stringify({ videos: files, active: readActiveTrailer() }));
          return;
        }

        // Stream raw binary video upload directly to public/videos/ & broadcast to 3D screen
        if (urlObj.pathname === "/api/upload-trailer" && req.method === "POST") {
          const rawName = String(req.headers["x-filename"] || "trailer.mp4");
          const safeName = `${Date.now()}_${rawName.replace(/[^a-zA-Z0-9._-]/g, "_")}`;
          const title = String(req.headers["x-title"] || rawName.replace(/\.[^.]+$/, ""));
          const destPath = path.join(videosDir, safeName);
          const stream = fs.createWriteStream(destPath);

          req.pipe(stream);
          stream.on("finish", () => {
            const meta: TrailerMeta = {
              url: `./videos/${encodeURIComponent(safeName)}`,
              title,
              updatedAt: new Date().toISOString(),
            };
            writeActiveTrailer(meta);
            res.setHeader("Content-Type", "application/json");
            res.end(JSON.stringify({ ok: true, trailer: meta }));
          });
          stream.on("error", (err) => {
            res.statusCode = 500;
            res.setHeader("Content-Type", "application/json");
            res.end(JSON.stringify({ ok: false, error: String(err) }));
          });
          return;
        }

        // Set external authorized URL as active trailer & broadcast
        if (urlObj.pathname === "/api/set-trailer" && req.method === "POST") {
          let body = "";
          req.on("data", (c) => (body += c));
          req.on("end", () => {
            try {
              const parsed = JSON.parse(body) as { url?: string; title?: string };
              if (!parsed.url) {
                res.statusCode = 400;
                res.end(JSON.stringify({ ok: false, error: "URL required" }));
                return;
              }
              const meta: TrailerMeta = {
                url: parsed.url,
                title: parsed.title || "Featured Trailer",
                updatedAt: new Date().toISOString(),
              };
              writeActiveTrailer(meta);
              res.setHeader("Content-Type", "application/json");
              res.end(JSON.stringify({ ok: true, trailer: meta }));
            } catch (err) {
              res.statusCode = 400;
              res.end(JSON.stringify({ ok: false, error: String(err) }));
            }
          });
          return;
        }

        // Real-time local seat sync across tabs/devices when Supabase isn't configured
        if (urlObj.pathname === "/api/seats" && req.method === "GET") {
          cleanupExpiredHolds();
          res.setHeader("Content-Type", "application/json");
          res.end(JSON.stringify(serializeSeats()));
          return;
        }

        if (urlObj.pathname === "/api/seats/update" && req.method === "POST") {
          let body = "";
          req.on("data", (c) => (body += c));
          req.on("end", () => {
            try {
              const parsed = JSON.parse(body) as {
                showId: string;
                seatCodes: string[];
                status: SeatOverride["status"];
                owner?: string;
                holdSeconds?: number;
                bookingCode?: string;
              };
              const showId = parsed.showId || "show-1";
              const expiresAt =
                parsed.status === "held"
                  ? Date.now() + (parsed.holdSeconds ?? 300) * 1000
                  : undefined;

              // Atomic check: prevent holding/booking an already booked seat or another user's held seat
              if (parsed.status === "held" || parsed.status === "booked") {
                const blocked = parsed.seatCodes.filter((code) => {
                  const cur = seatState.get(`${showId}::${code}`);
                  if (!cur) return false;
                  if (cur.status === "booked") return true;
                  if (cur.status === "held" && cur.expiresAt && cur.expiresAt > Date.now() && cur.owner !== parsed.owner) {
                    return true;
                  }
                  return false;
                });
                if (blocked.length > 0) {
                  res.statusCode = 409;
                  res.setHeader("Content-Type", "application/json");
                  res.end(JSON.stringify({ ok: false, blocked }));
                  return;
                }
              }

              for (const code of parsed.seatCodes) {
                seatState.set(`${showId}::${code}`, {
                  status: parsed.status,
                  owner: parsed.status === "available" ? undefined : parsed.owner,
                  expiresAt,
                  bookingCode: parsed.bookingCode,
                });
              }
              broadcast("seats-updated", serializeSeats());
              res.setHeader("Content-Type", "application/json");
              res.end(JSON.stringify({ ok: true, seats: serializeSeats() }));
            } catch (err) {
              res.statusCode = 400;
              res.end(JSON.stringify({ ok: false, error: String(err) }));
            }
          });
          return;
        }

        next();
      });
    },
  };
}

export default defineConfig({
  base: "./",
  plugins: [lumiereRealtimePlugin()],
  server: {
    port: 5173,
    cors: true,
    headers: {
      "Cross-Origin-Resource-Policy": "cross-origin",
    },
  },
  build: {
    outDir: "dist",
    assetsInlineLimit: 4096,
    rollupOptions: {
      output: {
        manualChunks: {
          three: ["three"],
        },
      },
    },
  },
});
