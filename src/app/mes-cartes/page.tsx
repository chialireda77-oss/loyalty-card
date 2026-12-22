import Link from "next/link";
import { connection } from "next/server";
import { Suspense } from "react";
import { GoogleSignInButton } from "@/components/google-sign-in";
import { SignOutButton } from "@/components/sign-out-button";
import { frenchError } from "@/lib/errors";
import { createClient } from "@/lib/supabase/server";

type Reward = { id: string; name: string; cost: number };

type MyCard = {
  shop_name: string;
  shop_slug: string;
  balance: number;
  rewards: Reward[];
};

type Props = {
  searchParams: Promise<{ [key: string]: string | string[] | undefined }>;
};

export default function Page({ searchParams }: Props) {
  return (
    <main className="min-h-dvh bg-slate-50 text-slate-900">
      <Suspense
        fallback={
          <div className="flex min-h-dvh items-center justify-center px-5 text-sm text-slate-500">
            Chargement…
          </div>
        }
      >
        <MyCardsScreen searchParams={searchParams} />
      </Suspense>
    </main>
  );
}

async function MyCardsScreen({ searchParams }: Props) {
  await connection();
  const query = await searchParams;

  const supabase = await createClient();
  const { data: userData } = await supabase.auth.getUser();
  if (!userData.user) {
    return <SignedOut authError={Boolean(query.auth_error)} />;
  }

  const { data, error } = await supabase.rpc("get_my_cards");
  if (error) {
    return <ErrorScreen message={frenchError(error.message)} />;
  }

  const cards = (Array.isArray(data) ? data : []) as MyCard[];

  return (
    <div className="mx-auto w-full max-w-md px-4 pb-10 pt-5">
      <header className="mb-5 flex items-start justify-between gap-3">
        <div>
          <p className="text-xs font-semibold uppercase tracking-wider text-slate-500">
            Carte de fidélité
          </p>
          <h1 className="mt-0.5 text-2xl font-bold">Mes cartes</h1>
        </div>
        <SignOutButton className="shrink-0 rounded-full px-3 py-1.5 text-sm font-semibold text-slate-600 underline-offset-2 hover:underline disabled:opacity-60" />
      </header>

      {cards.length === 0 ? (
        <EmptyState />
      ) : (
        <ul className="space-y-3">
          {cards.map((card) => {
            const nextReward = [...card.rewards]
              .sort((a, b) => a.cost - b.cost || a.name.localeCompare(b.name))
              .find((reward) => reward.cost > card.balance);

            return (
              <li key={card.shop_slug}>
                <Link
                  href={`/s/${encodeURIComponent(card.shop_slug)}`}
                  className="block rounded-3xl bg-white p-5 shadow-sm transition active:scale-[0.99]"
                >
                  <div className="flex items-start justify-between gap-3">
                    <div className="min-w-0">
                      <p className="truncate text-base font-semibold">
                        {card.shop_name}
                      </p>
                      <p className="mt-1 text-sm text-slate-500">
                        {nextReward
                          ? `Encore ${nextReward.cost - card.balance} pts pour ${nextReward.name}`
                          : card.rewards.length > 0
                            ? "Toutes les récompenses sont disponibles"
                            : "Aucune récompense disponible"}
                      </p>
                    </div>
                    <div className="shrink-0 text-right">
                      <p className="text-2xl font-bold tabular-nums">
                        {card.balance}
                      </p>
                      <p className="text-xs font-semibold uppercase tracking-wider text-slate-400">
                        pts
                      </p>
                    </div>
                  </div>
                </Link>
              </li>
            );
          })}
        </ul>
      )}
    </div>
  );
}

function SignedOut({ authError }: { authError: boolean }) {
  return (
    <div className="mx-auto flex min-h-dvh w-full max-w-md flex-col justify-center px-5 py-10">
      <p className="text-xs font-semibold uppercase tracking-wider text-slate-500">
        Carte de fidélité
      </p>
      <h1 className="mt-1 text-3xl font-bold">Mes cartes</h1>
      <p className="mt-3 text-slate-600">
        Connectez-vous pour retrouver toutes vos cartes de fidélité.
      </p>
      {authError && (
        <p
          role="alert"
          className="mt-4 rounded-xl bg-red-50 px-3 py-2 text-sm text-red-700"
        >
          La connexion a échoué. Réessayez.
        </p>
      )}
      <div className="mt-6">
        <GoogleSignInButton next="/mes-cartes" />
      </div>
      <Link
        href="/"
        className="mt-4 text-center text-sm font-semibold text-slate-600 underline-offset-2 hover:underline"
      >
        Retour à l’accueil
      </Link>
    </div>
  );
}

function EmptyState() {
  return (
    <div className="rounded-3xl bg-white p-6 text-center shadow-sm">
      <p className="text-base font-semibold">Aucune carte pour le moment</p>
      <p className="mt-2 text-sm text-slate-600">
        Ouvrez le lien d’une boutique pour créer votre carte de fidélité.
      </p>
      <Link
        href="/"
        className="mt-5 inline-block rounded-2xl bg-slate-900 px-5 py-3 text-sm font-semibold text-white"
      >
        Retour à l’accueil
      </Link>
    </div>
  );
}

function ErrorScreen({ message }: { message: string }) {
  return (
    <div className="mx-auto flex min-h-dvh w-full max-w-md flex-col justify-center px-5 py-10 text-center">
      <h1 className="text-2xl font-bold">Une erreur est survenue</h1>
      <p className="mt-3 text-slate-600">{message}</p>
      <Link
        href="/mes-cartes"
        className="mx-auto mt-6 rounded-2xl bg-slate-900 px-5 py-3 text-sm font-semibold text-white"
      >
        Réessayer
      </Link>
    </div>
  );
}
