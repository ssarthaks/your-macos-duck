import { Check, Minus, X } from "lucide-react";

type Status = "yes" | "partial" | "no" | "neutral";

interface Cell {
  status: Status;
  text: string;
}

interface Row {
  feature: string;
  myduck: Cell;
  electron: Cell;
  appstore: Cell;
}

const COLUMNS = [
  { key: "myduck", label: "MyDuck" },
  { key: "electron", label: "Browser / Electron Pets" },
  { key: "appstore", label: "Paid Mac Mascot Apps" },
] as const;

const ROWS: Row[] = [
  {
    feature: "Price",
    myduck: { status: "yes", text: "Free & open source (MIT)" },
    electron: { status: "yes", text: "Usually free" },
    appstore: { status: "no", text: "Paid license or subscription" },
  },
  {
    feature: "Native macOS runtime",
    myduck: { status: "yes", text: "Swift 6, AppKit, CoreGraphics & SceneKit" },
    electron: { status: "no", text: "Chromium / Electron runtime overhead" },
    appstore: { status: "yes", text: "Native Swift / Cocoa" },
  },
  {
    feature: "Duck styles included",
    myduck: { status: "yes", text: "Shuba Duck, Yellow Duckling & real-time 3D White Duck" },
    electron: { status: "partial", text: "Single 2D sprite sheet" },
    appstore: { status: "partial", text: "Additional styles locked behind IAP" },
  },
  {
    feature: "Physics & interactions",
    myduck: { status: "yes", text: "Click & throw bounce physics, pokes, spin dance & snacks" },
    electron: { status: "partial", text: "Basic walk loop only" },
    appstore: { status: "yes", text: "Mouse interactions" },
  },
  {
    feature: "Full-screen & sleep politeness",
    myduck: { status: "yes", text: "Auto-hides in full-screen apps and pauses on sleep/lock" },
    electron: { status: "no", text: "Often floats over videos or slides" },
    appstore: { status: "yes", text: "Hides in full-screen" },
  },
  {
    feature: "Privacy & network",
    myduck: { status: "yes", text: "100% offline — zero analytics or network calls" },
    electron: { status: "partial", text: "Varies by extension/app" },
    appstore: { status: "yes", text: "Local" },
  },
];

function StatusCell({ cell }: { cell: Cell }) {
  if (cell.status === "neutral") return <span>{cell.text}</span>;
  const Icon = cell.status === "yes" ? Check : cell.status === "partial" ? Minus : X;
  const tone =
    cell.status === "yes"
      ? "bg-emerald-50 text-emerald-700 border-emerald-200/80"
      : cell.status === "partial"
        ? "bg-amber-50 text-amber-700 border-amber-200/80"
        : "bg-rose-50 text-rose-700 border-rose-200/80";

  return (
    <span className="flex items-start gap-2 text-left">
      <span
        className={`mt-0.5 inline-flex h-4 w-4 shrink-0 items-center justify-center rounded-full border ${tone}`}
      >
        <Icon className="h-2.5 w-2.5" strokeWidth={3} aria-hidden="true" />
      </span>
      <span>{cell.text}</span>
    </span>
  );
}

export function ComparisonTable() {
  return (
    <div className="liquid-glass-card mx-auto mt-14 w-full max-w-5xl overflow-hidden rounded-3xl">
      <div className="overflow-x-auto">
        <table className="w-full min-w-[700px] text-left text-sm">
          <caption className="sr-only">
            MyDuck compared with Electron desktop pets and paid Mac mascot apps
          </caption>
          <thead>
            <tr className="border-b border-slate-200">
              <th scope="col" className="w-[24%] px-5 py-4 font-semibold text-slate-900 sm:px-7">
                Feature
              </th>
              {COLUMNS.map((col) => (
                <th
                  key={col.key}
                  scope="col"
                  className={`w-[25%] px-4 py-4 font-bold ${
                    col.key === "myduck"
                      ? "bg-[#d97706]/[0.08] text-[#b45309]"
                      : "text-slate-900"
                  }`}
                >
                  {col.label}
                </th>
              ))}
            </tr>
          </thead>
          <tbody>
            {ROWS.map((row) => (
              <tr key={row.feature} className="border-b border-slate-100 last:border-0">
                <th scope="row" className="px-5 py-3.5 align-top font-semibold text-slate-800 sm:px-7">
                  {row.feature}
                </th>
                {COLUMNS.map((col) => (
                  <td
                    key={col.key}
                    className={`px-4 py-3.5 align-top text-xs sm:text-sm leading-relaxed ${
                      col.key === "myduck"
                        ? "bg-[#d97706]/[0.08] font-medium text-slate-900"
                        : "text-slate-600"
                    }`}
                  >
                    <StatusCell cell={row[col.key]} />
                  </td>
                ))}
              </tr>
            ))}
          </tbody>
        </table>
      </div>
    </div>
  );
}
