"use client";

import { useState } from "react";
import { Check, Copy, Download } from "lucide-react";
import { BREW_COMMAND, GITHUB_URL, MAC_DMG_URL, MYDUCK_VERSION } from "@/lib/seo";

export function MyDuckBrewBar() {
  const [state, setState] = useState<"idle" | "copied" | "failed">("idle");

  async function handleCopy() {
    try {
      await navigator.clipboard.writeText(BREW_COMMAND);
      setState("copied");
    } catch {
      setState("failed");
    }
    setTimeout(() => setState("idle"), 2000);
  }

  return (
    <div className="liquid-glass-dark flex items-center gap-2 rounded-xl py-3 pr-2.5 pl-4">
      <span aria-hidden="true" className="font-mono-code text-sm font-bold text-amber-300 select-none">
        $
      </span>
      <code className="min-w-0 flex-1 overflow-x-auto font-mono-code text-[0.875rem] whitespace-nowrap text-slate-100 sm:text-[0.925rem]">
        {BREW_COMMAND}
      </code>
      <button
        type="button"
        onClick={() => void handleCopy()}
        aria-label={`Copy: ${BREW_COMMAND}`}
        className="inline-flex h-8 shrink-0 cursor-pointer items-center gap-1.5 rounded-lg border border-slate-700/80 bg-slate-800/90 px-3 text-xs font-semibold text-slate-200 shadow-xs transition-colors hover:bg-slate-700 hover:text-white"
      >
        {state === "copied" ? (
          <Check className="h-3.5 w-3.5 text-emerald-400" aria-hidden="true" />
        ) : (
          <Copy className="h-3.5 w-3.5 text-slate-300" aria-hidden="true" />
        )}
        <span aria-live="polite">
          {state === "copied" ? "Copied" : state === "failed" ? "Failed" : "Copy"}
        </span>
      </button>
    </div>
  );
}

export function InstallBar() {
  return (
    <div className="mx-auto w-full max-w-2xl text-left">
      <div className="mb-6 flex flex-col items-center text-center">
        <div className="flex flex-wrap items-center justify-center gap-3">
          <a
            href={MAC_DMG_URL}
            className="home-button home-button-primary min-h-0 py-3 px-8 sm:py-3.5 sm:px-9 text-base sm:text-lg font-semibold shadow-md hover:shadow-lg"
          >
            <Download className="h-5 w-5 shrink-0" aria-hidden="true" />
            <span>Download Now (.dmg)</span>
          </a>
          <a
            href={GITHUB_URL}
            target="_blank"
            rel="noopener noreferrer"
            className="home-button home-button-glass min-h-0 py-3 px-6 text-sm sm:text-base font-semibold"
          >
            View on GitHub ↗
          </a>
        </div>

        <p className="mt-2.5 text-xs text-slate-500">
          Version {MYDUCK_VERSION} · macOS 14 Sonoma or later · Apple Silicon &amp; Intel ·{" "}
          <span className="font-semibold text-slate-700">Free &amp; Open Source</span>
        </p>
      </div>

      <div className="space-y-2.5">
        <MyDuckBrewBar />
        <p className="text-center text-xs text-slate-500">
          Update anytime with{" "}
          <code className="rounded bg-slate-200/70 px-1.5 py-0.5 font-mono-code text-[11px] text-slate-700">
            brew upgrade --cask myduck
          </code>
        </p>
      </div>
    </div>
  );
}
