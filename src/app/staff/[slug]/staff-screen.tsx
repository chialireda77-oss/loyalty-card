"use client";

import Link from "next/link";
import { useState } from "react";
import { PrintPosterButton } from "@/components/print-poster-button";
import { SignOutButton } from "@/components/sign-out-button";
import { ThemeToggle } from "@/components/theme-toggle";
import type { TransactionRow } from "@/lib/transactions";
import { Pos } from "./pos";
import { RewardsPanel } from "./rewards-panel";
import { ConversionPanel, ShopPanel } from "./shop-panel";
import { StaffPanel } from "./staff-panel";
import type {
  Reward,
  Shop,
  StaffMember,
  StaffRole,
  Subscription,
} from "./types";

type Tab = "pos" | "rewards" | "settings";

export function StaffScreen({
  slug,
  initialShop,
  role,
  staffId,
  email,
  initialTransactions,
  initialRewards,
  initialStaff,
  initialSubscription,
}: {
  slug: string;
  initialShop: Shop;
  role: StaffRole;
  staffId: string;
  email: string;
  initialTransactions: TransactionRow[];
  initialRewards: Reward[];
  initialStaff: StaffMember[];
  initialSubscription: Subscription | null;
}) {
  const [shop, setShop] = useState(initialShop);
  const [tab, setTab] = useState<Tab>("pos");
  const subscription = role === "owner" ? initialSubscription : null;
  const daysLeft = subscription ? Math.max(0, subscription.days_left) : 0;
  const subscriptionWarning =
    subscription !== null &&
    subscription.status !== "expired" &&
    subscription.status !== "grace" &&
    subscription.days_left <= 7;

  const tabs: { id: Tab; label: string }[] =
    role === "owner"
      ? [
          { id: "pos", label: "Caisse" },
          { id: "rewards", label: "Récompenses" },
          { id: "settings", label: "Réglages" },
        ]
      : [{ id: "pos", label: "Caisse" }];

  return (
    <div className="mx-auto min-h-dvh w-full max-w-6xl app-shell app-shell--staff bg-[#f5f8f6] px-4 pb-28 pt-5 text-slate-900 dark:bg-[#0b1720]">
      <header className="mb-5 flex items-start justify-between gap-3 rounded-3xl border border-white bg-white/90 p-4 shadow-sm dark:border-slate-700 dark:bg-slate-900/80">
        <div className="min-w-0">
          <p className="text-xs font-semibold uppercase tracking-wider text-slate-500">
            Espace {role === "owner" ? "propriétaire" : "caissier"}
          </p>
          <h1 className="mt-1 truncate text-2xl font-black tracking-tight">{shop.name}</h1>
          <p className="truncate text-xs text-slate-500">{email}</p>
        </div>
        <div className="flex shrink-0 items-center gap-2">
          <ThemeToggle />
          <SignOutButton className="rounded-full px-3 py-1.5 text-sm font-semibold text-slate-600 underline-offset-2 hover:underline disabled:opacity-60">
            Se déconnecter
          </SignOutButton>
        </div>
      </header>

      {role === "owner" && (
        <Link
          href={`/s/${encodeURIComponent(slug)}`}
          className="mb-5 flex items-center justify-center gap-2 rounded-2xl border border-emerald-100 bg-emerald-50 px-4 py-4 text-sm font-extrabold text-emerald-800 shadow-sm transition hover:bg-emerald-100 dark:border-emerald-900 dark:bg-emerald-950/40 dark:text-emerald-300"
        >
          Voir ma boutique
        </Link>
      )}

      {subscription && (
        <section
          className={`mb-4 rounded-2xl px-4 py-3 text-sm shadow-sm ${
            subscription.status === "expired"
              ? "bg-red-50 text-red-800"
              : subscription.status === "grace" || subscriptionWarning
                ? "bg-amber-50 text-amber-900"
                : "bg-white text-slate-700"
          }`}
        >
          {subscription.status === "expired" ? (
            <p className="font-semibold">
              L’abonnement de la boutique a expiré. L’ajout de points est
              bloqué. Contactez l’administrateur pour le renouveler.
            </p>
          ) : subscription.status === "grace" ? (
            <p className="font-semibold">
              L’abonnement est arrivé à échéance — période de grâce en cours.
              Renouvelez pour éviter le blocage.
            </p>
          ) : (
            <p className="font-semibold">
              {daysLeft > 0
                ? `Abonnement : ${daysLeft} jour${daysLeft > 1 ? "s" : ""} restant${daysLeft > 1 ? "s" : ""}.`
                : "Abonnement : dernier jour."}
            </p>
          )}
          {subscriptionWarning && (
            <p className="mt-1 text-xs">
              Renouvelez bientôt pour éviter le blocage de l’ajout de points.
            </p>
          )}
        </section>
      )}

      {tab === "pos" && (
        <Pos
          shop={shop}
          staffId={staffId}
          role={role}
          initialTransactions={initialTransactions}
        />
      )}
      {tab === "rewards" && role === "owner" && (
        <RewardsPanel shopId={shop.id} initialRewards={initialRewards} />
      )}
      {tab === "settings" && role === "owner" && (
        <div className="space-y-5">
          <ConversionPanel shop={shop} onSaved={setShop} />
          <StaffPanel slug={slug} initialStaff={initialStaff} />
          <section className="rounded-2xl bg-white p-4 shadow-sm">
            <h2 className="text-base font-bold">Affiche</h2>
            <p className="mt-1 text-sm text-slate-500">
              Affichez ce QR code pour que les clients rejoignent la boutique.
            </p>
            <PrintPosterButton
              slug={shop.slug}
              className="mt-3 w-full rounded-xl bg-slate-900 px-4 py-3.5 text-base font-bold text-white"
            />
          </section>
          <details className="rounded-2xl bg-white p-4 shadow-sm">
            <summary className="cursor-pointer text-base font-bold text-slate-700">
              Avancé
            </summary>
            <div className="mt-4">
              <ShopPanel shop={shop} onSaved={setShop} />
            </div>
          </details>
        </div>
      )}

      <nav className="fixed inset-x-0 bottom-0 z-30 border-t border-slate-200/80 bg-white/90 pb-[env(safe-area-inset-bottom)] shadow-[0_-12px_35px_-24px_rgba(15,23,42,.35)] backdrop-blur-xl dark:border-slate-700 dark:bg-slate-950/90">
        <div className="mx-auto flex w-full max-w-md gap-1 px-3 py-2">
          {tabs.map((item) => (
            <button
              key={item.id}
              type="button"
              onClick={() => setTab(item.id)}
              className={`flex-1 rounded-xl px-3 py-3.5 text-sm font-extrabold transition-all ${
                tab === item.id
                  ? "bg-slate-900 text-white"
                  : "text-slate-600"
              }`}
            >
              {item.label}
            </button>
          ))}
        </div>
      </nav>
    </div>
  );
}
