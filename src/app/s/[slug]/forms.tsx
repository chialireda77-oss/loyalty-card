"use client";

import { useRouter } from "next/navigation";
import { useState, useTransition, type FormEvent } from "react";
import { createClient } from "@/lib/supabase/client";
import { NETWORK_ERROR, frenchError } from "./errors";

export function GoogleSignInButton({ slug }: { slug: string }) {
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);

  async function signIn() {
    setBusy(true);
    setError(null);
    try {
      const supabase = createClient();
      const next = `/s/${slug}`;
      const { error } = await supabase.auth.signInWithOAuth({
        provider: "google",
        options: {
          redirectTo: `${window.location.origin}/auth/callback?next=${encodeURIComponent(next)}`,
        },
      });
      if (error) {
        setBusy(false);
        setError("La connexion avec Google a échoué. Réessayez.");
      }
    } catch {
      setBusy(false);
      setError(NETWORK_ERROR);
    }
  }

  return (
    <div>
      <button
        type="button"
        onClick={signIn}
        disabled={busy}
        className="w-full rounded-2xl border border-slate-300 bg-white px-5 py-4 text-base font-semibold text-slate-900 shadow-sm transition active:scale-[0.99] disabled:opacity-60"
      >
        {busy ? "Redirection vers Google…" : "Se connecter avec Google"}
      </button>
      {error && (
        <p role="alert" className="mt-3 text-sm text-red-600">
          {error}
        </p>
      )}
    </div>
  );
}

export function NameForm({
  slug,
  shopName,
}: {
  slug: string;
  shopName: string;
}) {
  const router = useRouter();
  const [name, setName] = useState("");
  const [saving, setSaving] = useState(false);
  const [pending, startTransition] = useTransition();
  const [error, setError] = useState<string | null>(null);

  async function submit(event: FormEvent) {
    event.preventDefault();
    const trimmed = name.trim();
    if (trimmed.length < 1 || trimmed.length > 60) {
      setError("Votre nom doit contenir entre 1 et 60 caractères.");
      return;
    }
    setSaving(true);
    setError(null);
    try {
      const { error } = await createClient().rpc("register_card", {
        p_shop_slug: slug,
        p_name: trimmed,
      });
      if (error) {
        setError(frenchError(error.message));
        setSaving(false);
        return;
      }
      setSaving(false);
      startTransition(() => router.refresh());
    } catch {
      setError(NETWORK_ERROR);
      setSaving(false);
    }
  }

  const busy = saving || pending;

  return (
    <div className="mx-auto flex min-h-dvh w-full max-w-md flex-col justify-center px-5 py-10">
      <p className="text-xs font-semibold uppercase tracking-wider text-slate-500">
        {shopName}
      </p>
      <h1 className="mt-1 text-2xl font-bold">Bienvenue</h1>
      <p className="mt-2 text-slate-600">
        Entrez votre nom pour créer votre carte de fidélité.
      </p>
      <form onSubmit={submit} className="mt-6 space-y-4">
        <div>
          <label htmlFor="name" className="block text-sm font-medium text-slate-700">
            Votre nom
          </label>
          <input
            id="name"
            name="name"
            value={name}
            onChange={(event) => setName(event.target.value)}
            autoComplete="given-name"
            autoFocus
            maxLength={60}
            required
            disabled={busy}
            placeholder="Ex. Amina"
            className="mt-1 w-full rounded-xl border border-slate-300 bg-white px-4 py-3 text-base outline-none focus:border-emerald-600 focus:ring-2 focus:ring-emerald-100"
          />
          <p className="mt-1 text-xs text-slate-500">Entre 1 et 60 caractères.</p>
        </div>
        {error && (
          <p role="alert" className="rounded-xl bg-red-50 px-3 py-2 text-sm text-red-700">
            {error}
          </p>
        )}
        <button
          type="submit"
          disabled={busy}
          className="w-full rounded-2xl bg-emerald-600 px-5 py-4 text-base font-bold text-white transition active:scale-[0.99] disabled:opacity-60"
        >
          {busy ? "Création…" : "Créer ma carte"}
        </button>
      </form>
    </div>
  );
}
