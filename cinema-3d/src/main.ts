import { CinemaScene } from "./scene/CinemaScene";
import type { ManagedSeat } from "./seats/SeatManager";
import { RealtimeClient, type SeatMapSnapshot } from "./sync/RealtimeClient";
import type { CameraMode, SeatRecord } from "./types";

const params = new URLSearchParams(window.location.search);
const isEmbedded = params.get("embed") === "1";
const trailerParam = params.get("trailer");
const hallParam = params.get("hall") || "Audi 1 — Grand Premiere";

const appEl = document.getElementById("canvas-host")!;
const loaderEl = document.getElementById("loader")!;
const loaderBar = document.getElementById("loader-bar")!;
const toastEl = document.getElementById("toast")!;
const hudEl = document.getElementById("hud")!;
const playBtn = document.getElementById("btn-play") as HTMLButtonElement;
const muteBtn = document.getElementById("btn-mute") as HTMLButtonElement;
const seekBar = document.getElementById("seek-bar") as HTMLInputElement;
const timeLabel = document.getElementById("time-label")!;
const nowPlayingEl = document.getElementById("now-playing")!;
const uploadBtn = document.getElementById("btn-upload-video") as HTMLButtonElement;
const uploadInput = document.getElementById("video-upload-input") as HTMLInputElement;
const selTitle = document.getElementById("sel-title")!;
const selCountPill = document.getElementById("sel-count-pill");
const selChips = document.getElementById("sel-chips")!;
const fareTotal = document.getElementById("fare-total")!;
const fareOrig = document.getElementById("fare-orig");
const fareDiscount = document.getElementById("fare-discount");
const fareMeta = document.getElementById("fare-meta")!;
const bookBtn = document.getElementById("btn-book") as HTMLButtonElement;
const maxQtySel = document.getElementById("max-qty") as HTMLSelectElement;
const fpsBadge = document.getElementById("fps-badge")!;
const qualitySel = document.getElementById("quality-sel") as HTMLSelectElement;
const modalBackdrop = document.getElementById("modal-backdrop")!;
const modalContent = document.getElementById("modal-content")!;

if (isEmbedded) hudEl.classList.add("compact");

let activeShowId = "show-1930";
let currentSeatSnapshot: SeatMapSnapshot = {};
let isPlaying = false;
let isMuted = true;
let videoDuration = 0;
let isSeeking = false;
let holdTimerId = 0;
let activeBookingCode = "";
let activeHeldCodes: string[] = [];

let toastTimer = 0;
function showToast(msg: string) {
  toastEl.textContent = msg;
  toastEl.classList.add("visible");
  window.clearTimeout(toastTimer);
  toastTimer = window.setTimeout(() => toastEl.classList.remove("visible"), 3200);
}

function fmtTime(sec: number): string {
  if (!Number.isFinite(sec) || sec < 0) return "0:00";
  const m = Math.floor(sec / 60);
  const s = Math.floor(sec % 60).toString().padStart(2, "0");
  return `${m}:${s}`;
}

function calcFare(seats: ManagedSeat[]) {
  const originalSubtotal = seats.reduce((sum, s) => sum + s.pricePaise, 0);
  const discountPct = seats.length >= 3 ? 25 : seats.length === 2 ? 10 : 0;
  const discountPaise = Math.round((originalSubtotal * discountPct) / 100);
  const subtotal = originalSubtotal - discountPaise;
  const convenience = seats.length * 3500; // ₹35/seat
  const gst = Math.round(convenience * 0.18);
  return {
    originalTotal: originalSubtotal + convenience + gst,
    discountPct,
    discountPaise,
    subtotal,
    convenience,
    gst,
    total: subtotal + convenience + gst,
  };
}

