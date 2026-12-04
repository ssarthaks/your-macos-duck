"use client";

import { useEffect, useRef, useState } from "react";
import { Cookie, Sparkles, Volume2, Wind } from "lucide-react";

type DuckStyleId = "shuba" | "yellow" | "white3d";
type PersonalityId = "Default" | "Lazy" | "Curious" | "Energetic" | "Shy";

const PERSONALITIES: readonly { id: PersonalityId; note: string }[] = [
  { id: "Default", note: "A calm, balanced little duck." },
  { id: "Lazy", note: "Sleeps most of the time and rarely bothers to walk." },
  { id: "Curious", note: "Explores constantly, pecking and looking at everything." },
  { id: "Energetic", note: "Full of beans — jumps and dances a lot." },
  { id: "Shy", note: "Scurries away when your cursor comes close." },
];

function playSynthesizedQuack() {
  try {
    const AudioCtx = window.AudioContext || (window as unknown as { webkitAudioContext: typeof AudioContext }).webkitAudioContext;
    if (!AudioCtx) return;
    const ctx = new AudioCtx();
    const now = ctx.currentTime;

    const osc = ctx.createOscillator();
    const filter = ctx.createBiquadFilter();
    const gain = ctx.createGain();

    osc.type = "sawtooth";
    osc.frequency.setValueAtTime(340, now);
    osc.frequency.exponentialRampToValueAtTime(220, now + 0.14);

    filter.type = "bandpass";
    filter.frequency.setValueAtTime(1100, now);
    filter.Q.setValueAtTime(2.8, now);

    gain.gain.setValueAtTime(0.001, now);
    gain.gain.exponentialRampToValueAtTime(0.18, now + 0.02);
    gain.gain.exponentialRampToValueAtTime(0.001, now + 0.17);

    osc.connect(filter);
    filter.connect(gain);
    gain.connect(ctx.destination);

    osc.start(now);
    osc.stop(now + 0.18);
    osc.onended = () => {
      void ctx.close();
    };
  } catch {
    // Ignore if audio context is blocked.
  }
}

