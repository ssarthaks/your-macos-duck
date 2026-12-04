import Image from "next/image";
import type { ComponentType, ReactNode, SVGProps } from "react";
import {
  ArrowRight,
  Check,
  Code2,
  Cookie,
  Download,
  Feather,
  Laptop,
  Maximize2,
  Moon,
  Smile,
  Sparkles,
  Volume2,
  Wind,
} from "lucide-react";
import { ComparisonTable } from "@/components/ComparisonTable";
import { DuckInteractiveStage } from "@/components/DuckInteractiveStage";
import { FaqAccordion } from "@/components/FaqAccordion";
import { HomeFooter } from "@/components/HomeFooter";
import { InstallBar, MyDuckBrewBar } from "@/components/InstallBar";
import { Navbar } from "@/components/Navbar";
import {
  BREW_COMMAND,
  CASE_STUDY_URL,
  GITHUB_URL,
  MAC_DMG_URL,
  MYDUCK_DESCRIPTION,
  MYDUCK_FAQS,
  MYDUCK_KEYWORDS,
  MYDUCK_RELEASES,
  MYDUCK_TITLE,
  MYDUCK_VERSION,
  OWNER_NAME,
  OWNER_URL,
  RELEASES_URL,
  SITE_URL,
  STUDIO_NAME,
  STUDIO_URL,
  formatReleaseDate,
  releaseUrl,
} from "@/lib/seo";

type Icon = ComponentType<SVGProps<SVGSVGElement>>;

const FEATURES: readonly { icon: Icon; title: string; body: string }[] = [
  {
    icon: Feather,
    title: "3 selectable duck styles",
    body: "Switch anytime between Shuba Duck (primary animated GIF), Yellow Duckling (procedural CoreGraphics), and real-time 3D White Duck.",
  },
  {
    icon: Wind,
    title: "Click & throw physics",
    body: "Grab your duck and flick it across the display—it tumbles mid-air, bounces off screen edges, skids to a stop, and gets dizzy.",
  },
  {
    icon: Smile,
    title: "5 distinct personalities",
    body: "Choose Default, Lazy (loves naps), Curious (follows activity), Energetic (jumps & dances), or Shy (runs from your cursor).",
  },
  {
    icon: Maximize2,
    title: "5 size presets (36pt–72pt)",
    body: "Keep a tiny 36pt buddy perched quietly near your menu bar or bring out the full 72pt Default duck on large displays.",
  },
  {
    icon: Laptop,
    title: "Roam or Top/Bottom strip",
    body: "Let it wander freely across your desktop, pace left and right along the top or bottom edge, or toggle Stay in Place.",
  },
  {
    icon: Cookie,
    title: "Funny timepass antics",
    body: "Poke repeatedly for a dramatic flip-fling, double-click for a spin dance, right-click to Drop a Snack, and toggle synthesized quacks.",
  },
  {
    icon: Moon,
    title: "Polite macOS citizen",
    body: "Lives quietly in your menu bar, auto-hides during full-screen apps and presentations, pauses on sleep/lock, and supports multi-display.",
  },
  {
    icon: Code2,
    title: "Open source Swift 6",
    body: "Built cleanly with DuckKit (pure CoreGraphics, behavior engine & physics) + SceneKit, verified by 32 Swift Testing specs.",
  },
];

const DUCK_STYLES = [
  {
    badge: "Primary",
    title: "Shuba Duck",
    body: "The iconic white dancing duck—walks happily across your screen, busts out a dance, or flops down for a nap.",
  },
  {
    badge: "Secondary",
    title: "Yellow Duckling",
    body: "Procedural CoreGraphics vector duckling with smooth skeletal stride animation, expressive eyes, and mood reactions.",
  },
  {
    badge: "Ternary",
    title: "3D White Duck",
    body: "Real-time SceneKit 3D duck model with lighting, soft ground shadows, depth scaling, and full 3D tumble physics.",
  },
] as const;