function renderSelectionSheet(seats: ManagedSeat[]) {
  if (!seats.length) {
    selTitle.textContent = "Tap seats";
    if (selCountPill) selCountPill.textContent = "0 Seats";
    selChips.innerHTML = "";
    fareTotal.textContent = "₹0";
    if (fareOrig) fareOrig.style.display = "none";
    if (fareDiscount) fareDiscount.style.display = "none";
    fareMeta.textContent = "2+ seats: up to 25% off";
    bookBtn.disabled = true;
    bookBtn.textContent = "Proceed to Pay →";
    return;
  }

  const fare = calcFare(seats);
  const codes = seats.map((s) => s.seatCode).sort();
  selTitle.textContent = codes.join(", ");
  if (selCountPill) {
    selCountPill.textContent = `${seats.length} ${seats.length === 1 ? "Seat" : "Seats"}`;
  }
  selChips.innerHTML = "";
  fareTotal.textContent = `₹${Math.round(fare.total / 100).toLocaleString("en-IN")}`;
  if (fare.discountPct > 0) {
    if (fareOrig) {
      fareOrig.style.display = "inline";
      fareOrig.textContent = `₹${Math.round(fare.originalTotal / 100).toLocaleString("en-IN")}`;
    }
    if (fareDiscount) {
      fareDiscount.style.display = "inline-flex";
      fareDiscount.textContent = `${fare.discountPct}% OFF`;
    }
    fareMeta.textContent = seats.length >= 3 ? "Group Offer • 3+ seats" : "Duo Offer • 2 seats";
  } else {
    if (fareOrig) fareOrig.style.display = "none";
    if (fareDiscount) fareDiscount.style.display = "none";
    fareMeta.textContent = `Add 1 more seat to save 10%`;
  }
  bookBtn.disabled = false;
  bookBtn.textContent = "Proceed to Pay →";
}

function applySnapshotTo3D() {
  const all = cinema.getAllSeats();
  if (!all.length) return;
  const records: SeatRecord[] = all.map((s) => {
    const key = `${activeShowId}::${s.seatCode}`;
    const ov = currentSeatSnapshot[key];
    return {
      seatId: s.seatId,
      seatCode: s.seatCode,
      meshName: s.meshName,
      rowLabel: s.rowLabel,
      seatNumber: s.seatNumber,
      category: s.category,
      pricePaise: s.pricePaise,
      status: ov?.status ?? "available",
      heldByCurrentUser: ov?.owner === realtime.clientId,
      isAccessible: s.isAccessible,
    };
  });
  cinema.applySeatOverrides(records);
}

const cinema = new CinemaScene(appEl, {
  onProgress: (ratio) => {
    loaderBar.style.width = `${Math.round(ratio * 100)}%`;
  },
  onReady: (seatCount, hallName) => {
    loaderEl.classList.add("hidden");
    const hallEl = document.getElementById("hall-label");
    if (hallEl) hallEl.textContent = `${hallName} • ${seatCount} seats`;
    applySnapshotTo3D();
    renderSelectionSheet(cinema.getSelectedSeats());
  },
  onSelectionChange: (selected) => {
    renderSelectionSheet(selected);
  },
  onTrailerState: (playing, muted, error, title, currentTime, duration) => {
    isPlaying = playing;
    isMuted = muted;
    videoDuration = duration;
    playBtn.textContent = playing ? "❚❚ Pause" : "▶ Play";
    muteBtn.textContent = muted ? "🔇 Unmute" : "🔊 Mute";
    nowPlayingEl.textContent = title || "Official Trailer";
    timeLabel.textContent = `${fmtTime(currentTime)} / ${fmtTime(duration)}`;
    if (!isSeeking && duration > 0) {
      seekBar.value = String(Math.round((currentTime / duration) * 100));
    }
    if (error && !playing) showToast(error);
  },
  onCameraMode: (mode: CameraMode) => {
    document.querySelectorAll<HTMLButtonElement>("[data-cam]").forEach((btn) => {
      btn.classList.toggle("active", btn.dataset.cam === mode);
    });
  },
  onNotice: showToast,
  onFps: (fps) => {
    fpsBadge.textContent = `${fps} FPS`;
    fpsBadge.style.color = fps >= 55 ? "#6ee7a8" : fps >= 30 ? "#f6c978" : "#ff8b94";
  },
});

qualitySel.addEventListener("change", () => {
  cinema.setQuality(qualitySel.value as "low" | "medium" | "high");
  showToast(`Graphics tier: ${qualitySel.options[qualitySel.selectedIndex].text}`);
});

