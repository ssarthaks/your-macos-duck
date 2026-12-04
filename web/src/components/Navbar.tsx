import Image from "next/image";

const SECTIONS = [
  { href: "#features", label: "Features" },
  { href: "#styles", label: "Ducks" },
  { href: "#why", label: "Why MyDuck" },
  { href: "#compare", label: "Compare" },
  { href: "#versions", label: "Versions" },
  { href: "#faq", label: "FAQ" },
] as const;

export function Navbar() {
  return (
    <header className="fixed inset-x-0 top-4 z-50">
      <div className="mx-auto w-full max-w-[1280px] px-3 sm:px-4 xl:px-0">
        <nav
          aria-label="Main"
          className="liquid-glass flex w-full items-center justify-between gap-3 rounded-full py-2.5 pr-2.5 pl-4 sm:py-3 sm:pr-3 sm:pl-6"
        >
          <a
            href="#get"
            className="flex items-center gap-2.5 rounded-full pr-2 text-slate-900"
            aria-label="MyDuck home"
          >
            <Image
              src="/logo.png"
              alt=""
              width={30}
              height={30}
              priority
              className="h-7.5 w-7.5 rounded-lg object-contain"
            />
            <span className="text-[1rem] font-bold tracking-tight text-slate-900">MyDuck</span>
          </a>

          <ul className="hidden items-center gap-1 text-sm md:flex">
            {SECTIONS.map((item) => (
              <li key={item.href}>
                <a
                  href={item.href}
                  className="rounded-full px-3 py-1.5 font-medium text-slate-600 transition-colors hover:bg-slate-900/5 hover:text-slate-900"
                >
                  {item.label}
                </a>
              </li>
            ))}
          </ul>

          <div className="flex items-center gap-2">
            <a
              href="#install"
              className="home-button home-button-primary min-h-0 px-4.5 py-2 text-sm font-semibold"
            >
              Get the app
            </a>
          </div>
        </nav>
      </div>
    </header>
  );
}
