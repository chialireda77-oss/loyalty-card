import { NextResponse } from "next/server";
import { createClient } from "@/lib/supabase/server";

function safeNext(value: string | null) {
  if (!value) return null;
  if (value === "/mes-cartes" || value === "/admin") return value;
  if (/^\/claim\/[^/?#\\\s]+$/.test(value)) return value;
  return /^\/(?:s|staff)\/[^/?#\\\s]+$/.test(value) ? value : null;
}

export async function GET(request: Request) {
  const url = new URL(request.url);
  const code = url.searchParams.get("code");
  const next = safeNext(url.searchParams.get("next"));

  if (code) {
    const supabase = await createClient();
    const { error } = await supabase.auth.exchangeCodeForSession(code);
    if (!error) {
      return NextResponse.redirect(new URL(next ?? "/", url.origin));
    }
  }

  if (next) {
    return NextResponse.redirect(new URL(`${next}?auth_error=1`, url.origin));
  }

  return NextResponse.redirect(new URL("/", url.origin));
}
