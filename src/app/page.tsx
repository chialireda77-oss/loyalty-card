import Link from "next/link";
import { connection } from "next/server";
import { Suspense } from "react";
import { ThemeToggle } from "@/components/theme-toggle";
import { createClient } from "@/lib/supabase/server";

const PRIMARY_BUTTON =
  "block rounded-2xl bg-slate-900 px-5 py-4 text-center text-base font-semibold text-white transition active:scale-[0.99]";

async function HomeActions() {
  await connection();
  const supabase = await createClient();
  const { data: userData } = await supabase.auth.getUser();

  let ownerSlug: string | null = null;
  if (userData.user) {
    const { data: staffRows } = await supabase
      .from("staff")
      .select("shop_id, created_at")
      .eq("user_id", userData.user.id)
      .eq("role", "owner")
      .eq("active", true)
      .order("created_at", { ascending: true })
      .limit(1);
    const shopId = staffRows?.[0]?.shop_id;
    if (shopId) {
      const { data: shopRows } = await supabase
        .from("shops")
        .select("slug")
        .eq("id", shopId)
        .limit(1);
      ownerSlug = shopRows?.[0]?.slug ?? null;
    }
  }

  return (
    <div className="mt-8 grid grid-cols-2 gap-3">
      <Link href="/mes-cartes" className={PRIMARY_BUTTON}>
        Mes cartes
      </Link>
      {ownerSlug ? (
        <Link
          href={`/staff/${encodeURIComponent(ownerSlug)}`}
          className="block rounded-2xl bg-emerald-600 px-5 py-4 text-center text-sm font-bold text-white shadow-lg shadow-emerald-700/20 transition hover:bg-emerald-700 active:scale-[0.98]"
        >
          Gérer ma boutique
        </Link>
      ) : (
        <a
          href="https://wa.me/213542660114"
          target="_blank"
          rel="noopener noreferrer"
          className="block rounded-2xl bg-emerald-600 px-5 py-4 text-center text-base font-semibold text-white transition active:scale-[0.99]"
        >
          WhatsApp : 0542660114
        </a>
      )}
    </div>
  );
}

function HomeActionsFallback() {
  return (
    <div className="mt-6 grid grid-cols-2 gap-3">
      <Link href="/mes-cartes" className={PRIMARY_BUTTON}>
        Mes cartes
      </Link>
      <a
        href="https://wa.me/213542660114"
        target="_blank"
        rel="noopener noreferrer"
        className="block rounded-2xl bg-emerald-600 px-5 py-4 text-center text-base font-semibold text-white transition active:scale-[0.99]"
      >
        WhatsApp : 0542660114
      </a>
    </div>
  );
}

export default function Home() {
  return (
    <main className="app-shell app-shell--home relative min-h-dvh overflow-hidden text-slate-900">
      <div className="home-orb home-orb--one" aria-hidden="true" />
      <div className="home-orb home-orb--two" aria-hidden="true" />
      <div className="relative mx-auto flex min-h-dvh w-full max-w-6xl flex-col justify-center px-5 py-10 sm:px-8 lg:px-12">
        <div className="flex items-center justify-between gap-4">
          <div className="flex items-center gap-3">
            <div className="brand-mark"><span>Y</span></div>
            <div>
              <p className="text-sm font-black tracking-tight">Yallah</p>
              <p className="text-[10px] font-bold uppercase tracking-[0.22em] text-emerald-700">Loyalty, simplified</p>
            </div>
          </div>
          <ThemeToggle />
        </div>
        <div className="home-layout mt-12 grid items-center gap-12 lg:mt-16 lg:grid-cols-[1.1fr_.9fr] lg:gap-20">
          <div className="max-w-2xl">
            <div className="eyebrow"><span className="eyebrow-dot" /> FIDÉLITÉ NOUVELLE GÉNÉRATION</div>
            <h1 className="mt-6 text-5xl font-black leading-[1.02] tracking-[-0.055em] sm:text-6xl lg:text-7xl">
              Chaque visite <span className="text-gradient">compte.</span>
            </h1>
            <p className="mt-6 max-w-xl text-lg leading-8 text-slate-600">
              La fidélité de vos clients, sans carte papier. Gagnez des points,
              débloquez des récompenses et retrouvez tout dans votre téléphone.
            </p>
            <div className="mt-8 flex flex-wrap gap-3 text-sm font-semibold text-slate-700">
              <span className="feature-chip">✦ Carte QR instantanée</span>
              <span className="feature-chip">✦ Récompenses simples</span>
              <span className="feature-chip">✦ Toujours avec vous</span>
            </div>
            <Suspense fallback={<HomeActionsFallback />}>
              <HomeActions />
            </Suspense>
            <p className="mt-5 text-xs leading-5 text-slate-500">
              Un lien de boutique vous a été partagé ? Ouvrez-le directement pour accéder à votre carte.
            </p>
          </div>
          <div className="home-preview" aria-label="Aperçu d'une carte de fidélité">
            <div className="preview-topline"><span>VOTRE PASS FIDÉLITÉ</span><span className="preview-live"><i /> ACTIF</span></div>
            <div className="preview-card">
              <div className="flex items-start justify-between">
                <div><p className="text-xs font-semibold text-white/60">MEMBRE PRIVILÉGIÉ</p><p className="mt-2 text-2xl font-black">Yallah Club</p></div>
                <div className="preview-symbol">✳</div>
              </div>
              <div className="mt-12"><p className="text-xs font-semibold uppercase tracking-[.18em] text-white/55">Votre solde</p><p className="mt-1 text-6xl font-black tracking-tight">240<span className="ml-2 text-lg font-bold text-emerald-200">pts</span></p></div>
              <div className="mt-8 flex items-center justify-between border-t border-white/15 pt-4 text-xs text-white/65"><span>SCAN. COLLECT. REPEAT.</span><span>•••• 2048</span></div>
            </div>
            <div className="preview-note"><span className="preview-note-icon">✓</span><div><p className="text-sm font-bold">Votre prochaine récompense</p><p className="mt-0.5 text-xs text-slate-500">Plus que 60 points pour en profiter.</p></div><span className="ml-auto text-sm font-black text-emerald-700">75%</span></div>
          </div>
        </div>
        <footer className="mt-16 flex flex-wrap items-center justify-between gap-3 border-t border-slate-200/70 pt-5 text-xs text-slate-500"><span>© Yallah · La fidélité, tout simplement.</span><span>Conçu pour les commerces et leurs clients.</span></footer>
      </div>
    </main>
  );
}
