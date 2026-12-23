"use client";

import Link from "next/link";
import { useRouter } from "next/navigation";
import { useCallback, useEffect, useRef, useState } from "react";
import { ThemeToggle } from "@/components/theme-toggle";
import { NETWORK_ERROR, frenchError } from "@/lib/errors";
import { createClient } from "@/lib/supabase/client";
import { QrCode } from "./qr-code";
import type { CardData } from "./types";

type RedeemToken = { token: string; deadline: number };

const REDEEM_TTL_MS = 5 * 60 * 1000;
const REFRESH_MS = 60 * 1000;
const WAKE_REFRESH_COOLDOWN_MS = 15 * 1000;

function formatTime(totalSeconds: number) {
  const minutes = Math.floor(totalSeconds / 60);
  const seconds = totalSeconds % 60;
  return `${minutes}:${String(seconds).padStart(2, "0")}`;
}

export function CardScreen({
  slug,
  initialCard,
}: {
  slug: string;
  initialCard: CardData;
}) {
  const router = useRouter();
  const [card, setCard] = useState(initialCard);
  const [signingOut, setSigningOut] = useState(false);
  const [error, setError] = useState<string | null>(null);

  const [view, setView] = useState<"card" | "redeem">("card");
  const [redeem, setRedeem] = useState<RedeemToken | null>(null);
  const [tokenBusy, setTokenBusy] = useState(false);
  const [now, setNow] = useState(0);

  const refreshingRef = useRef(false);
  const lastSuccessfulRefreshRef = useRef(Date.now());
  const lastRefreshAttemptRef = useRef(0);

  const refresh = useCallback(async (onWake = false) => {
    const now = Date.now();
    if (refreshingRef.current) return;
    if (
      onWake &&
      now - lastRefreshAttemptRef.current < WAKE_REFRESH_COOLDOWN_MS
    ) {
      return;
    }
    if (!onWake && now - lastSuccessfulRefreshRef.current < REFRESH_MS) {
      return;
    }
    refreshingRef.current = true;
    lastRefreshAttemptRef.current = now;
    try {
      const { data, error: rpcError } = await createClient().rpc("get_my_card", {
        p_shop_slug: slug,
      });
      if (rpcError) {
        if (rpcError.message.trim() === "not_authorized") {
          router.refresh();
          return;
        }
        setError(frenchError(rpcError.message));
      } else if (data) {
        setCard(data as CardData);
        lastSuccessfulRefreshRef.current = Date.now();
        setError(null);
      }
    } catch {
      setError(NETWORK_ERROR);
    } finally {
      refreshingRef.current = false;
    }
  }, [slug, router]);

  useEffect(() => {
    const onWake = () => {
      if (document.visibilityState === "visible") void refresh(true);
    };
    window.addEventListener("focus", onWake);
    document.addEventListener("visibilitychange", onWake);
    const id = setInterval(() => {
      if (document.visibilityState === "visible") void refresh();
    }, REFRESH_MS);
    return () => {
      window.removeEventListener("focus", onWake);
      document.removeEventListener("visibilitychange", onWake);
      clearInterval(id);
    };
  }, [refresh]);

  useEffect(() => {
    if (view !== "redeem" || !redeem) return;
    const id = setInterval(() => setNow(Date.now()), 1000);
    return () => clearInterval(id);
  }, [view, redeem]);

  const startRedeem = useCallback(async () => {
    setTokenBusy(true);
    setError(null);
    try {
      const { data, error: rpcError } = await createClient().rpc(
        "create_redeem_token",
        { p_shop_slug: slug },
      );
      if (rpcError) {
        if (rpcError.message.trim() === "not_authorized") {
          router.refresh();
          return;
        }
        setError(frenchError(rpcError.message));
      } else if (data) {
        const result = data as { redeem_token: string };
        const receivedAt = Date.now();
        setRedeem({
          token: result.redeem_token,
          deadline: receivedAt + REDEEM_TTL_MS,
        });
        setNow(receivedAt);
        setView("redeem");
      }
    } catch {
      setError(NETWORK_ERROR);
    } finally {
      setTokenBusy(false);
    }
  }, [slug, router]);

  async function signOut() {
    setSigningOut(true);
    setError(null);
    try {
      await createClient().auth.signOut();
      setSigningOut(false);
      router.refresh();
    } catch {
      setError(NETWORK_ERROR);
      setSigningOut(false);
    }
  }

  const remaining = redeem
    ? Math.max(
        0,
        Math.min(300, Math.ceil((redeem.deadline - now) / 1000)),
      )
    : 0;

  const rewards = [...card.rewards].sort(
    (a, b) => a.cost - b.cost || a.name.localeCompare(b.name),
  );

  if (view === "redeem" && redeem) {
    const expired = remaining <= 0;
    return (
      <div className="fixed inset-0 z-50 overflow-y-auto bg-emerald-700 text-white">
        <div className="mx-auto flex min-h-dvh w-full max-w-md flex-col px-5 py-5">
          <div className="flex items-center justify-between">
            <button
              type="button"
              onClick={() => {
                setView("card");
                setRedeem(null);
                setError(null);
              }}
              className="rounded-full bg-emerald-900/40 px-4 py-2 text-base font-semibold"
            >
              ← Retour
            </button>
            <span className="text-sm font-medium text-emerald-100">
              {card.shop_name}
            </span>
          </div>

          <div className="flex flex-1 flex-col items-center justify-center gap-5 py-6 text-center">
            <div>
              <p className="text-xs font-semibold uppercase tracking-[0.2em] text-emerald-200">
                Utiliser mes points
              </p>
              <h1 className="mt-1 text-2xl font-bold">À présenter au comptoir</h1>
            </div>

            {expired ? (
              <div className="w-full rounded-3xl bg-emerald-900/40 p-6">
                <p className="text-xl font-semibold">Code expiré</p>
                <p className="mt-1 text-sm text-emerald-100">
                  Demandez un nouveau code pour continuer.
                </p>
              </div>
            ) : (
              <>
                <div className="keep-light rounded-3xl bg-white p-4 shadow-2xl">
                  <QrCode value={`r:${redeem.token}`} className="h-64 w-64" />
                </div>
                <div className="rounded-full bg-emerald-900/50 px-6 py-2 font-mono text-3xl font-bold tabular-nums">
                  {formatTime(remaining)}
                </div>
                <p className="text-sm text-emerald-100">
                  Valable 5 minutes · {card.name}
                </p>
              </>
            )}

            {error && (
              <p
                role="alert"
                className="w-full rounded-xl bg-white/15 px-3 py-2 text-sm text-white"
              >
                {error}
              </p>
            )}

            {expired && (
              <button
                type="button"
                onClick={startRedeem}
                disabled={tokenBusy}
                className="w-full rounded-2xl bg-white px-5 py-4 text-base font-bold text-emerald-800 disabled:opacity-60"
              >
                {tokenBusy ? "Création…" : "Nouveau code"}
              </button>
            )}
          </div>
        </div>
      </div>
    );
  }

  return (
    <div className="mx-auto min-h-dvh w-full max-w-5xl app-shell app-shell--card bg-[#f4f8f6] px-4 pb-28 pt-5 dark:bg-[#0b1720]">
      <div className="mb-3 flex items-center justify-between gap-2">
        <Link
          href="/mes-cartes"
          className="rounded-full bg-white px-3 py-1.5 text-sm font-semibold text-slate-700 shadow-sm"
        >
          ← Mes cartes
        </Link>
        <div className="flex items-center gap-2">
          <ThemeToggle />
          <button
            type="button"
            onClick={signOut}
            disabled={signingOut}
            className="shrink-0 rounded-full px-3 py-1.5 text-sm font-semibold text-slate-600 underline-offset-2 hover:underline disabled:opacity-60"
          >
            {signingOut ? "…" : "Se déconnecter"}
          </button>
        </div>
      </div>

      <header className="rounded-3xl border border-white bg-white/80 px-4 py-5 text-center shadow-sm dark:border-slate-700 dark:bg-slate-900/70">
        <p className="text-xs font-semibold uppercase tracking-wider text-slate-500">
          Carte de fidélité
        </p>
        <h1 className="mt-1 truncate text-2xl font-bold">{card.shop_name}</h1>
        <p className="mt-1 text-xs text-slate-500">{card.name}</p>
      </header>

      <section className="relative mt-4 overflow-hidden rounded-[2rem] bg-gradient-to-br from-[#102c25] via-[#123c31] to-emerald-700 p-5 text-white shadow-xl shadow-emerald-950/15">
        <p className="text-center text-xs font-semibold uppercase tracking-wider text-slate-400">
          Mes points
        </p>
        <p className="mt-1 text-center text-7xl font-black tracking-tight tabular-nums">
          {card.balance}
        </p>

        <div className="keep-light mt-5 flex flex-col items-center rounded-3xl bg-white p-5 text-slate-900 shadow-inner">
          <QrCode value={`c:${card.card_code}`} className="h-52 w-52" />
          <p className="mt-3 text-xs font-semibold uppercase tracking-widest text-slate-500">
            Carte de fidélité
          </p>
          <p className="font-mono text-sm tracking-widest text-slate-400">
            {card.card_code}
          </p>
        </div>

        <button
          type="button"
          onClick={startRedeem}
          disabled={tokenBusy}
          className="mt-5 w-full rounded-2xl bg-white px-5 py-4 text-base font-extrabold text-emerald-900 shadow-lg transition hover:bg-emerald-50 active:scale-[0.99] disabled:opacity-60"
        >
          {tokenBusy ? "Préparation…" : "Utiliser mes points"}
        </button>

        {error && (
          <p
            role="alert"
            className="mt-3 rounded-xl bg-red-50 px-3 py-2 text-sm text-red-700"
          >
            {error}
          </p>
        )}
      </section>

      <section className="mt-6">
        <div className="mb-3 flex items-end justify-between"><div><p className="text-[11px] font-bold uppercase tracking-[0.18em] text-emerald-700 dark:text-emerald-400">À débloquer</p><h2 className="mt-1 text-lg font-black tracking-tight text-slate-900 dark:text-white">Récompenses</h2></div><span className="text-xs font-semibold text-slate-500">{rewards.length} offre{rewards.length > 1 ? "s" : ""}</span></div>
        {rewards.length === 0 ? (
          <p className="mt-2 text-sm text-slate-500">
            Aucune récompense pour le moment.
          </p>
        ) : (
          <ul className="mt-2 divide-y divide-slate-100 rounded-3xl border border-white bg-white shadow-sm dark:divide-slate-700 dark:border-slate-700 dark:bg-slate-900">
            {rewards.map((reward) => {
              const missing = reward.cost - card.balance;
              const available = missing <= 0;
              return (
                <li
                  key={reward.id}
                  className="flex items-center justify-between gap-3 px-4 py-4"
                >
                  <div className="min-w-0">
                    <p className="truncate text-base font-medium">
                      {reward.name}
                    </p>
                    <p className="text-xs text-slate-500">{reward.cost} pts</p>
                  </div>
                  <span
                    className={`shrink-0 rounded-full px-3 py-1.5 text-sm font-semibold ${
                      available
                        ? "bg-emerald-50 text-emerald-700"
                        : "bg-slate-100 text-slate-600"
                    }`}
                  >
                    {available ? "Disponible" : `Encore ${missing} pts`}
                  </span>
                </li>
              );
            })}
          </ul>
        )}
      </section>
    </div>
  );
}