function SectionTitle({
  id,
  eyebrow,
  title,
  children,
}: {
  id: string;
  eyebrow: string;
  title: ReactNode;
  children?: ReactNode;
}) {
  return (
    <div className="w-full text-center">
      <p className="text-xs font-bold uppercase tracking-widest text-[#d97706]">{eyebrow}</p>
      <h2
        id={id}
        className="mt-2 text-2xl font-extrabold tracking-tight text-slate-900 sm:text-4xl md:text-5xl"
      >
        {title}
      </h2>
      {children ? (
        <p className="mx-auto mt-3 max-w-3xl text-base leading-relaxed text-slate-600 sm:text-lg">
          {children}
        </p>
      ) : null}
    </div>
  );
}

function homeJsonLd() {
  const personId = `${OWNER_URL}#person`;
  const orgId = `${STUDIO_URL}#organization`;
  const softwareId = `${SITE_URL}/#software`;
  const websiteId = `${SITE_URL}/#website`;
  const webpageId = `${SITE_URL}/#webpage`;

  return {
    "@context": "https://schema.org",
    "@graph": [
      {
        "@type": "WebSite",
        "@id": websiteId,
        url: `${SITE_URL}/`,
        name: "MyDuck",
        description: MYDUCK_DESCRIPTION,
        inLanguage: "en",
        publisher: { "@id": orgId },
      },
      {
        "@type": "WebPage",
        "@id": webpageId,
        url: `${SITE_URL}/`,
        name: MYDUCK_TITLE,
        description: MYDUCK_DESCRIPTION,
        datePublished: "2026-11-27",
        dateModified: "2026-11-27",
        inLanguage: "en",
        isPartOf: { "@id": websiteId },
        mainEntity: { "@id": softwareId },
        primaryImageOfPage: {
          "@type": "ImageObject",
          url: `${SITE_URL}/opengraph-image.png`,
          width: 1200,
          height: 630,
        },
      },
      {
        "@type": "Organization",
        "@id": orgId,
        name: STUDIO_NAME,
        url: STUDIO_URL,
        logo: { "@type": "ImageObject", url: `${SITE_URL}/icon-512.png`, width: 512, height: 512 },
        founder: { "@id": personId },
      },
      { "@type": "Person", "@id": personId, name: OWNER_NAME, url: OWNER_URL },
      {
        "@type": "SoftwareApplication",
        "@id": softwareId,
        name: MYDUCK_TITLE,
        alternateName: ["MyDuck", "MyDuck macOS", "DuckBar"],
        description: MYDUCK_DESCRIPTION,
        keywords: MYDUCK_KEYWORDS.join(", "),
        url: `${SITE_URL}/`,
        mainEntityOfPage: { "@id": webpageId },
        image: `${SITE_URL}/opengraph-image.png`,
        applicationCategory: "EntertainmentApplication",
        operatingSystem: "macOS 14 Sonoma or later (Apple Silicon & Intel)",
        softwareVersion: MYDUCK_VERSION,
        datePublished: "2026-11-27",
        inLanguage: "en",
        downloadUrl: `${SITE_URL}/download`,
        installUrl: `${SITE_URL}/#install`,
        releaseNotes: `${RELEASES_URL}/latest`,
        sameAs: [GITHUB_URL, CASE_STUDY_URL, `${SITE_URL}/`],
        isAccessibleForFree: true,
        offers: { "@type": "Offer", name: "MyDuck", price: "0", priceCurrency: "USD" },
        author: { "@id": personId },
        publisher: { "@id": orgId },
      },
      {
        "@type": "FAQPage",
        mainEntity: MYDUCK_FAQS.map((item) => ({
          "@type": "Question",
          name: item.question,
          acceptedAnswer: { "@type": "Answer", text: item.answer },
        })),
      },
    ],
  };
}

