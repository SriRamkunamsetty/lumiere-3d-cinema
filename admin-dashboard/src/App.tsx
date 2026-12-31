import { useEffect, useRef, useState } from "react";
import {
  Film,
  Building2,
  CalendarClock,
  Ticket,
  BarChart3,
  Upload,
  Radio,
  AlertCircle,
  CheckCircle2,
  ExternalLink,
} from "lucide-react";
import { isSupabaseConfigured, supabase } from "./supabase";

type Tab = "overview" | "movies" | "live3d" | "cinemas" | "shows" | "bookings";

const CINEMA_3D_BASE =
  (import.meta.env.VITE_CINEMA_3D_URL as string | undefined) || "http://localhost:5173";

interface MovieRow {
  id: string;
  title: string;
  status: string;
  duration_minutes: number;
  rating: number;
  release_date: string;
}

interface CinemaRow {
  id: string;
  name: string;
  city: string;
  is_active: boolean;
}

interface BookingRow {
  id: string;
  booking_code: string;
  status: string;
  total_paise: number;
  created_at: string;
}

export default function App() {
  const [tab, setTab] = useState<Tab>("movies");
  const [movies, setMovies] = useState<MovieRow[]>([]);
  const [cinemas, setCinemas] = useState<CinemaRow[]>([]);
  const [bookings, setBookings] = useState<BookingRow[]>([]);
  const [loading, setLoading] = useState(false);
  const [error, setError] = useState<string | null>(null);

  // Real-time Trailer / Video Upload state
  const [videoTitle, setVideoTitle] = useState("");
  const [videoUrlInput, setVideoUrlInput] = useState("");
  const [uploading, setUploading] = useState(false);
  const [uploadStatus, setUploadStatus] = useState<string | null>(null);
  const [activeTrailer, setActiveTrailer] = useState<{ title: string; url: string } | null>(null);
  const fileRef = useRef<HTMLInputElement | null>(null);

  useEffect(() => {
    // Poll active trailer on local 3D cinema server
    fetch(`${CINEMA_3D_BASE}/api/active-trailer`)
      .then((r) => (r.ok ? r.json() : null))
      .then((data) => {
        if (data?.url) setActiveTrailer(data);
      })
      .catch(() => {});

    if (!supabase) return;
    setLoading(true);
    setError(null);
    Promise.all([
      supabase.from("movies").select("id,title,status,duration_minutes,rating,release_date").order("release_date", { ascending: false }),
      supabase.from("cinemas").select("id,name,city,is_active"),
      supabase.from("bookings").select("id,booking_code,status,total_paise,created_at").order("created_at", { ascending: false }).limit(50),
    ])
      .then(([m, c, b]) => {
        if (m.error) throw m.error;
        if (c.error) throw c.error;
        if (b.error) throw b.error;
        setMovies((m.data as MovieRow[]) ?? []);
        setCinemas((c.data as CinemaRow[]) ?? []);
        setBookings((b.data as BookingRow[]) ?? []);
      })
      .catch((err) => setError(String(err.message ?? err)))
      .finally(() => setLoading(false));
  }, []);

  async function handleFileUpload(file: File) {
    setUploading(true);
    setUploadStatus(null);
    const title = videoTitle.trim() || file.name.replace(/\.[^.]+$/, "");

    try {
      if (supabase) {
        const storagePath = `trailers/${Date.now()}_${file.name.replace(/[^a-zA-Z0-9._-]/g, "_")}`;
        const { error: upErr } = await supabase.storage
          .from("movie-trailers")
          .upload(storagePath, file, { upsert: true });
        if (!upErr) {
          const { data } = supabase.storage.from("movie-trailers").getPublicUrl(storagePath);
          setActiveTrailer({ title, url: data.publicUrl });
          setUploadStatus(`Uploaded to Supabase Storage & live: "${title}"`);
          // Also notify local cinema-3d SSE viewer if running
          await fetch(`${CINEMA_3D_BASE}/api/set-trailer`, {
            method: "POST",
            headers: { "Content-Type": "application/json" },
            body: JSON.stringify({ url: data.publicUrl, title }),
          }).catch(() => {});
          return;
        }
      }

      // Direct real file upload to cinema-3d dev server (streams to public/videos/ & broadcasts via SSE!)
      const res = await fetch(`${CINEMA_3D_BASE}/api/upload-trailer`, {
        method: "POST",
        headers: {
          "X-Filename": file.name,
          "X-Title": title,
        },
        body: file,
      });
      const json = (await res.json()) as { ok: boolean; trailer?: { title: string; url: string }; error?: string };
      if (!json.ok || !json.trailer) throw new Error(json.error || "Upload failed");
      setActiveTrailer(json.trailer);
      setUploadStatus(`LIVE ON 3D SCREEN: "${json.trailer.title}"`);
      setVideoTitle("");
    } catch (err) {
      setUploadStatus(
        `Upload failed: ${String(err)}. Ensure cinema-3d dev server is running at ${CINEMA_3D_BASE}.`,
      );
    } finally {
      setUploading(false);
      if (fileRef.current) fileRef.current.value = "";
    }
  }

  async function handlePushUrl() {
    if (!videoUrlInput.trim()) return;
    setUploading(true);
    setUploadStatus(null);
    const title = videoTitle.trim() || "Featured Trailer";
    try {
      const res = await fetch(`${CINEMA_3D_BASE}/api/set-trailer`, {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({ url: videoUrlInput.trim(), title }),
      });
      const json = (await res.json()) as { ok: boolean; trailer?: { title: string; url: string }; error?: string };
      if (!json.ok || !json.trailer) throw new Error(json.error || "Failed to push URL");
      setActiveTrailer(json.trailer);
      setUploadStatus(`LIVE ON 3D SCREEN: "${json.trailer.title}"`);
      setVideoUrlInput("");
    } catch (err) {
      setUploadStatus(`Could not push URL: ${String(err)}`);
    } finally {
      setUploading(false);
    }
  }

  const confirmedRevenue = bookings
    .filter((b) => b.status === "confirmed")
    .reduce((sum, b) => sum + b.total_paise, 0);

  return (
    <div style={{ display: "grid", gridTemplateColumns: "240px 1fr", minHeight: "100vh", background: "#09080c", color: "#f5f2ec" }}>
      {/* Sidebar */}
      <aside style={{ background: "#121017", borderRight: "1px solid #2f2a3b", padding: 20 }}>
        <div style={{ fontSize: 16, letterSpacing: "0.24em", color: "#d4af66", fontWeight: 700, marginBottom: 4 }}>LUMIERE</div>
        <div style={{ fontSize: 11, color: "#7c7487", marginBottom: 28 }}>OPERATIONS & SCREEN CONTROL</div>
        {(
          [
            ["overview", "Overview", BarChart3],
            ["movies", "Upload Teaser & Trailers", Film],
            ["live3d", "Live 3D Auditorium", Radio],
            ["cinemas", "Cinemas & 3D Halls", Building2],
            ["shows", "Showtimes", CalendarClock],
            ["bookings", "Bookings & Payments", Ticket],
          ] as const
        ).map(([key, label, Icon]) => (
          <button
            key={key}
            onClick={() => setTab(key)}
            style={{
              display: "flex",
              alignItems: "center",
              gap: 10,
              width: "100%",
              padding: "10px 12px",
              marginBottom: 6,
              borderRadius: 10,
              border: tab === key ? "1px solid rgba(212,175,102,0.5)" : "1px solid transparent",
              background: tab === key ? "rgba(123,29,46,0.45)" : "transparent",
              color: tab === key ? "#fff" : "#b5aebd",
              cursor: "pointer",
              fontSize: 13,
              textAlign: "left",
            }}
          >
            <Icon size={16} color={tab === key ? "#d4af66" : "#7c7487"} />
            {label}
          </button>
        ))}

        <div style={{ marginTop: 24, paddingTop: 18, borderTop: "1px solid #2f2a3b" }}>
          <a
            href={CINEMA_3D_BASE}
            target="_blank"
            rel="noreferrer"
            style={{ display: "flex", alignItems: "center", gap: 6, color: "#d4af66", fontSize: 12, textDecoration: "none" }}
          >
            Open 3D Theater <ExternalLink size={13} />
          </a>
        </div>
      </aside>

      {/* Main Content */}
      <main style={{ padding: 28 }}>
        <h1 style={{ margin: "0 0 6px", fontSize: 24, fontWeight: 700 }}>
          {tab === "overview" && "Cinema Analytics Overview"}
          {tab === "movies" && "Upload Teaser / Video Clip to 3D Screen"}
          {tab === "live3d" && "Live 3D Auditorium Monitor"}
          {tab === "cinemas" && "Cinemas, Auditoriums & GLB Assets"}
          {tab === "shows" && "Showtime Scheduling"}
          {tab === "bookings" && "Bookings & Payment Status"}
        </h1>
        <p style={{ margin: "0 0 20px", color: "#b5aebd", fontSize: 13 }}>
          {isSupabaseConfigured
            ? "Connected to Supabase PostgreSQL, Storage & Realtime."
            : `Local real-time sync active with ${CINEMA_3D_BASE} (set VITE_SUPABASE_* env vars for cloud production).`}
        </p>

        {error && (
          <div style={{ padding: 12, borderRadius: 10, background: "rgba(209,75,86,0.15)", border: "1px solid #d14b56", marginBottom: 16, fontSize: 13 }}>
            {error}
          </div>
        )}

        {tab === "movies" && (
          <div style={{ display: "grid", gridTemplateColumns: "minmax(0, 1.15fr) minmax(0, 1fr)", gap: 20, marginBottom: 24 }}>
            <section style={{ background: "#191621", border: "1px solid #2f2a3b", borderRadius: 16, padding: 22 }}>
              <div style={{ display: "flex", alignItems: "center", gap: 8, color: "#d4af66", fontSize: 12, fontWeight: 700, letterSpacing: "0.08em", marginBottom: 14 }}>
                <Upload size={15} /> BROADCAST VIDEO TO 3D CINEMA SCREEN
              </div>

              <label style={{ display: "block", fontSize: 12, color: "#b5aebd", marginBottom: 6 }}>Teaser / Movie Title</label>
              <input
                value={videoTitle}
                onChange={(e) => setVideoTitle(e.target.value)}
                placeholder="e.g. Meridian Echo — Official Teaser"
                style={{ width: "100%", padding: "10px 12px", borderRadius: 10, border: "1px solid #2f2a3b", background: "#121017", color: "#fff", marginBottom: 16, fontSize: 13 }}
              />

              <input
                ref={fileRef}
                type="file"
                accept="video/mp4,video/webm,video/quicktime"
                style={{ display: "none" }}
                onChange={(e) => {
                  const f = e.target.files?.[0];
                  if (f) void handleFileUpload(f);
                }}
              />
              <button
                onClick={() => fileRef.current?.click()}
                disabled={uploading}
                style={{
                  width: "100%",
                  padding: "26px 16px",
                  borderRadius: 14,
                  border: "1.5px dashed rgba(212,175,102,0.5)",
                  background: "rgba(123,29,46,0.14)",
                  color: "#f5f2ec",
                  cursor: uploading ? "wait" : "pointer",
                  fontSize: 13,
                  fontWeight: 600,
                }}
              >
                {uploading ? "Uploading & broadcasting to 3D screen..." : "Click to Upload Video Clip (.mp4, .webm, .mov)"}
              </button>

              <div style={{ margin: "18px 0 8px", fontSize: 12, color: "#b5aebd" }}>Or paste an authorized direct MP4 URL:</div>
              <div style={{ display: "flex", gap: 8 }}>
                <input
                  value={videoUrlInput}
                  onChange={(e) => setVideoUrlInput(e.target.value)}
                  placeholder="https://cdn.example.com/trailer.mp4"
                  style={{ flex: 1, padding: "10px 12px", borderRadius: 10, border: "1px solid #2f2a3b", background: "#121017", color: "#fff", fontSize: 13 }}
                />
                <button
                  onClick={() => void handlePushUrl()}
                  disabled={uploading || !videoUrlInput.trim()}
                  style={{ padding: "10px 18px", borderRadius: 10, border: "1px solid rgba(212,175,102,0.6)", background: "#7b1d2e", color: "#fff", fontWeight: 600, cursor: "pointer", fontSize: 12.5 }}
                >
                  Push Live
                </button>
              </div>

              {uploadStatus && (
                <div style={{ display: "flex", alignItems: "center", gap: 8, marginTop: 14, padding: 10, borderRadius: 10, background: "rgba(45,155,100,0.15)", border: "1px solid #2d9b64", fontSize: 12.5 }}>
                  <CheckCircle2 size={16} color="#2d9b64" />
                  <span>{uploadStatus}</span>
                </div>
              )}
            </section>

            <section style={{ background: "#191621", border: "1px solid #2f2a3b", borderRadius: 16, padding: 18 }}>
              <div style={{ fontSize: 12, fontWeight: 700, color: "#d4af66", letterSpacing: "0.08em", marginBottom: 10 }}>
                LIVE 3D SCREEN STATUS
              </div>
              {activeTrailer ? (
                <div style={{ fontSize: 13, marginBottom: 10 }}>
                  Currently broadcasting: <strong>{activeTrailer.title}</strong>
                </div>
              ) : (
                <div style={{ fontSize: 12.5, color: "#7c7487", marginBottom: 10 }}>
                  Upload a clip on the left — every open 3D theater viewer switches instantly.
                </div>
              )}
              <iframe
                src={`${CINEMA_3D_BASE}?embed=1`}
                title="Live 3D Cinema Screen"
                style={{ width: "100%", height: 290, border: "1px solid #2f2a3b", borderRadius: 12, background: "#08070b" }}
              />
            </section>
          </div>
        )}

        {tab === "live3d" && (
          <section style={{ background: "#191621", border: "1px solid #2f2a3b", borderRadius: 16, padding: 12 }}>
            <iframe
              src={CINEMA_3D_BASE}
              title="Full Live 3D Cinema Booking View"
              style={{ width: "100%", height: "calc(100vh - 150px)", border: "none", borderRadius: 12, background: "#08070b" }}
            />
          </section>
        )}

        {tab !== "live3d" && (
          <>
            {!isSupabaseConfigured && (
              <div style={{ display: "flex", gap: 10, alignItems: "center", padding: 12, borderRadius: 12, background: "rgba(217,146,38,0.1)", border: "1px solid rgba(217,146,38,0.5)", marginBottom: 18, fontSize: 12.5 }}>
                <AlertCircle size={16} color="#d99226" />
                <span>
                  Video upload & real-time screen broadcast work locally right now via <code>{CINEMA_3D_BASE}</code>. Add <code>VITE_SUPABASE_URL</code> & <code>VITE_SUPABASE_ANON_KEY</code> for cloud DB tables.
                </span>
              </div>
            )}

            <div style={{ display: "grid", gridTemplateColumns: "repeat(4, minmax(0, 1fr))", gap: 14, marginBottom: 22 }}>
              <StatCard label="Movies" value={loading ? "…" : String(movies.length)} />
              <StatCard label="Active Cinemas" value={loading ? "…" : String(cinemas.length)} />
              <StatCard label="Recent Bookings" value={loading ? "…" : String(bookings.length)} />
              <StatCard label="Confirmed Revenue" value={loading ? "…" : `₹${Math.round(confirmedRevenue / 100).toLocaleString("en-IN")}`} />
            </div>

            <section style={{ background: "#191621", border: "1px solid #2f2a3b", borderRadius: 14, padding: 18 }}>
              {tab === "movies" && (
                <DataTable
                  headers={["Title", "Status", "Duration", "Rating", "Release"]}
                  rows={movies.map((m) => [m.title, m.status, `${m.duration_minutes}m`, String(m.rating), m.release_date])}
                />
              )}
              {tab === "cinemas" && (
                <DataTable
                  headers={["Cinema Name", "City", "Active"]}
                  rows={cinemas.map((c) => [c.name, c.city, c.is_active ? "Yes" : "No"])}
                />
              )}
              {(tab === "bookings" || tab === "overview" || tab === "shows") && (
                <DataTable
                  headers={["Booking Code", "Status", "Amount", "Created"]}
                  rows={bookings.map((b) => [b.booking_code, b.status, `₹${Math.round(b.total_paise / 100)}`, new Date(b.created_at).toLocaleString()])}
                />
              )}
            </section>
          </>
        )}
      </main>
    </div>
  );
}

