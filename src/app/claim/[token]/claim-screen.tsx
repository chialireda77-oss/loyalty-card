"use client";

import { useRouter } from "next/navigation";
import { useState, type FormEvent } from "react";
import { SignOutButton } from "@/components/sign-out-button";
import { ThemeToggle } from "@/components/theme-toggle";
import { NETWORK_ERROR, frenchError } from "@/lib/errors";
import { createClient } from "@/lib/supabase/client";

type ClaimInvite = {
  shop_name: string;
  shop_slug: string;
  months: number;
  monthly_price_da: number;
};

export function ClaimScreen({
  token,
  invite,
  email,
}: {
  token: string;
  invite: ClaimInvite;
  email: string;
}) {
  const router = useRouter();
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);

  async function claim(event: FormEvent) {
    event.preventDefault();
    setBusy(true);
    setError(null);
    try {
      const { data, error: rpcError } = await createClient().rpc("claim_shop", {
        p_token: token,
      });
      if (rpcError) {
        setError(frenchError(rpcError.message));
        return;
      }
      const result = data as { shop_slug?: string };
      if (result.shop_slug) {
        router.push(`/staff/${encodeURIComponent(result.shop_slug)}`);
        return;
      }
      setError(frenchError());
    } catch {
      setError(NETWORK_ERROR);
    } finally {
      setBusy(false);
    }
  }

  return (
    <div className="mx-auto flex min-h-dvh w-full max-w-md flex-col justify-center px-5 py-10">
      <div className="mb-3 flex justify-end">
        <ThemeToggle />
      </div>
      <p className="text-xs font-semibold uppercase tracking-wider text-slate-500">
        Invitation propriétaire
      </p>
      <h1 className="mt-1 text-3xl font-bold">{invite.shop_name}</h1>

      <div className="mt-4 rounded-2xl bg-white p-4 shadow-sm">
        <p className="text-xs font-medium uppercase tracking-wider text-slate-500">
          Compte connecté
        </p>
        <div className="mt-1 flex items-center justify-between gap-2">
          <p className="min-w-0 truncate text-sm font-semibold">{email}</p>
          <SignOutButton className="shrink-0 rounded-full px-2.5 py-1 text-xs font-semibold text-slate-600 underline underline-offset-2 disabled:opacity-60">
            Changer de compte
          </SignOutButton>
        </div>
        <p className="mt-3 text-sm text-slate-600">
          {invite.months} mois
          {invite.monthly_price_da > 0
            ? ` · ${invite.monthly_price_da} DA/mois`
            : " · Gratuit"}
        </p>
      </div>

      <form onSubmit={claim} className="mt-6 space-y-3">
        {error && (
          <p
            role="alert"
            className="rounded-xl bg-red-50 px-3 py-2 text-sm text-red-700"
          >
            {error}
          </p>
        )}
        <button
          type="submit"
          disabled={busy}
          className="w-full rounded-2xl bg-emerald-600 px-5 py-4 text-base font-bold text-white transition active:scale-[0.99] disabled:opacity-60"
        >
          {busy ? "Activation…" : "Activer ma boutique"}
        </button>
      </form>
    </div>
  );
}
