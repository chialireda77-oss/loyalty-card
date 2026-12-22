"use client";

import { useState } from "react";
import { SignOutButton } from "@/components/sign-out-button";
import type { TransactionRow } from "@/lib/transactions";
import { Pos } from "./pos";
import { RewardsPanel } from "./rewards-panel";
import { ShopPanel } from "./shop-panel";
import { StaffPanel } from "./staff-panel";
import type {
  Reward,
  Shop,
  StaffMember,
  StaffRole,
  Subscription,
} from "./types";

type Tab = "pos" | "rewards" | "staff" | "shop";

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
          { id: "staff", label: "Équipe" },
          { id: "shop", label: "Boutique" },
        ]
      : [{ id: "pos", label: "Caisse" }];

  return (
    <div className="mx-auto w-full max-w-md px-4 pb-12 pt-5">
      <header className="mb-4 flex items-start justify-between gap-3">
        <div className="min-w-0">
          <p className="text-xs font-semibold uppercase tracking-wider text-slate-500">
            Espace {role === "owner" ? "propriétaire" : "caissier"}
          </p>
          <h1 className="mt-0.5 truncate text-2xl font-bold">{shop.name}</h1>
          <p className="truncate text-xs text-slate-500">{email}</p>
        </div>
        <SignOutButton className="shrink-0 rounded-full px-3 py-1.5 text-sm font-semibold text-slate-600 underline-offset-2 hover:underline disabled:opacity-60">
          Se déconnecter
        </SignOutButton>
      </header>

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

      <nav className="mb-5 flex gap-1.5 overflow-x-auto pb-1">
        {tabs.map((item) => (
          <button
            key={item.id}
            type="button"
            onClick={() => setTab(item.id)}
            className={`shrink-0 rounded-full px-4 py-2 text-sm font-semibold transition ${
              tab === item.id
                ? "bg-slate-900 text-white"
                : "bg-white text-slate-600 shadow-sm"
            }`}
          >
            {item.label}
          </button>
        ))}
      </nav>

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
      {tab === "staff" && role === "owner" && (
        <StaffPanel slug={slug} initialStaff={initialStaff} />
      )}
      {tab === "shop" && role === "owner" && (
        <ShopPanel shop={shop} onSaved={setShop} />
      )}
    </div>
  );
}
