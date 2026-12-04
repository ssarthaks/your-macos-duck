import type { Metadata, Viewport } from "next";
import {
  MYDUCK_DESCRIPTION,
  MYDUCK_KEYWORDS,
  MYDUCK_TITLE,
  OWNER_NAME,
  OWNER_URL,
  SITE_URL,
  STUDIO_NAME,
  STUDIO_URL,
} from "@/lib/seo";
import "./globals.css";

export const metadata: Metadata = {
  metadataBase: new URL(SITE_URL),
  title: {
    default: MYDUCK_TITLE,
    template: "%s · MyDuck",
  },
  description: MYDUCK_DESCRIPTION,
  applicationName: "MyDuck",
  keywords: MYDUCK_KEYWORDS,
  authors: [{ name: OWNER_NAME, url: OWNER_URL }],
  creator: OWNER_NAME,
  publisher: STUDIO_NAME,
  category: "entertainment",
  formatDetection: { telephone: false, email: false, address: false },
  alternates: {
    canonical: "/",
  },
  icons: {
    icon: [{ url: "/icon-512.png", type: "image/png", sizes: "512x512" }],
    apple: [{ url: "/icon-512.png", sizes: "180x180", type: "image/png" }],
  },
  robots: {
    index: true,
    follow: true,
    googleBot: {
      index: true,
      follow: true,
      "max-image-preview": "large",
      "max-snippet": -1,
      "max-video-preview": -1,
    },
  },
  openGraph: {
    type: "website",
    url: `${SITE_URL}/`,
    siteName: "MyDuck — Sarthak Labs",
    locale: "en_US",
    title: MYDUCK_TITLE,
    description: MYDUCK_DESCRIPTION,
    images: [
      {
        url: "/opengraph-image.png",
        width: 1200,
        height: 630,
        alt: "MyDuck — A Fun Desktop Duck Buddy for macOS",
      },
    ],
  },
  twitter: {
    card: "summary_large_image",
    title: MYDUCK_TITLE,
    description: MYDUCK_DESCRIPTION,
    images: ["/twitter-image.png"],
  },
  other: {
    "studio:url": STUDIO_URL,
  },
};

export const viewport: Viewport = {
  themeColor: "#fbfbfd",
  colorScheme: "light",
  width: "device-width",
  initialScale: 1,
};

export default function RootLayout({
  children,
}: Readonly<{
  children: React.ReactNode;
}>) {
  return (
    <html lang="en">
      <body className="min-h-screen bg-[#fbfbfd] text-slate-900 antialiased">
        <a
          href="#main"
          className="sr-only focus:not-sr-only focus:fixed focus:top-2 focus:left-2 focus:z-50 focus:rounded focus:bg-white focus:px-3 focus:py-2 focus:shadow"
        >
          Skip to content
        </a>
        {children}
      </body>
    </html>
  );
}
