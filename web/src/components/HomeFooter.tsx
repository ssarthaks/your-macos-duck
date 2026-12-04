import Image from "next/image";
import {
  CASE_STUDY_URL,
  CONTACT_URL,
  GITHUB_URL,
  LINKEDIN_URL,
  OWNER_NAME,
  OWNER_URL,
  RELEASES_URL,
  STUDIO_NAME,
  STUDIO_URL,
} from "@/lib/seo";

const FOOTER_LINKS = [
  { href: "#features", label: "Features", external: false },
  { href: "#styles", label: "Ducks", external: false },
  { href: "#compare", label: "Compare", external: false },
  { href: "#install", label: "Install", external: false },
  { href: "#versions", label: "Versions", external: false },
  { href: "#faq", label: "FAQ", external: false },
  { href: STUDIO_URL, label: "Sarthak Labs Apps", external: true },
  { href: CASE_STUDY_URL, label: "Case Study", external: true },
  { href: GITHUB_URL, label: "GitHub", external: true },
  { href: RELEASES_URL, label: "Releases", external: true },
  { href: CONTACT_URL, label: "Contact", external: true },
  { href: LINKEDIN_URL, label: "LinkedIn", external: true },
] as const;

export function HomeFooter() {
  return (
    <footer className="border-t border-slate-200 bg-slate-50 text-slate-600">
      <div className="mx-auto flex w-full max-w-[1280px] flex-col gap-8 px-4 py-12 xl:px-0 md:flex-row md:items-start md:justify-between">
        <div className="max-w-sm space-y-3">
          <div className="flex items-center gap-2.5">
            <Image
              src="/logo.png"
              alt=""
              width={32}
              height={32}
              className="h-8 w-8 rounded-lg object-contain"
            />
            <span className="text-lg font-bold tracking-tight text-slate-900">MyDuck</span>
          </div>
          <p className="text-sm leading-6 text-slate-500">
            Part of{" "}
            <a
              href={STUDIO_URL}
              target="_blank"
              rel="noopener noreferrer"
              className="font-medium text-slate-700 underline decoration-slate-300 underline-offset-2 hover:text-[#d97706]"
            >
              {STUDIO_NAME}
            </a>{" "}
            by {OWNER_NAME}. A tiny, chaotic desktop duck buddy for macOS—built purely for fun.
          </p>
        </div>

        <nav aria-label="Footer">
          <ul className="grid grid-cols-2 gap-x-10 gap-y-2 text-sm sm:grid-cols-3">
            {FOOTER_LINKS.map((link) => (
              <li key={link.label}>
                {link.external ? (
                  <a
                    href={link.href}
                    target="_blank"
                    rel="noopener noreferrer"
                    className="font-medium text-slate-600 transition-colors hover:text-[#d97706]"
                  >
                    {link.label}
                  </a>
                ) : (
                  <a
                    href={link.href}
                    className="font-medium text-slate-600 transition-colors hover:text-[#d97706]"
                  >
                    {link.label}
                  </a>
                )}
              </li>
            ))}
          </ul>
        </nav>
      </div>

      <div className="border-t border-slate-200/80">
        <p className="mx-auto w-full max-w-[1280px] px-4 py-5 text-xs text-slate-500 xl:px-0">
          © 2026{" "}
          <a
            href={OWNER_URL}
            rel="author noopener noreferrer"
            target="_blank"
            className="text-slate-700 hover:text-[#d97706]"
          >
            {OWNER_NAME}
          </a>
          . Open source on GitHub.
        </p>
      </div>
    </footer>
  );
}
