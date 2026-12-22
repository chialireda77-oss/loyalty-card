"use client";

import { useState } from "react";
import { NETWORK_ERROR } from "@/lib/errors";
import { createClient } from "@/lib/supabase/client";

export function GoogleSignInButton({ next }: { next: string }) {
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);

  async function signIn() {
    setBusy(true);
    setError(null);
    try {
      const supabase = createClient();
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