function StatCard({ label, value }: { label: string; value: string }) {
  return (
    <div style={{ background: "#191621", border: "1px solid #2f2a3b", borderRadius: 14, padding: 16 }}>
      <div style={{ fontSize: 11, color: "#7c7487", letterSpacing: "0.08em", textTransform: "uppercase" }}>{label}</div>
      <div style={{ fontSize: 26, fontWeight: 700, color: "#d4af66", marginTop: 6 }}>{value}</div>
    </div>
  );
}

function DataTable({ headers, rows }: { headers: string[]; rows: string[][] }) {
  if (!rows.length) {
    return <div style={{ color: "#7c7487", fontSize: 13 }}>No cloud records loaded yet. Connect Supabase env vars to manage database rows.</div>;
  }
  return (
    <table style={{ width: "100%", borderCollapse: "collapse", fontSize: 13 }}>
      <thead>
        <tr>
          {headers.map((h) => (
            <th key={h} style={{ textAlign: "left", padding: "8px 10px", borderBottom: "1px solid #2f2a3b", color: "#d4af66", fontSize: 11, textTransform: "uppercase", letterSpacing: "0.06em" }}>
              {h}
            </th>
          ))}
        </tr>
      </thead>
      <tbody>
        {rows.map((r, i) => (
          <tr key={i}>
            {r.map((cell, ci) => (
              <td key={ci} style={{ padding: "10px", borderBottom: "1px solid #221e2c", color: "#f5f2ec" }}>
                {cell}
              </td>
            ))}
          </tr>
        ))}
      </tbody>
    </table>
  );
}