export default function MyDuckLandingPage() {
  return (
    <div className="mx-auto flex min-h-screen w-full max-w-[1280px] flex-col overflow-x-clip bg-[#fbfbfd] text-slate-900">
      <script
        type="application/ld+json"
        dangerouslySetInnerHTML={{ __html: JSON.stringify(homeJsonLd()) }}
      />
      <Navbar />

      <main id="main" className="w-full flex-1 px-4 lg:px-8">
        {/* Hero */}
        <section
          id="get"
          aria-labelledby="hero-heading"
          className="w-full scroll-mt-24 pt-28 pb-8 text-center sm:pt-36 sm:pb-12"
        >
          <div className="flex w-full flex-col items-center">
            <h1
              id="hero-heading"
              className="mx-auto mb-3 w-full text-center tracking-tight leading-[1.08] sm:mb-4"
            >
              <span className="flex items-center justify-center gap-2.5 text-4xl font-extrabold text-slate-900 sm:gap-4 sm:text-6xl md:text-7xl lg:text-[5rem]">
                <Image
                  src="/logo.png"
                  width={96}
                  height={96}
                  alt="MyDuck logo"
                  priority
                  className="h-10 w-10 shrink-0 rounded-2xl object-contain sm:h-14 sm:w-14 md:h-16 md:w-16 lg:h-20 lg:w-20"
                />
                <span>MyDuck</span>
              </span>
              <span className="mt-2 block text-2xl font-extrabold text-[#d97706] sm:text-4xl md:text-5xl">
                A tiny duck buddy for your Mac.
              </span>
            </h1>

            <p className="mt-4 max-w-3xl text-base leading-relaxed text-slate-600 sm:text-xl sm:leading-8">
              Just a fun Swift 6 project—a cheerful little duck wandering your macOS screen that
              dances, naps, quacks, and bounces off your screen edges when you grab and throw it.
            </p>

            <div id="download" className="mt-8 w-full max-w-2xl">
              <InstallBar />
            </div>

            {/* Key Details Summary Card */}
            <div className="liquid-glass mx-auto mt-10 w-full max-w-3xl rounded-2xl border border-slate-200/80 p-5 text-left shadow-xs sm:p-7">
              <h2 className="mb-3 flex items-center gap-2 text-sm font-bold uppercase tracking-wider text-[#d97706]">
                <Sparkles className="h-4 w-4" aria-hidden="true" />
                Key Details: MyDuck for macOS
              </h2>
              <dl className="grid grid-cols-1 gap-3.5 text-xs sm:grid-cols-2 sm:text-sm">
                <div className="rounded-xl border border-slate-200/60 bg-white/75 p-3.5 shadow-2xs">
                  <dt className="mb-0.5 font-semibold text-slate-900">What it does</dt>
                  <dd className="leading-relaxed text-slate-600">
                    Puts an interactive duck buddy on your desktop with throw physics, snack drops,
                    5 personalities, and synthesized quacks.
                  </dd>
                </div>
                <div className="rounded-xl border border-slate-200/60 bg-white/75 p-3.5 shadow-2xs">
                  <dt className="mb-0.5 font-semibold text-slate-900">3 Duck Styles</dt>
                  <dd className="leading-relaxed text-slate-600">
                    Shuba Duck (Primary), procedural Yellow Duckling (Secondary), and real-time
                    SceneKit 3D White Duck (Ternary).
                  </dd>
                </div>
                <div className="rounded-xl border border-slate-200/60 bg-white/75 p-3.5 shadow-2xs">
                  <dt className="mb-0.5 font-semibold text-slate-900">How to install</dt>
                  <dd className="leading-relaxed text-slate-600">
                    Terminal:{" "}
                    <code className="rounded bg-slate-200/80 px-1 py-0.5 font-mono-code text-[11px] text-slate-800">
                      {BREW_COMMAND}
                    </code>{" "}
                    or direct universal DMG download.
                  </dd>
                </div>
                <div className="rounded-xl border border-slate-200/60 bg-white/75 p-3.5 shadow-2xs">
                  <dt className="mb-0.5 font-semibold text-slate-900">Free &amp; Open Source</dt>
                  <dd className="leading-relaxed text-slate-600">
                    Zero ads, zero tracking, auto-hides in full-screen apps. Built for macOS 14+
                    (Apple Silicon &amp; Intel).
                  </dd>
                </div>
              </dl>
            </div>
          </div>
        </section>

        {/* Interactive Duck Playground */}
        <section aria-label="Interactive MyDuck playground" className="mt-10 w-full sm:mt-14">
          <DuckInteractiveStage />
        </section>

        {/* Features */}
        <section
          id="features"
          aria-labelledby="features-heading"
          className="mt-16 w-full scroll-mt-24 border-t border-slate-200/80 pt-16 sm:mt-24 sm:pt-24"
        >
          <SectionTitle
            id="features-heading"
            eyebrow="Desktop Companion"
            title="Everything at a glance."
          >
            Not built to boost productivity or optimize your calendar—built purely so it&apos;s
            fun to have a tiny buddy on your screen while you work.
          </SectionTitle>

          <div className="mt-14 grid w-full gap-6 sm:grid-cols-2 lg:grid-cols-4">
            {FEATURES.map((feature, index) => {
              const isAmber = index % 2 === 0;
              return (
                <div
                  key={feature.title}
                  className="liquid-glass-card flex flex-col items-start rounded-2xl p-6 sm:p-7"
                >
                  <span
                    className={`inline-flex h-10 w-10 items-center justify-center rounded-xl border ${
                      isAmber
                        ? "border-amber-200/80 bg-amber-50 text-[#d97706]"
                        : "border-slate-200/80 bg-slate-100 text-slate-800"
                    }`}
                  >
                    <feature.icon className="h-5 w-5" aria-hidden="true" />
                  </span>
                  <h3 className="mt-4 text-base font-bold text-slate-900">{feature.title}</h3>
                  <p className="mt-2 text-sm leading-relaxed text-slate-600">{feature.body}</p>
                </div>
              );
            })}
          </div>
        </section>

        {/* Duck Styles & Artwork Showcase */}
        <section
          id="styles"
          aria-labelledby="styles-heading"
          className="mt-16 w-full scroll-mt-24 border-t border-slate-200/80 pt-16 sm:mt-24 sm:pt-24"
        >
          <SectionTitle
            id="styles-heading"
            eyebrow="Three Ducks in One App"
            title="Pick your favorite duck."
          >
            Switch ducks, personalities, sizes (36pt–72pt), and walking modes anytime from
            onboarding, the menu bar, or right-click menu.
          </SectionTitle>

          <div className="mt-14 grid w-full gap-8 lg:grid-cols-[minmax(0,1fr)_minmax(0,1.35fr)] lg:items-center">
            <div className="space-y-4">
              {DUCK_STYLES.map((item) => (
                <div
                  key={item.title}
                  className="liquid-glass-card flex items-start gap-3.5 rounded-2xl p-5"
                >
                  <span className="flex h-7 shrink-0 items-center justify-center rounded-full bg-amber-50 px-2.5 text-[11px] font-bold text-[#b45309]">
                    {item.badge}
                  </span>
                  <div>
                    <h3 className="text-base font-bold text-slate-900">{item.title}</h3>
                    <p className="mt-1 text-sm leading-relaxed text-slate-600">{item.body}</p>
                  </div>
                </div>
              ))}
            </div>

            <figure className="liquid-glass-card flex flex-col items-center justify-between rounded-2xl p-5 sm:p-7">
              <Image
                src="/myduck-og.png"
                alt="MyDuck showcase with Shuba Duck, Yellow Duckling, and 3D White Duck"
                width={1200}
                height={630}
                className="h-auto w-full rounded-xl drop-shadow-md"
              />
              <figcaption className="mt-4 text-center text-xs font-medium text-slate-500 sm:text-sm">
                MyDuck v{MYDUCK_VERSION} · Shuba Duck, Yellow Duckling, and SceneKit 3D White Duck
              </figcaption>
            </figure>
          </div>
        </section>

        {/* Why MyDuck */}
        <section
          id="why"
          aria-labelledby="why-heading"
          className="mt-16 w-full scroll-mt-24 border-t border-slate-200/80 pt-16 sm:mt-24 sm:pt-24"
        >
          <SectionTitle
            id="why-heading"
            eyebrow="The Native Mac Difference"
            title="Why Mac Users Love MyDuck"
          >
            Most desktop pets are heavy browser widgets or naggy subscriptions. MyDuck is a tiny
            native Swift 6 citizen that stays fast, offline, and joyful.
          </SectionTitle>

          <div className="mt-14 grid w-full gap-6 md:grid-cols-3">
            <div className="liquid-glass-card flex flex-col justify-between rounded-2xl p-6 sm:p-7">
              <div>
                <span className="inline-flex h-10 w-10 items-center justify-center rounded-xl border border-amber-200/80 bg-amber-50 text-[#d97706]">
                  <Wind className="h-5 w-5" aria-hidden="true" />
                </span>
                <h3 className="mt-4 text-lg font-bold text-slate-900">
                  Playful Physics &amp; Reactions
                </h3>
                <p className="mt-2 text-sm leading-relaxed text-slate-600">
                  Grab and toss the duck across your display, drop snacks for it to chase, poke it
                  for a flip-fling, or double-click for a spin dance.
                </p>
              </div>
            </div>

            <div className="liquid-glass-card flex flex-col justify-between rounded-2xl p-6 sm:p-7">
              <div>
                <span className="inline-flex h-10 w-10 items-center justify-center rounded-xl border border-slate-200/80 bg-slate-100 text-slate-800">
                  <Moon className="h-5 w-5" aria-hidden="true" />
                </span>
                <h3 className="mt-4 text-lg font-bold text-slate-900">
                  Never Interrupts Full-Screen
                </h3>
                <p className="mt-2 text-sm leading-relaxed text-slate-600">
                  Automatically hides when you open full-screen apps or movies, pauses when your
                  Mac sleeps or locks, and works across multi-monitor setups.
                </p>
              </div>
            </div>

            <div className="liquid-glass-card flex flex-col justify-between rounded-2xl p-6 sm:p-7">
              <div>
                <span className="inline-flex h-10 w-10 items-center justify-center rounded-xl border border-emerald-200/80 bg-emerald-50 text-emerald-600">
                  <Volume2 className="h-5 w-5" aria-hidden="true" />
                </span>
                <h3 className="mt-4 text-lg font-bold text-slate-900">
                  Clean Swift 6 Architecture
                </h3>
                <p className="mt-2 text-sm leading-relaxed text-slate-600">
                  Powered by DuckKit—a modular Swift Package separating physics, behavior weights,
                  and rendering—backed by 32 Swift Testing specs.
                </p>
              </div>
            </div>
          </div>

          <div className="liquid-glass mx-auto mt-8 flex w-full max-w-4xl flex-col items-center justify-between gap-6 rounded-2xl p-6 sm:flex-row sm:p-8">
            <div className="space-y-1 text-center sm:text-left">
              <p className="text-xs font-bold uppercase tracking-wider text-[#d97706]">
                Open Source &amp; Case Study
              </p>
              <h4 className="text-lg font-bold text-slate-900">
                Curious how DuckKit physics &amp; SceneKit rendering were built?
              </h4>
              <p className="text-sm text-slate-600">
                Read the project story or browse the complete Swift 6 source code on GitHub.
              </p>
            </div>
            <a
              href={CASE_STUDY_URL}
              target="_blank"
              rel="noopener noreferrer"
              className="home-button home-button-glass shrink-0 whitespace-nowrap text-sm"
            >
              Read Case Study →
            </a>
          </div>
        </section>

        {/* Compare */}
        <section
          id="compare"
          aria-labelledby="compare-heading"
          className="mt-16 w-full scroll-mt-24 border-t border-slate-200/80 pt-16 sm:mt-24 sm:pt-24"
        >
          <SectionTitle id="compare-heading" eyebrow="Comparison" title="How MyDuck compares.">
            All three duck styles, throw physics, and personalities—completely free, native, and
            open source.
          </SectionTitle>
          <ComparisonTable />
        </section>

        {/* Install */}
        <section
          id="install"
          aria-labelledby="install-heading"
          className="mt-16 w-full scroll-mt-24 border-t border-slate-200/80 pt-16 sm:mt-24 sm:pt-24"
        >
          <SectionTitle
            id="install-heading"
            eyebrow="Install"
            title="Install on macOS in a minute."
          />

          <div className="mt-12 grid w-full gap-6 md:grid-cols-3">
            <div className="liquid-glass-card rounded-2xl p-6 sm:p-8">
              <h3 className="text-xl font-bold text-slate-900">macOS · Homebrew</h3>
              <div className="mt-4">
                <MyDuckBrewBar />
              </div>
              <p className="mt-4 text-sm leading-relaxed text-slate-600">
                Upgrade anytime with{" "}
                <code className="rounded bg-slate-200/70 px-1.5 py-0.5 font-mono-code text-xs text-slate-800">
                  brew upgrade --cask myduck
                </code>
                .
              </p>
            </div>

            <div className="liquid-glass-card rounded-2xl p-6 sm:p-8">
              <h3 className="text-xl font-bold text-slate-900">macOS · Direct DMG</h3>
              <p className="mt-4 text-sm leading-relaxed text-slate-600">
                Open the DMG and drag MyDuck into Applications. Universal Apple Silicon and Intel
                (macOS 14 Sonoma or later).
              </p>
              <a href={MAC_DMG_URL} className="home-button home-button-primary mt-5">
                <Download className="h-4 w-4" aria-hidden="true" />
                Download .dmg
              </a>
            </div>

            <div className="liquid-glass-card rounded-2xl p-6 sm:p-8">
              <h3 className="text-xl font-bold text-slate-900">Open Source · GitHub</h3>
              <p className="mt-4 text-sm leading-relaxed text-slate-600">
                Build directly from source with Swift 6 (`swift build`), run tests, or inspect
                DuckKit animations.
              </p>
              <a
                href={GITHUB_URL}
                target="_blank"
                rel="noopener noreferrer"
                className="home-button home-button-secondary mt-5"
              >
                <Code2 className="h-4 w-4" aria-hidden="true" />
                Browse Source
              </a>
            </div>
          </div>

          <div className="liquid-glass-card mt-6 w-full rounded-2xl border-l-4 border-l-amber-500 p-6 text-sm text-slate-600">
            <p className="font-semibold text-slate-900">First launch</p>
            <p className="mt-1 leading-relaxed">
              MyDuck is ad-hoc signed without an Apple Developer ID certificate yet. If macOS blocks
              the first launch, open{" "}
              <strong className="font-semibold text-slate-900">
                System Settings → Privacy &amp; Security → Open Anyway
              </strong>
              .
            </p>
          </div>
        </section>

        {/* Versions */}
        <section
          id="versions"
          aria-labelledby="versions-heading"
          className="mt-16 w-full scroll-mt-24 border-t border-slate-200/80 pt-16 sm:mt-24 sm:pt-24"
        >
          <SectionTitle id="versions-heading" eyebrow="Versions" title="What's new.">
            Recent MyDuck releases. Homebrew users get the latest with{" "}
            <code className="rounded bg-slate-200/70 px-1.5 py-0.5 font-mono-code text-sm text-slate-800">
              brew upgrade --cask myduck
            </code>
            .
          </SectionTitle>

          <ol className="mx-auto mt-14 w-full max-w-4xl space-y-5">
            {MYDUCK_RELEASES.map((release, index) => {
              const latest = index === 0;
              return (
                <li
                  key={release.version}
                  className={`liquid-glass-card relative rounded-2xl p-6 sm:p-7 ${
                    latest ? "ring-2 ring-[#d97706]/70" : ""
                  }`}
                >
                  <div className="flex flex-wrap items-center gap-x-3 gap-y-2">
                    <h3 className="text-lg font-extrabold tracking-tight text-slate-900 sm:text-xl">
                      <span className="sr-only">Version </span>
                      {release.version}
                    </h3>
                    {latest ? (
                      <span className="rounded-full bg-[#d97706] px-2.5 py-0.5 text-xs font-bold text-white">
                        Latest
                      </span>
                    ) : null}
                    <span className="text-sm font-semibold text-slate-700">{release.title}</span>
                    <time
                      dateTime={release.date}
                      className="ml-auto text-xs font-medium text-slate-500 sm:text-sm"
                    >
                      {formatReleaseDate(release.date)}
                    </time>
                  </div>

                  <ul className="mt-4 space-y-2">
                    {release.highlights.map((highlight) => (
                      <li
                        key={highlight}
                        className="flex gap-2.5 text-sm leading-relaxed text-slate-600"
                      >
                        <Check className="mt-0.5 h-4 w-4 shrink-0 text-emerald-600" aria-hidden="true" />
                        <span>{highlight}</span>
                      </li>
                    ))}
                  </ul>

                  <div className="mt-4 flex flex-wrap items-center gap-3">
                    {latest ? (
                      <a
                        href={MAC_DMG_URL}
                        className="home-button home-button-primary min-h-0 px-4 py-2 text-sm"
                      >
                        <Download className="h-4 w-4" aria-hidden="true" />
                        Download {release.version}
                      </a>
                    ) : null}
                    <a
                      href={releaseUrl(release.version)}
                      target="_blank"
                      rel="noopener noreferrer"
                      className="text-sm font-semibold text-[#d97706] hover:underline"
                    >
                      Release notes
                      <span className="sr-only"> for version {release.version}</span> →
                    </a>
                  </div>
                </li>
              );
            })}
          </ol>
        </section>

        {/* FAQ */}
        <section
          id="faq"
          aria-labelledby="faq-heading"
          className="mt-16 w-full scroll-mt-24 border-t border-slate-200/80 pt-16 sm:mt-24 sm:pt-24"
        >
          <SectionTitle id="faq-heading" eyebrow="FAQ" title="MyDuck: Frequently Asked Questions">
            Everything you need to know about duck styles, personalities, physics, and macOS
            compatibility.
          </SectionTitle>
          <FaqAccordion items={MYDUCK_FAQS} />
        </section>

        {/* Sarthak Labs Dark CTA Banner */}
        <section
          aria-labelledby="labs-heading"
          className="mt-16 w-full border-t border-slate-200/80 pt-16 pb-20 sm:mt-24 sm:pt-20 sm:pb-24"
        >
          <div className="liquid-glass-dark flex w-full flex-col gap-8 rounded-3xl p-8 sm:p-12 md:flex-row md:items-center md:justify-between">
            <div className="max-w-xl">
              <p className="text-xs font-bold uppercase tracking-wider text-amber-300">
                Built by {STUDIO_NAME}
              </p>
              <h2
                id="labs-heading"
                className="mt-2 text-2xl font-bold tracking-tight text-white sm:text-3xl"
              >
                Explore the full {STUDIO_NAME} suite.
              </h2>
              <p className="mt-3 text-base leading-relaxed text-slate-300">
                MyDuck is the playful companion alongside {OWNER_NAME}&apos;s native productivity
                tools—including Patrobar, SyncKey, ClipBar, PassBar, and FileBuddy.
              </p>
            </div>
            <div className="flex min-w-0 flex-col gap-3.5 md:items-end">
              <div className="max-w-full overflow-x-auto rounded-xl border border-slate-700/80 bg-slate-950/80 px-4 py-2.5 font-mono-code text-xs sm:text-sm whitespace-nowrap text-slate-100">
                {BREW_COMMAND}
              </div>
              <div className="flex flex-wrap gap-2.5">
                <a
                  href={STUDIO_URL}
                  target="_blank"
                  rel="noopener noreferrer"
                  className="home-button home-button-primary"
                >
                  All {STUDIO_NAME} Apps
                  <ArrowRight className="h-4 w-4" aria-hidden="true" />
                </a>
                <a
                  href={GITHUB_URL}
                  target="_blank"
                  rel="noopener noreferrer"
                  className="home-button border border-slate-700 bg-slate-800/80 text-slate-200 hover:bg-slate-700"
                >
                  GitHub Repo
                </a>
              </div>
            </div>
          </div>
        </section>
      </main>

      <HomeFooter />
    </div>
  );
}