// Real-time SSE + BroadcastChannel client
const realtime = new RealtimeClient({
  onTrailer: (meta) => {
    if (meta?.url) {
      nowPlayingEl.textContent = meta.title;
      cinema.loadTrailer(meta.url, meta.title);
      showToast(`Now playing on screen: ${meta.title}`);
    }
  },
  onSeats: (snapshot) => {
    currentSeatSnapshot = snapshot;
    applySnapshotTo3D();
  },
});

// Controls wiring
playBtn.addEventListener("click", () => {
  if (isPlaying) cinema.pauseTrailer();
  else cinema.playTrailer();
});
muteBtn.addEventListener("click", () => cinema.setMuted(!isMuted));
seekBar.addEventListener("input", () => {
  isSeeking = true;
  if (videoDuration > 0) {
    cinema.seekTrailer((Number(seekBar.value) / 100) * videoDuration);
  }
});
seekBar.addEventListener("change", () => (isSeeking = false));

document.getElementById("btn-best")?.addEventListener("click", () => cinema.recommendBestSeats());
document.getElementById("btn-view")?.addEventListener("click", () => cinema.inspectSeatView(true));
document.getElementById("brightness")?.addEventListener("input", (e) => {
  cinema.setScreenBrightness(Number((e.target as HTMLInputElement).value));
});
maxQtySel.addEventListener("change", () => {
  cinema.setMaxTickets(Number(maxQtySel.value));
});
document.querySelectorAll<HTMLButtonElement>("[data-cam]").forEach((btn) => {
  btn.addEventListener("click", () => cinema.setCameraMode((btn.dataset.cam as CameraMode) ?? "overview"));
});

// Showtime switcher — each show maintains independent real-time seat inventory!
document.querySelectorAll<HTMLButtonElement>("[data-show]").forEach((btn) => {
  btn.addEventListener("click", () => {
    activeShowId = btn.dataset.show!;
    document.querySelectorAll<HTMLButtonElement>("[data-show]").forEach((b) =>
      b.classList.toggle("active", b === btn),
    );
    cinema.clearSelection();
    applySnapshotTo3D();
    showToast(`Switched to ${btn.textContent} showtime`);
  });
});

// Direct video upload right onto the 3D screen (broadcasts to all open viewers!)
uploadBtn.addEventListener("click", () => uploadInput.click());
uploadInput.addEventListener("change", async () => {
  const file = uploadInput.files?.[0];
  if (!file) return;
  uploadBtn.textContent = "Uploading…";
  uploadBtn.disabled = true;
  try {
    const title = file.name.replace(/\.[^.]+$/, "");
    await realtime.uploadTrailerFile(file, title);
    showToast(`Uploaded & playing "${title}" on the 3D screen!`);
  } catch (err) {
    // Static build fallback: play directly from local Blob URL on the 3D screen
    const blobUrl = URL.createObjectURL(file);
    cinema.loadTrailer(blobUrl, file.name);
    showToast(`Playing local video "${file.name}" on 3D screen (${String(err)})`);
  } finally {
    uploadBtn.textContent = "↑ Upload Video";
    uploadBtn.disabled = false;
    uploadInput.value = "";
  }
});

// Deterministic SVG QR visual (encodes booking ID pattern cleanly for ticket preview)
function buildTicketQrSvg(code: string): string {
  const n = 21;
  let hash = 2166136261;
  for (let i = 0; i < code.length; i++) {
    hash ^= code.charCodeAt(i);
    hash = Math.imul(hash, 16777619);
  }
  const rects: string[] = [];
  for (let r = 0; r < n; r++) {
    for (let c = 0; c < n; c++) {
      const inFinder = (r < 7 && c < 7) || (r < 7 && c >= n - 7) || (r >= n - 7 && c < 7);
      let dark = false;
      if (inFinder) {
        const lr = r >= n - 7 ? r - (n - 7) : r;
        const lc = c >= n - 7 ? c - (n - 7) : c;
        dark = lr === 0 || lr === 6 || lc === 0 || lc === 6 || (lr >= 2 && lr <= 4 && lc >= 2 && lc <= 4);
      } else {
        hash ^= (r * 31 + c * 17) & 0xff;
        hash = Math.imul(hash, 16777619);
        dark = (hash & 1) === 1;
      }
      if (dark) rects.push(`<rect x="${c * 6}" y="${r * 6}" width="6" height="6" fill="#09080c"/>`);
    }
  }
  return `<svg width="126" height="126" viewBox="0 0 ${n * 6} ${n * 6}" xmlns="http://www.w3.org/2000/svg">${rects.join("")}</svg>`;
}

