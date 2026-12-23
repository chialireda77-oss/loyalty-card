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
    <main className="relative min-h-dvh overflow-hidden bg-[#f4f8f6] text-slate-900">
      <div className="relative mx-auto flex min-h-dvh w-full max-w-md flex-col justify-center px-5 py-10 sm:px-7">
        <div className="mb-2 flex items-center justify-between gap-3">
          <p className="text-xs font-semibold uppercase tracking-wider text-slate-500">
            Carte de fidélité
          </p>
          <ThemeToggle />
        </div>
        <h1 className="mt-8 text-[2.45rem] font-black leading-[1.08] tracking-tight">
          Votre carte de fidélité, toujours dans votre téléphone.
        </h1>
        <p className="mt-5 text-base leading-7 text-slate-600">
          Cumulez des points à chaque achat chez votre commerçant et échangez-les
          contre des récompenses.
        </p>
        <ul className="mt-8 space-y-3 text-sm leading-6 text-slate-700">
          <li className="rounded-2xl border border-white bg-white/90 p-4 shadow-[0_8px_30px_-18px_rgba(15,23,42,.25)]">
            <strong>Pour les clients :</strong> ouvrez le lien fourni par votre
            commerçant, connectez-vous avec Google et présentez votre carte QR au
            comptoir.
          </li>
          <li className="rounded-2xl bg-white p-4 shadow-sm">
            <strong>Pour les commerces :</strong> utilisez l’espace commerçant
            pour ajouter des points, échanger des récompenses et gérer votre
            équipe.
          </li>
        </ul>
        <Suspense fallback={<HomeActionsFallback />}>
          <HomeActions />
        </Suspense>
        <p className="mt-6 text-center text-xs leading-5 text-slate-500">
          Un lien de boutique vous a été partagé ? Ouvrez-le directement pour
          accéder à votre carte.
        </p>
      </div>
    </main>
  );
}