export function DuckInteractiveStage() {
  const [styleId, setStyleId] = useState<DuckStyleId>("shuba");
  const [personality, setPersonality] = useState<PersonalityId>("Default");
  const [posX, setPosX] = useState(50);
  const [facingRight, setFacingRight] = useState(true);
  const [status, setStatus] = useState("Wandering around your desktop");
  const [actionAnim, setActionAnim] = useState<"idle" | "fling" | "dance" | "snack">("idle");
  const [snackX, setSnackX] = useState<number | null>(null);
  const timerRef = useRef<number | null>(null);

  useEffect(() => {
    const stepMs =
      personality === "Energetic" ? 1200 : personality === "Lazy" ? 3200 : 2000;
    const id = window.setInterval(() => {
      setPosX((prev) => {
        if (personality === "Lazy" && Math.random() < 0.55) {
          setStatus("Taking a quick nap");
          return prev;
        }
        const delta = (Math.random() - 0.5) * (personality === "Energetic" ? 42 : 28);
        const next = Math.max(12, Math.min(88, prev + delta));
        setFacingRight(next >= prev);
        setStatus(
          personality === "Curious"
            ? "Investigating your cursor"
            : personality === "Shy"
              ? "Peeking from a safe corner"
              : "Wandering across your screen",
        );
        return next;
      });
    }, stepMs);
    return () => window.clearInterval(id);
  }, [personality]);

  const triggerAction = (kind: "fling" | "dance" | "snack") => {
    if (timerRef.current) window.clearTimeout(timerRef.current);
    setActionAnim(kind);
    if (kind === "fling") {
      const target = posX > 50 ? 18 : 82;
      setFacingRight(target > posX);
      setPosX(target);
      setStatus("Wheee! Bounced off the screen edge");
      playSynthesizedQuack();
    } else if (kind === "dance") {
      setStatus("Spin dancing!");
    } else if (kind === "snack") {
      const target = Math.max(18, Math.min(82, posX + (posX > 50 ? -24 : 24)));
      setSnackX(target);
      setFacingRight(target > posX);
      setPosX(target);
      setStatus("Waddling over for a snack!");
      playSynthesizedQuack();
    }
    timerRef.current = window.setTimeout(() => {
      setActionAnim("idle");
      setSnackX(null);
    }, 1100);
  };

  return (
    <div id="preview" className="relative z-20 mx-auto w-full max-w-4xl">
      <div className="mb-4 flex flex-wrap items-center justify-between gap-3 text-xs sm:text-sm text-slate-600">
        <span>Interactive duck stage · switch styles, personalities, or fling the duck</span>
        <div
          role="group"
          aria-label="Choose duck style"
          className="inline-flex rounded-xl border border-slate-200 bg-white/85 p-1 shadow-xs"
        >
          {(
            [
              { id: "shuba", label: "Shuba Duck" },
              { id: "yellow", label: "Yellow Duckling" },
              { id: "white3d", label: "3D White Duck" },
            ] as const
          ).map((item) => (
            <button
              key={item.id}
              type="button"
              aria-pressed={styleId === item.id}
              onClick={() => setStyleId(item.id)}
              className={`cursor-pointer rounded-lg px-3 py-1.5 text-xs font-semibold transition ${
                styleId === item.id
                  ? "bg-[#d97706] text-white shadow-xs"
                  : "text-slate-600 hover:text-slate-900"
              }`}
            >
              {item.label}
            </button>
          ))}
        </div>
      </div>

      <div className="liquid-glass-dark overflow-hidden rounded-3xl text-white">
        {/* Simulated macOS menu bar strip */}
        <div className="flex items-center justify-between border-b border-white/10 bg-black/30 px-4 py-2 text-[11px] text-slate-300">
          <div className="flex items-center gap-3 font-medium">
            <span className="font-bold text-white">MyDuck</span>
            <span className="hidden sm:inline text-slate-400">· {status}</span>
          </div>
          <div className="flex items-center gap-2">
            <span className="rounded-full bg-white/10 px-2 py-0.5 text-[10px] font-semibold text-amber-300">
              {personality}
            </span>
            <span className="text-slate-400">macOS 14+</span>
          </div>
        </div>

        {/* Interactive Stage */}
        <div className="relative h-60 w-full overflow-hidden bg-[radial-gradient(circle_at_50%_20%,rgba(245,158,11,0.18),rgba(15,23,42,0.96)_72%)] sm:h-72">
          {/* Subtle desktop window silhouette */}
          <div className="pointer-events-none absolute inset-x-8 top-6 bottom-12 rounded-2xl border border-white/10 bg-white/[0.03] p-4">
            <div className="flex gap-1.5">
              <span className="h-2.5 w-2.5 rounded-full bg-rose-400/70" />
              <span className="h-2.5 w-2.5 rounded-full bg-amber-400/70" />
              <span className="h-2.5 w-2.5 rounded-full bg-emerald-400/70" />
            </div>
            <div className="mt-4 space-y-2 opacity-30">
              <div className="h-2.5 w-40 rounded bg-white/30" />
              <div className="h-2.5 w-64 rounded bg-white/20" />
              <div className="h-2.5 w-52 rounded bg-white/15" />
            </div>
          </div>

          {/* Snack crumb */}
          {snackX !== null && (
            <div
              className="absolute bottom-5 -translate-x-1/2 animate-bounce text-amber-300"
              style={{ left: `${snackX}%` }}
              aria-hidden="true"
            >
              <Cookie className="h-5 w-5" />
            </div>
          )}

          {/* Duck actor */}
          <button
            type="button"
            onClick={() => triggerAction("fling")}
            aria-label="Click duck to fling and quack"
            style={{
              left: `${posX}%`,
              transform: `translate(-50%, ${actionAnim === "fling" ? "-84px" : actionAnim === "dance" ? "-22px" : "0px"}) scaleX(${facingRight ? 1 : -1}) rotate(${actionAnim === "fling" ? "360deg" : actionAnim === "dance" ? "18deg" : "0deg"})`,
            }}
            className="absolute bottom-4 cursor-pointer transition-all duration-700 ease-out focus-visible:outline-2 focus-visible:outline-amber-400"
          >
            {styleId === "shuba" ? (
              <img
                src="/shuba-duck.gif"
                alt="Shuba Duck dancing"
                className="h-20 w-20 object-contain drop-shadow-[0_8px_16px_rgba(0,0,0,0.45)] sm:h-24 sm:w-24"
              />
            ) : styleId === "yellow" ? (
              <svg
                viewBox="0 0 80 80"
                className="h-20 w-20 drop-shadow-[0_8px_16px_rgba(0,0,0,0.45)] sm:h-24 sm:w-24"
                aria-hidden="true"
              >
                <ellipse cx="40" cy="48" rx="22" ry="18" fill="#facc15" />
                <circle cx="48" cy="27" r="14" fill="#fde047" />
                <ellipse cx="62" cy="29" rx="8" ry="4.5" fill="#f97316" />
                <circle cx="52" cy="24" r="2.6" fill="#0f172a" />
                <circle cx="52.8" cy="23.2" r="0.9" fill="#ffffff" />
                <ellipse cx="34" cy="49" rx="11" ry="7" fill="#eab308" />
                <path d="M34 65 L31 73 M45 65 L47 73" stroke="#ea580c" strokeWidth="3.5" strokeLinecap="round" />
              </svg>
            ) : (
              <svg
                viewBox="0 0 80 80"
                className="h-20 w-20 drop-shadow-[0_12px_20px_rgba(0,0,0,0.55)] sm:h-24 sm:w-24"
                aria-hidden="true"
              >
                <defs>
                  <radialGradient id="duck3d" cx="35%" cy="30%" r="70%">
                    <stop offset="0%" stopColor="#ffffff" />
                    <stop offset="70%" stopColor="#e2e8f0" />
                    <stop offset="100%" stopColor="#94a3b8" />
                  </radialGradient>
                </defs>
                <ellipse cx="40" cy="69" rx="20" ry="4" fill="rgba(0,0,0,0.45)" />
                <ellipse cx="39" cy="48" rx="22" ry="17" fill="url(#duck3d)" />
                <circle cx="48" cy="27" r="13.5" fill="url(#duck3d)" />
                <ellipse cx="62" cy="29" rx="8.5" ry="4.2" fill="#f59e0b" />
                <circle cx="52" cy="24" r="2.5" fill="#0f172a" />
                <circle cx="52.7" cy="23.2" r="0.9" fill="#ffffff" />
                <path d="M34 64 L32 70 M45 64 L47 70" stroke="#f59e0b" strokeWidth="3.2" strokeLinecap="round" />
              </svg>
            )}
          </button>
        </div>

        {/* Controls Footer */}
        <div className="flex flex-wrap items-center justify-between gap-3 border-t border-white/10 bg-black/25 px-4 py-3">
          <div className="flex flex-wrap items-center gap-1.5">
            {PERSONALITIES.map((p) => (
              <button
                key={p.id}
                type="button"
                title={p.note}
                onClick={() => setPersonality(p.id)}
                className={`cursor-pointer rounded-full px-2.5 py-1 text-[11px] font-medium transition ${
                  personality === p.id
                    ? "bg-amber-500/25 text-amber-200 ring-1 ring-amber-400/50"
                    : "bg-white/[0.06] text-slate-300 hover:bg-white/10 hover:text-white"
                }`}
              >
                {p.id}
              </button>
            ))}
          </div>

          <div className="flex flex-wrap items-center gap-2">
            <button
              type="button"
              onClick={() => triggerAction("fling")}
              className="cursor-pointer inline-flex items-center gap-1.5 rounded-lg bg-[#d97706] px-3 py-1.5 text-xs font-semibold text-white transition hover:bg-[#b45309]"
            >
              <Wind className="h-3.5 w-3.5" aria-hidden="true" />
              Fling Duck
            </button>
            <button
              type="button"
              onClick={() => triggerAction("snack")}
              className="cursor-pointer inline-flex items-center gap-1.5 rounded-lg border border-white/15 bg-white/[0.06] px-3 py-1.5 text-xs font-medium text-white/90 transition hover:bg-white/12"
            >
              <Cookie className="h-3.5 w-3.5" aria-hidden="true" />
              Drop Snack
            </button>
            <button
              type="button"
              onClick={() => triggerAction("dance")}
              className="cursor-pointer inline-flex items-center gap-1.5 rounded-lg border border-white/15 bg-white/[0.06] px-3 py-1.5 text-xs font-medium text-white/90 transition hover:bg-white/12"
            >
              <Sparkles className="h-3.5 w-3.5" aria-hidden="true" />
              Dance
            </button>
            <button
              type="button"
              onClick={() => playSynthesizedQuack()}
              className="cursor-pointer inline-flex items-center gap-1.5 rounded-lg border border-white/15 bg-white/[0.06] px-3 py-1.5 text-xs font-medium text-white/90 transition hover:bg-white/12"
            >
              <Volume2 className="h-3.5 w-3.5" aria-hidden="true" />
              Quack
            </button>
          </div>
        </div>
      </div>
    </div>
  );
}
