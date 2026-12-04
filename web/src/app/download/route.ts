import { NextResponse } from "next/server";
import { MAC_DMG_URL } from "@/lib/seo";

export function GET() {
  return NextResponse.redirect(MAC_DMG_URL, {
    status: 302,
    headers: { "Cache-Control": "public, max-age=300" },
  });
}