// BookMyShow / District-style atomic seat hold + fare breakdown + confirmation flow
bookBtn.addEventListener("click", async () => {
  const selected = cinema.getSelectedSeats();
  if (!selected.length) return;
  const codes = selected.map((s) => s.seatCode);
  const fare = calcFare(selected);
  activeBookingCode = `LUM-${Math.random().toString(36).slice(2, 10).toUpperCase()}`;
  activeHeldCodes = codes;

  // Attempt atomic real-time hold on SSE server
  try {
    const res = await realtime.updateSeats({
      showId: activeShowId,
      seatCodes: codes,
      status: "held",
      holdSeconds: 300,
      bookingCode: activeBookingCode,
    });
    if (!res.ok) {
      showToast(`Seat(s) ${res.blocked?.join(", ")} were just held or booked!`);
      return;
    }
  } catch {
    // static mode — proceed locally
  }

  let secsLeft = 300;
  const renderCheckout = () => {
    const mm = String(Math.floor(secsLeft / 60)).padStart(2, "0");
    const ss = String(secsLeft % 60).padStart(2, "0");
    modalContent.innerHTML = `
      <div style="font-size:11px;letter-spacing:0.2em;color:var(--gold);font-weight:700">LUMIERE CHECKOUT</div>
      <h2>${hallParam}</h2>
      <div style="font-size:12px;color:var(--muted)">Showtime: ${activeShowId.replace("show-", "").replace(/(\d{2})(\d{2})/, "$1:$2")} • ${codes.join(", ")}</div>
      <div class="timer-banner">
        <span>Seats locked in real time</span>
        <span id="hold-clock">${mm}:${ss}</span>
      </div>
      <div class="fare-row"><span>Tickets (${codes.length})</span><span>₹${Math.round(fare.subtotal / 100)}</span></div>
      <div class="fare-row"><span>Convenience Fee (₹35 × ${codes.length})</span><span>₹${Math.round(fare.convenience / 100)}</span></div>
      <div class="fare-row"><span>GST (18% on fee)</span><span>₹${Math.round(fare.gst / 100)}</span></div>
      <div class="fare-row total"><span>Total Payable</span><span>₹${Math.round(fare.total / 100)}</span></div>
      <p style="font-size:11px;color:var(--muted);margin-top:8px">
        Local preview checkout (connect Supabase + Razorpay Edge Functions for live card/UPI capture).
      </p>
      <div style="display:flex;gap:10px;margin-top:16px">
        <button class="btn" id="m-cancel" style="flex:1">Release Seats</button>
        <button class="btn primary" id="m-confirm" style="flex:1.4">Confirm Booking</button>
      </div>
    `;
    modalBackdrop.classList.add("open");

    modalContent.querySelector("#m-cancel")?.addEventListener("click", async () => {
      window.clearInterval(holdTimerId);
      await realtime.updateSeats({ showId: activeShowId, seatCodes: activeHeldCodes, status: "available" }).catch(() => {});
      modalBackdrop.classList.remove("open");
      cinema.clearSelection();
      showToast("Seat hold released.");
    });

    modalContent.querySelector("#m-confirm")?.addEventListener("click", async () => {
      window.clearInterval(holdTimerId);
      await realtime
        .updateSeats({
          showId: activeShowId,
          seatCodes: activeHeldCodes,
          status: "booked",
          bookingCode: activeBookingCode,
        })
        .catch(() => {});
      cinema.clearSelection();
      modalContent.innerHTML = `
        <div style="text-align:center">
          <div style="font-size:11px;letter-spacing:0.24em;color:var(--gold);font-weight:700">BOOKING CONFIRMED</div>
          <h2 style="margin-top:4px">${activeBookingCode}</h2>
          <div style="font-size:12.5px;color:var(--muted);margin-top:4px">${hallParam} • Seats: <strong style="color:#fff">${activeHeldCodes.join(", ")}</strong></div>
          <div class="qr-box">${buildTicketQrSvg(activeBookingCode)}</div>
          <div style="font-size:12px;color:var(--muted)">Preview QR generated — seats marked <span style="color:#ff7b88">BOOKED</span> in real time across all open tabs.</div>
          <button class="btn primary" id="m-done" style="width:100%;margin-top:16px">Back to 3D Auditorium</button>
        </div>
      `;
      modalContent.querySelector("#m-done")?.addEventListener("click", () => {
        modalBackdrop.classList.remove("open");
      });
    });
  };

  renderCheckout();
  window.clearInterval(holdTimerId);
  holdTimerId = window.setInterval(() => {
    secsLeft -= 1;
    const clk = document.getElementById("hold-clock");
    if (clk) clk.textContent = `${String(Math.floor(secsLeft / 60)).padStart(2, "0")}:${String(secsLeft % 60).padStart(2, "0")}`;
    if (secsLeft <= 0) {
      window.clearInterval(holdTimerId);
      modalBackdrop.classList.remove("open");
      showToast("Reservation timer expired. Seats released.");
    }
  }, 1000);
});

