"use client";

import Link from "next/link";
import { useRouter } from "next/navigation";
import { useCallback, useEffect, useRef, useState } from "react";
import { NETWORK_ERROR, frenchError } from "@/lib/errors";
import { formatDate } from "@/lib/format";
import { createClient } from "@/lib/supabase/client";
import { QrCode } from "./qr-code";
import type { CardData, Transaction } from "./types";

type RedeemToken = { token: string; deadline: number };

const REDEEM_TTL_MS = 5 * 60 * 1000;

function formatTime(totalSeconds: number) {
  const minutes = Math.floor(totalSeconds / 60);
  const seconds = totalSeconds % 60;
  return `${minutes}:${String(seconds).padStart(2, "0")}`;
}

function transactionTitle(transaction: Transaction) {
  if (transaction.type === "earn") return "Points gagnés";
  if (transaction.type === "reversal") return "Transaction annulée";
  return transaction.reward_name
    ? `Récompense : ${transaction.reward_name}`
    : "Récompense échangée";
}

function transactionDetail(transaction: Transaction) {
  const date = formatDate(transaction.created_at);
  if (transaction.type === "earn" && transaction.amount_da != null) {
    return `Achat de ${transaction.amount_da} DA · ${date}`;
  }
  return date;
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
  const [refreshing, setRefreshing] = useState(false);
  const [signingOut, setSigningOut] = useState(false);
  const [error, setError] = useState<string | null>(null);

  const [view, setView] = useState<"card" | "redeem">("card");
  const [redeem, setRedeem] = useState<RedeemToken | null>(null);
  const [tokenBusy, setTokenBusy] = useState(false);
  const [now, setNow] = useState(0);

  const refreshingRef = useRef(false);

  const refresh = useCallback(async () => {
    if (refreshingRef.current) return;
    refreshingRef.current = true;
    setRefreshing(true);
    setError(null);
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
      }
    } catch {
      setError(NETWORK_ERROR);
    } finally {
      refreshingRef.current = false;
      setRefreshing(false);
    }
  }, [slug, router]);

  useEffect(() => {
    const onWake = () => {
      if (document.visibilityState === "visible") void refresh();
    };
    window.addEventListener("focus", onWake);
    document.addEventListener("visibilitychange", onWake);
    return () => {
      window.removeEventListener("focus", onWake);
      document.removeEventListener("visibilitychange", onWake);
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
  const available = rewards.filter((reward) => reward.cost <= card.balance);
  const upcoming = rewards.filter((reward) => reward.cost > card.balance);
  const nextReward = upcoming[0];
  const progress = nextReward
    ? Math.min(100, Math.round((card.balance / nextReward.cost) * 100))
    : 100;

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
              className="rounded-full bg-emerald-900/40 px-4 py-2 text-sm font-semibold"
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
                <div className="rounded-3xl bg-white p-4 shadow-2xl">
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
    <div className="mx-auto w-full max-w-md px-4 pb-10 pt-5">
      <div className="mb-3">
        <Link
          href="/mes-cartes"
          className="inline-flex items-center rounded-full bg-white px-3 py-1.5 text-sm font-semibold text-slate-700 shadow-sm"
        >
          ← Mes cartes
        </Link>
      </div>
      <header className="mb-5 flex items-start justify-between gap-3">
        <div className="min-w-0">
          <p className="text-xs font-semibold uppercase tracking-wider text-slate-500">
            {card.shop_name}
          </p>
          <h1 className="mt-0.5 truncate text-2xl font-bold">{card.name}</h1>
        </div>
        <button
          type="button"
          onClick={signOut}
          disabled={signingOut}
          className="shrink-0 rounded-full px-3 py-1.5 text-sm font-semibold text-slate-600 underline-offset-2 hover:underline disabled:opacity-60"
        >
          {signingOut ? "…" : "Se déconnecter"}
        </button>
      </header>

      <section className="rounded-3xl bg-slate-900 p-5 text-white shadow-sm">
        <div className="flex items-start justify-between gap-3">
          <div>
            <p className="text-xs font-semibold uppercase tracking-wider text-slate-400">
              Mes points
            </p>
            <p className="text-4xl font-bold tabular-nums">{card.balance}</p>
          </div>
          <button
            type="button"
            onClick={refresh}
            disabled={refreshing}
            className="rounded-full bg-white/10 px-4 py-2 text-sm font-semibold text-white disabled:opacity-60"
          >
            {refreshing ? "Actualisation…" : "Actualiser"}
          </button>
        </div>

        <div className="mt-5 flex flex-col items-center rounded-2xl bg-white p-4 text-slate-900">
          <QrCode value={`c:${card.card_code}`} className="h-44 w-44" />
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
          className="mt-4 w-full rounded-2xl bg-emerald-500 px-5 py-4 text-base font-bold text-white transition active:scale-[0.99] disabled:opacity-60"
        >
          {tokenBusy ? "Préparation du code…" : "Utiliser mes points"}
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
        <h2 className="text-xs font-bold uppercase tracking-wider text-slate-500">
          Récompenses
        </h2>
        {rewards.length === 0 ? (
          <p className="mt-2 text-sm text-slate-500">
            Aucune récompense disponible pour le moment.
          </p>
        ) : (
          <>
            {nextReward && (
              <div className="mt-2 rounded-2xl bg-white p-4">
                <div className="flex items-center justify-between gap-3">
                  <span className="text-sm font-medium">
                    Encore {nextReward.cost - card.balance} pts pour{" "}
                    {nextReward.name}
                  </span>
                  <span className="shrink-0 text-xs font-semibold tabular-nums text-slate-500">
                    {progress}%
                  </span>
                </div>
                <div
                  role="progressbar"
                  aria-valuemin={0}
                  aria-valuemax={nextReward.cost}
                  aria-valuenow={card.balance}
                  className="mt-2 h-2 overflow-hidden rounded-full bg-slate-100"
                >
                  <div
                    className="h-full rounded-full bg-emerald-500"
                    style={{ width: `${progress}%` }}
                  />
                </div>
              </div>
            )}

            {available.length > 0 && (
              <div className="mt-4">
                <h3 className="text-xs font-semibold uppercase tracking-wider text-emerald-700">
                  Disponible
                </h3>
                <ul className="mt-2 divide-y divide-slate-200 rounded-2xl bg-white">
                  {available.map((reward) => (
                    <li
                      key={reward.id}
                      className="flex items-center justify-between gap-3 px-4 py-3"
                    >
                      <span className="text-sm font-medium">{reward.name}</span>
                      <span className="shrink-0 rounded-full bg-emerald-50 px-2.5 py-1 text-sm font-semibold tabular-nums text-emerald-700">
                        {reward.cost} pts
                      </span>
                    </li>
                  ))}
                </ul>
              </div>
            )}

            {upcoming.length > 0 && (
              <div className="mt-4">
                <h3 className="text-xs font-semibold uppercase tracking-wider text-slate-500">
                  Bientôt
                </h3>
                <ul className="mt-2 divide-y divide-slate-200 rounded-2xl bg-white">
                  {upcoming.map((reward) => (
                    <li
                      key={reward.id}
                      className="flex items-center justify-between gap-3 px-4 py-3"
                    >
                      <div className="min-w-0">
                        <p className="truncate text-sm font-medium">
                          {reward.name}
                        </p>
                        <p className="text-xs text-slate-500">
                          Encore {reward.cost - card.balance} pts
                        </p>
                      </div>
                      <span className="shrink-0 rounded-full bg-slate-100 px-2.5 py-1 text-sm font-semibold tabular-nums">
                        {reward.cost} pts
                      </span>
                    </li>
                  ))}
                </ul>
              </div>
            )}
          </>
        )}
      </section>

      <section className="mt-6">
        <h2 className="text-xs font-bold uppercase tracking-wider text-slate-500">
          Dernières transactions
        </h2>
        {card.transactions.length === 0 ? (
          <p className="mt-2 text-sm text-slate-500">
            Aucune transaction pour le moment.
          </p>
        ) : (
          <ul className="mt-2 divide-y divide-slate-200 rounded-2xl bg-white">
            {card.transactions.map((transaction) => (
              <li
                key={transaction.id}
                className="flex items-center justify-between gap-3 px-4 py-3"
              >
                <div className="min-w-0">
                  <p className="truncate text-sm font-medium">
                    {transactionTitle(transaction)}
                  </p>
                  <p className="text-xs text-slate-500">
                    {transactionDetail(transaction)}
                  </p>
                </div>
                <span
                  className={`shrink-0 text-sm font-bold tabular-nums ${
                    transaction.points > 0
                      ? "text-emerald-600"
                      : transaction.points < 0
                        ? "text-slate-700"
                        : "text-slate-400"
                  }`}
                >
                  {transaction.points > 0
                    ? `+${transaction.points}`
                    : transaction.points}{" "}
                  pts
                </span>
              </li>
            ))}
          </ul>
        )}
      </section>
    </div>
  );
}
