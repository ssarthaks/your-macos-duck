export const SITE_URL = "https://myduck.sarthaksharma.com.np";
export const STUDIO_NAME = "Sarthak Labs";
export const STUDIO_URL = "https://www.sarthaksharma.com.np/apps";
export const OWNER_NAME = "Sarthak Sharma";
export const OWNER_URL = "https://www.sarthaksharma.com.np/";
export const CASE_STUDY_URL = "https://www.sarthaksharma.com.np/projects/myduck";
export const GITHUB_URL = "https://github.com/ssarthaks/your-macos-duck";
export const RELEASES_URL = `${GITHUB_URL}/releases`;
export const CONTACT_URL = "https://sarthaksharma.com.np/contact";
export const LINKEDIN_URL = "https://www.linkedin.com/in/ssarthaks/";
export const MYDUCK_VERSION = "1.0.8";
export const BREW_COMMAND = "brew install --cask ssarthaks/tap/myduck";
export const MAC_DMG_URL = `${GITHUB_URL}/releases/download/v${MYDUCK_VERSION}/MyDuck-${MYDUCK_VERSION}.dmg`;

export const MYDUCK_TITLE = "MyDuck — A Fun Desktop Duck Buddy for macOS";
export const MYDUCK_DESCRIPTION =
  "MyDuck is a tiny, chaotic desktop duck buddy for macOS 14+ that walks across your screen, dances, naps, quacks, and bounces off screen edges when you throw it. Choose Shuba Duck, Yellow Duckling, or 3D White Duck.";

export const MYDUCK_KEYWORDS = [
  "MyDuck",
  "MyDuck macOS",
  "macOS desktop duck",
  "Shuba duck macOS",
  "desktop buddy Mac",
  "Swift 6 macOS fun project",
  "SceneKit 3D duck macOS",
  "Sarthak Labs",
  "Sarthak Sharma",
];

export interface ReleaseEntry {
  readonly version: string;
  readonly date: string;
  readonly title: string;
  readonly highlights: readonly string[];
}

export const MYDUCK_RELEASES: readonly ReleaseEntry[] = [
  {
    version: "1.0.8",
    date: "2026-11-27",
    title: "Renamed DuckBar to MyDuck",
    highlights: [
      "Unified app naming, bundle metadata, DMG packaging, and Homebrew cask under MyDuck.",
    ],
  },
  {
    version: "1.0.7",
    date: "2026-11-27",
    title: "5 duck size presets (36pt to 72pt)",
    highlights: [
      "Pick from Tiny (36pt) up to Default (72pt) across onboarding, menu bar controls, and Settings.",
    ],
  },
  {
    version: "1.0.6",
    date: "2026-11-27",
    title: "Stay in Place, Keep Awake & Top/Bottom Strip modes",
    highlights: [
      "Let your duck pace left and right along the top or bottom edge of your screen, or toggle Stay in Place and Keep Duck Awake.",
    ],
  },
  {
    version: "1.0.5",
    date: "2026-11-27",
    title: "All 3 duck styles & custom app icon",
    highlights: [
      "Switch anytime between Shuba Duck (Primary), Yellow Duckling (Secondary), and the real-time SceneKit 3D White Duck (Ternary).",
    ],
  },
  {
    version: "1.0.0",
    date: "2026-11-27",
    title: "First release: desktop duck with throw physics",
    highlights: [
      "Click-and-throw screen-edge bounce physics, 5 personalities, synthesized quacks, and full-screen auto-hide.",
    ],
  },
];

export function releaseUrl(version: string): string {
  return `${GITHUB_URL}/releases/tag/v${version}`;
}

export function formatReleaseDate(iso: string): string {
  const [year, month, day] = iso.split("-").map(Number);
  const names = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"];
  return `${day} ${names[(month ?? 1) - 1]} ${year}`;
}

export const MYDUCK_FAQS = [
  {
    question: "What does MyDuck actually do?",
    answer:
      "MyDuck puts a cheerful tiny duck buddy on your macOS desktop that walks, dances, naps, eats dropped snacks, quacks, and tumbles off screen edges when you grab and throw it. It's built purely for fun rather than productivity.",
  },
  {
    question: "Which ducks and personalities are included?",
    answer:
      "You can switch anytime between Shuba Duck (animated white dancing duck), Yellow Duckling (procedural vector duckling), and 3D White Duck (real-time SceneKit model with soft shadows), plus 5 personalities: Default, Lazy, Curious, Energetic, and Shy.",
  },
  {
    question: "Will MyDuck get in the way during full-screen videos or presentations?",
    answer:
      "No. MyDuck hides automatically when a full-screen app is active, pauses when your Mac sleeps or locks, and lets you toggle Stay in Place or switch to walking quietly along the top or bottom edge.",
  },
  {
    question: "Is MyDuck free and open source?",
    answer:
      "Yes. MyDuck is completely free, open source on GitHub (ssarthaks/your-macos-duck), works 100% offline with zero telemetry, and installs as a universal macOS 14+ DMG or Homebrew cask.",
  },
  {
    question: "Why does macOS show a security warning on first launch?",
    answer:
      "MyDuck is ad-hoc signed without an Apple Developer ID certificate yet. Open System Settings → Privacy & Security, scroll down to MyDuck, and click Open Anyway once.",
  },
] as const;