// Dual-capsule glass control buttons
document.getElementById("btn-reset-seats")?.addEventListener("click", () => {
  cinema.clearSelection();
  showToast("Selection cleared");
});
document.getElementById("btn-view-legend")?.addEventListener("click", () => {
  modalContent.innerHTML = `
    <h2>Seat States & Pricing</h2>
    <div style="font-size:12px;color:var(--muted);margin-bottom:12px">${hallParam}</div>
    <div class="fare-row"><span><i class="sw se" style="margin-right:6px"></i>Selected</span><span>Highlighted in cyan</span></div>
    <div class="fare-row"><span><i class="sw un" style="margin-right:6px"></i>Available</span><span>Tap to reserve</span></div>
    <div class="fare-row"><span><i class="sw he" style="margin-right:6px"></i>Held (5 min)</span><span>Reserved temporarily</span></div>
    <div class="fare-row"><span><i class="sw bo" style="margin-right:6px"></i>Occupied</span><span>Already booked</span></div>
    <div class="fare-row total"><span>Executive (A–B)</span><span style="color:var(--gold)">₹320</span></div>
    <div class="fare-row"><span>Premium (C–D)</span><span style="color:var(--gold)">₹480</span></div>
    <div class="fare-row"><span>VIP Sofa (E–F)</span><span style="color:var(--gold)">₹720</span></div>
    <div class="fare-row"><span>Club Recliner (G)</span><span style="color:var(--gold)">₹1,150</span></div>
    <button class="btn gold-cta" id="m-close-leg" style="width:100%;margin-top:14px">Done</button>
  `;
  modalBackdrop.classList.add("open");
  modalContent.querySelector("#m-close-leg")?.addEventListener("click", () => modalBackdrop.classList.remove("open"));
});
document.getElementById("btn-share-map")?.addEventListener("click", async () => {
  const selected = cinema.getSelectedSeats().map((s) => s.seatCode).sort();
  const shareUrl = `${window.location.origin}${window.location.pathname}?show=${encodeURIComponent(activeShowId)}&seats=${encodeURIComponent(selected.join(","))}`;
  try {
    await navigator.clipboard.writeText(shareUrl);
    showToast("Proposed seat-map link copied! (Not yet booked)");
  } catch {
    showToast(selected.length ? `Proposed seats: ${selected.join(", ")}` : "Select seats to share");
  }
});

// Boot the auditorium immediately
void cinema.loadCinema({
  hallName: hallParam,
  trailerUrl:
    trailerParam ||
    (!isEmbedded
      ? "https://commondatastorage.googleapis.com/gtv-videos-bucket/sample/TearsOfSteel.mp4"
      : undefined),
});
