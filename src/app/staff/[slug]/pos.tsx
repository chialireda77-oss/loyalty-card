"use client";

import { useCallback, useState, type FormEvent } from "react";
import { NETWORK_ERROR, frenchError, isKnownErrorCode } from "@/lib/errors";
import { formatDate } from "@/lib/format";
import { requestIdFor, settleRequest, type PendingRequest } from "@/lib/rpc-request";
import { createClient } from "@/lib/supabase/client";
import {
  loadTransactionRows,
  type TransactionRow,
} from "@/lib/transactions";
import { QrScanner } from "./qr-scanner";
import type { RedeemLookup, Shop, StaffRole } from "./types";

function networkRetryError() {
  return `${NETWORK_ERROR} Cliquez sur « Réessayer ».`;
}

function normalizeCardCode(raw: string) {
  return raw.trim().replace(/^c:/i, "").trim().toUpperCase();
}

function normalizeToken(raw: string) {
  return raw.trim().replace(/^r:/i, "").trim().toLowerCase();
}

function transactionTitle(tx: TransactionRow) {
  if (tx.type === "earn") return "Points gagnés";
  if (tx.type === "reversal") return "Transaction annulée";
  return "Récompense échangée";
}

function transactionDetail(tx: TransactionRow) {
  const parts = [tx.card_name];
  if (tx.type === "earn" && tx.amount_da != null) {
    parts.push(`Achat de ${tx.amount_da} DA`);
  }
  if (tx.type === "redeem" && tx.reward_name) {
    parts.push(tx.reward_name);
  }
  parts.push(formatDate(tx.created_at));
  return parts.join(" · ");
}

export function Pos({
  shop,
  staffId,
  role,
  initialTransactions,
}: {
  shop: Shop;
  staffId: string;
  role: StaffRole;
  initialTransactions: TransactionRow[];
}) {
  const [scanTarget, setScanTarget] = useState<"card" | "token" | null>(null);

  const [cardCodeInput, setCardCodeInput] = useState("");
  const [card, setCard] = useState<{
    code: string;
    name: string;
    balance: number;
  } | null>(null);
  const [cardError, setCardError] = useState<string | null>(null);
  const [cardBusy, setCardBusy] = useState(false);
  const [amount, setAmount] = useState("");
  const [earnBusy, setEarnBusy] = useState(false);
  const [earnMessage, setEarnMessage] = useState<string | null>(null);
  const [earnPending, setEarnPending] = useState<PendingRequest | null>(null);

  const [tokenInput, setTokenInput] = useState("");
  const [redeem, setRedeem] = useState<RedeemLookup | null>(null);
  const [redeemError, setRedeemError] = useState<string | null>(null);
  const [redeemBusy, setRedeemBusy] = useState(false);
  const [redeemMessage, setRedeemMessage] = useState<string | null>(null);
  const [redeemingId, setRedeemingId] = useState<string | null>(null);
  const [redeemPending, setRedeemPending] = useState<PendingRequest | null>(
    null,
  );

  const [transactions, setTransactions] =
    useState<TransactionRow[]>(initialTransactions);
  const [txLoading, setTxLoading] = useState(false);
  const [txError, setTxError] = useState<string | null>(null);
  const [txMessage, setTxMessage] = useState<string | null>(null);
  const [reversingId, setReversingId] = useState<string | null>(null);

  const loadTransactions = useCallback(async () => {
    setTxLoading(true);
    setTxError(null);
    try {
      setTransactions(await loadTransactionRows(createClient()));
    } catch {
      setTxError("Impossible de charger les transactions.");
    } finally {
      setTxLoading(false);
    }
  }, []);

  async function refreshCardPreview() {
    if (!card) return;
    try {
      const { data } = await createClient().rpc("lookup_card", {
        p_card_code: card.code,
      });
      if (data) {
        const result = data as { name: string; balance: number };
        setCard({ code: card.code, name: result.name, balance: result.balance });
      }
    } catch {}
  }

  async function lookupCard(raw: string) {
    const code = normalizeCardCode(raw);
    if (!code) {
      setCard(null);
      setCardError("Saisissez ou scannez le code de la carte.");
      return;
    }
    setCardBusy(true);
    setCardError(null);
    setEarnMessage(null);
    try {
      const { data, error } = await createClient().rpc("lookup_card", {
        p_card_code: code,
      });
      if (error) {
        setCard(null);
        setCardError(
          isKnownErrorCode(error.message)
            ? frenchError(error.message)
            : networkRetryError(),
        );
        return;
      }
      const result = data as { name: string; balance: number };
      setCard({ code, name: result.name, balance: result.balance });
      setCardCodeInput(code);
    } catch {
      setCard(null);
      setCardError(networkRetryError());
    } finally {
      setCardBusy(false);
    }
  }

  function submitCard(event: FormEvent) {
    event.preventDefault();
    void lookupCard(cardCodeInput);
  }

  const amountNumber = Number(amount);
  const amountIsValid = /^\d+$/.test(amount.trim()) && amountNumber > 0;
  const previewPoints = amountIsValid
    ? Math.floor(amountNumber / shop.da_per_point)
    : 0;
  const earnKey = card ? `${card.code}:${amountNumber}` : "";
  const earnCanRetry = Boolean(card && earnPending?.key === earnKey);

  async function earn(event: FormEvent) {
    event.preventDefault();
    if (!card) return;
    if (!amountIsValid) {
      setCardError("Saisissez un montant valide en DA.");
      return;
    }
    if (previewPoints < 1) {
      setCardError("Le montant est trop petit pour rapporter au moins 1 point.");
      return;
    }
    setEarnBusy(true);
    setCardError(null);
    setEarnMessage(null);
    const key = `${card.code}:${amountNumber}`;
    const { id, pending: nextPending } = requestIdFor(
      earnPending,
      key,
      () => crypto.randomUUID(),
    );
    setEarnPending(nextPending);
    try {
      const supabase = createClient();
      const { data, error } = await supabase.rpc("earn_points", {
        p_card_code: card.code,
        p_amount_da: amountNumber,
        p_request_id: id,
      });
      if (error) {
        const businessError = isKnownErrorCode(error.message);
        setEarnPending(
          settleRequest(
            nextPending,
            businessError ? "business_error" : "unknown_error",
          ),
        );
        setCardError(
          businessError ? frenchError(error.message) : networkRetryError(),
        );
        return;
      }
      setEarnPending(settleRequest(nextPending, "success"));
      const tx = data as { points: number };
      setEarnMessage(
        `${tx.points} ${tx.points > 1 ? "points ajoutés" : "point ajouté"} à ${card.name}.`,
      );
      setAmount("");
      const { data: refreshed } = await supabase.rpc("lookup_card", {
        p_card_code: card.code,
      });
      if (refreshed) {
        const result = refreshed as { name: string; balance: number };
        setCard({ code: card.code, name: result.name, balance: result.balance });
      } else {
        setCard({ ...card, balance: card.balance + tx.points });
      }
      await loadTransactions();
    } catch {
      setCardError(networkRetryError());
    } finally {
      setEarnBusy(false);
    }
  }

  async function lookupToken(raw: string) {
    const token = normalizeToken(raw);
    if (!token) {
      setRedeem(null);
      setRedeemError("Saisissez ou scannez le code de retrait.");
      return;
    }
    setRedeemBusy(true);
    setRedeemError(null);
    setRedeemMessage(null);
    try {
      const { data, error } = await createClient().rpc("lookup_redeem_token", {
        p_redeem_token: token,
      });
      if (error) {
        setRedeem(null);
        setRedeemError(
          isKnownErrorCode(error.message)
            ? frenchError(error.message)
            : networkRetryError(),
        );
        return;
      }
      const result = data as {
        name: string;
        balance: number;
        rewards: RedeemLookup["rewards"];
      };
      setRedeem({
        token,
        name: result.name,
        balance: result.balance,
        rewards: result.rewards,
      });
      setTokenInput(token);
    } catch {
      setRedeem(null);
      setRedeemError(networkRetryError());
    } finally {
      setRedeemBusy(false);
    }
  }

  function submitToken(event: FormEvent) {
    event.preventDefault();
    void lookupToken(tokenInput);
  }

  async function exchangeReward(reward: RedeemLookup["rewards"][number]) {
    if (!redeem) return;
    setRedeemingId(reward.id);
    setRedeemError(null);
    setRedeemMessage(null);
    const key = `${redeem.token}:${reward.id}`;
    const { id, pending: nextPending } = requestIdFor(
      redeemPending,
      key,
      () => crypto.randomUUID(),
    );
    setRedeemPending(nextPending);
    try {
      const { error } = await createClient().rpc("redeem_reward", {
        p_redeem_token: redeem.token,
        p_reward_id: reward.id,
        p_request_id: id,
      });
      if (error) {
        const businessError = isKnownErrorCode(error.message);
        setRedeemPending(
          settleRequest(
            nextPending,
            businessError ? "business_error" : "unknown_error",
          ),
        );
        setRedeemError(
          businessError ? frenchError(error.message) : networkRetryError(),
        );
        return;
      }
      setRedeemPending(settleRequest(nextPending, "success"));
      setRedeemMessage(
        `${reward.name} échangé (-${reward.cost} points) pour ${redeem.name}.`,
      );
      setRedeem(null);
      setTokenInput("");
      await loadTransactions();
      await refreshCardPreview();
    } catch {
      setRedeemError(networkRetryError());
    } finally {
      setRedeemingId(null);
    }
  }

  async function reverseTransaction(tx: TransactionRow) {
    setReversingId(tx.id);
    setTxError(null);
    setTxMessage(null);
    try {
      const { data, error } = await createClient().rpc("reverse_transaction", {
        p_transaction_id: tx.id,
      });
      if (error) {
        setTxError(
          isKnownErrorCode(error.message)
            ? frenchError(error.message)
            : networkRetryError(),
        );
        return;
      }
      const result = data as { points: number };
      setTxMessage(
        `Transaction annulée (${result.points > 0 ? "+" : ""}${result.points} pts).`,
      );
      await loadTransactions();
      await refreshCardPreview();
    } catch {
      setTxError(networkRetryError());
    } finally {
      setReversingId(null);
    }
  }

  function handleScan(value: string) {
    const target = scanTarget;
    setScanTarget(null);
    const trimmed = value.trim();
    if (target === "card") {
      if (!/^c:/i.test(trimmed)) {
        setCardError("Ce QR code n’est pas une carte de fidélité.");
        return;
      }
      const code = normalizeCardCode(trimmed);
      setCardCodeInput(code);
      void lookupCard(code);
    } else if (target === "token") {
      if (!/^r:/i.test(trimmed)) {
        setRedeemError("Ce QR code n’est pas un code de retrait.");
        return;
      }
      const token = normalizeToken(trimmed);
      setTokenInput(token);
      void lookupToken(token);
    }
  }

  function canReverse(tx: TransactionRow) {
    if (tx.type === "reversal" || tx.reversed) return false;
    if (role === "cashier" && tx.staff_id !== staffId) return false;
    return true;
  }

  return (
    <div className="space-y-6">
      <section className="rounded-2xl bg-white p-4 shadow-sm">
        <h2 className="text-sm font-bold">Ajouter des points</h2>
        <p className="mt-1 text-xs text-slate-500">
          1 point par {shop.da_per_point} DA · max {shop.max_order_da} DA par
          achat.
        </p>

        <form onSubmit={submitCard} className="mt-3 flex gap-2">
          <label htmlFor="card-code" className="sr-only">
            Code de la carte
          </label>
          <input
            id="card-code"
            value={cardCodeInput}
            onChange={(event) => setCardCodeInput(event.target.value)}
            placeholder="Code carte (c:…)"
            autoComplete="off"
            autoCapitalize="characters"
            className="min-w-0 flex-1 rounded-xl border border-slate-300 bg-white px-3 py-2.5 font-mono text-sm uppercase outline-none focus:border-emerald-600 focus:ring-2 focus:ring-emerald-100"
          />
          <button
            type="submit"
            disabled={cardBusy}
            className="shrink-0 rounded-xl bg-slate-900 px-4 py-2.5 text-sm font-semibold text-white disabled:opacity-60"
          >
            {cardBusy ? "…" : "Vérifier"}
          </button>
        </form>
        <button
          type="button"
          onClick={() => setScanTarget("card")}
          className="mt-2 w-full rounded-xl border border-slate-300 px-4 py-2.5 text-sm font-semibold text-slate-700"
        >
          Scanner le QR de la carte
        </button>

        {cardError && (
          <p role="alert" className="mt-3 rounded-xl bg-red-50 px-3 py-2 text-sm text-red-700">
            {cardError}
          </p>
        )}

        {card && (
          <div className="mt-4 rounded-xl bg-slate-100 p-3">
            <div className="flex items-start justify-between gap-3">
              <div className="min-w-0">
                <p className="truncate font-semibold">{card.name}</p>
                <p className="font-mono text-xs text-slate-500">{card.code}</p>
              </div>
              <div className="shrink-0 text-right">
                <p className="text-xs uppercase tracking-wider text-slate-500">
                  Solde
                </p>
                <p className="text-xl font-bold tabular-nums">
                  {card.balance} pts
                </p>
              </div>
            </div>

            <form onSubmit={earn} className="mt-3 space-y-2">
              <label htmlFor="amount" className="block text-xs font-medium text-slate-600">
                Montant de l’achat (DA)
              </label>
              <input
                id="amount"
                type="number"
                inputMode="numeric"
                min={1}
                step={1}
                value={amount}
                onChange={(event) => setAmount(event.target.value)}
                placeholder="Ex. 1500"
                className="w-full rounded-xl border border-slate-300 bg-white px-3 py-2.5 text-base outline-none focus:border-emerald-600 focus:ring-2 focus:ring-emerald-100"
              />
              <p className="text-xs text-slate-500">
                {amountIsValid
                  ? previewPoints > 0
                    ? `= ${previewPoints} ${previewPoints > 1 ? "points" : "point"}`
                    : "Montant trop petit pour rapporter 1 point."
                  : `1 point par ${shop.da_per_point} DA`}
              </p>
              <button
                type="submit"
                disabled={earnBusy || !amountIsValid || previewPoints < 1}
                className="w-full rounded-xl bg-emerald-600 px-4 py-3 text-sm font-bold text-white disabled:opacity-60"
              >
                {earnBusy
                  ? "Enregistrement…"
                  : earnCanRetry
                    ? "Réessayer"
                    : previewPoints > 0
                      ? `Ajouter ${previewPoints} ${previewPoints > 1 ? "points" : "point"}`
                      : "Ajouter des points"}
              </button>
            </form>
          </div>
        )}

        {earnMessage && (
          <p role="status" className="mt-3 rounded-xl bg-emerald-50 px-3 py-2 text-sm text-emerald-800">
            {earnMessage}
          </p>
        )}
      </section>

      <section className="rounded-2xl bg-white p-4 shadow-sm">
        <h2 className="text-sm font-bold">Utiliser des points</h2>
        <p className="mt-1 text-xs text-slate-500">
          Scannez le QR « À présenter au comptoir » de l’étudiant, puis choisissez
          sa récompense.
        </p>

        <form onSubmit={submitToken} className="mt-3 flex gap-2">
          <label htmlFor="redeem-token" className="sr-only">
            Code de retrait
          </label>
          <input
            id="redeem-token"
            value={tokenInput}
            onChange={(event) => setTokenInput(event.target.value)}
            placeholder="Code de retrait (r:…)"
            autoComplete="off"
            autoCapitalize="none"
            className="min-w-0 flex-1 rounded-xl border border-slate-300 bg-white px-3 py-2.5 font-mono text-sm outline-none focus:border-emerald-600 focus:ring-2 focus:ring-emerald-100"
          />
          <button
            type="submit"
            disabled={redeemBusy}
            className="shrink-0 rounded-xl bg-slate-900 px-4 py-2.5 text-sm font-semibold text-white disabled:opacity-60"
          >
            {redeemBusy ? "…" : "Vérifier"}
          </button>
        </form>
        <button
          type="button"
          onClick={() => setScanTarget("token")}
          className="mt-2 w-full rounded-xl border border-slate-300 px-4 py-2.5 text-sm font-semibold text-slate-700"
        >
          Scanner le QR de retrait
        </button>

        {redeemError && (
          <p role="alert" className="mt-3 rounded-xl bg-red-50 px-3 py-2 text-sm text-red-700">
            {redeemError}
          </p>
        )}

        {redeem && (
          <div className="mt-4 rounded-xl bg-slate-100 p-3">
            <div className="flex items-center justify-between gap-3">
              <p className="truncate font-semibold">{redeem.name}</p>
              <p className="shrink-0 font-bold tabular-nums">
                {redeem.balance} pts
              </p>
            </div>
            {redeem.rewards.length === 0 ? (
              <p className="mt-2 text-sm text-slate-500">
                Aucune récompense active.
              </p>
            ) : (
              <ul className="mt-2 divide-y divide-slate-200 rounded-xl bg-white">
                {redeem.rewards.map((reward) => (
                  <li
                    key={reward.id}
                    className="flex items-center justify-between gap-3 px-3 py-2.5"
                  >
                    <div className="min-w-0">
                      <p className="truncate text-sm font-medium">{reward.name}</p>
                      <p className="text-xs text-slate-500">{reward.cost} pts</p>
                    </div>
                    {redeem.balance >= reward.cost ? (
                      <button
                        type="button"
                        onClick={() => exchangeReward(reward)}
                        disabled={Boolean(redeemingId)}
                        className="shrink-0 rounded-lg bg-emerald-600 px-3 py-2 text-xs font-bold text-white disabled:opacity-60"
                      >
                        {redeemingId === reward.id
                          ? "…"
                          : redeemPending?.key ===
                              `${redeem.token}:${reward.id}`
                            ? "Réessayer"
                            : "Échanger"}
                      </button>
                    ) : (
                      <span className="shrink-0 text-xs font-medium text-slate-400">
                        Points insuffisants
                      </span>
                    )}
                  </li>
                ))}
              </ul>
            )}
          </div>
        )}

        {redeemMessage && (
          <p role="status" className="mt-3 rounded-xl bg-emerald-50 px-3 py-2 text-sm text-emerald-800">
            {redeemMessage}
          </p>
        )}
      </section>

      <section className="rounded-2xl bg-white p-4 shadow-sm">
        <div className="flex items-center justify-between gap-3">
          <h2 className="text-sm font-bold">Transactions récentes</h2>
          <button
            type="button"
            onClick={() => void loadTransactions()}
            disabled={txLoading}
            className="rounded-full bg-slate-100 px-3 py-1.5 text-xs font-semibold text-slate-700 disabled:opacity-60"
          >
            {txLoading ? "…" : "Actualiser"}
          </button>
        </div>
        {role === "cashier" && (
          <p className="mt-1 text-xs text-slate-500">
            Vous pouvez annuler vos propres transactions dans les 10 minutes.
          </p>
        )}

        {txError && (
          <p role="alert" className="mt-3 rounded-xl bg-red-50 px-3 py-2 text-sm text-red-700">
            {txError}
          </p>
        )}
        {txMessage && (
          <p role="status" className="mt-3 rounded-xl bg-emerald-50 px-3 py-2 text-sm text-emerald-800">
            {txMessage}
          </p>
        )}

        {txLoading && transactions.length === 0 ? (
          <p className="mt-3 text-sm text-slate-500">Chargement…</p>
        ) : transactions.length === 0 ? (
          <p className="mt-3 text-sm text-slate-500">
            Aucune transaction récente.
          </p>
        ) : (
          <ul className="mt-3 divide-y divide-slate-200 rounded-xl bg-slate-50">
            {transactions.map((tx) => (
              <li
                key={tx.id}
                className="flex items-start justify-between gap-3 px-3 py-3"
              >
                <div className="min-w-0">
                  <p className="text-sm font-medium">{transactionTitle(tx)}</p>
                  <p className="text-xs text-slate-500">
                    {transactionDetail(tx)}
                  </p>
                  {tx.reversed && (
                    <p className="mt-0.5 text-xs font-medium text-amber-600">
                      Déjà annulée
                    </p>
                  )}
                </div>
                <div className="flex shrink-0 flex-col items-end gap-1.5">
                  <span
                    className={`text-sm font-bold tabular-nums ${
                      tx.points > 0
                        ? "text-emerald-600"
                        : tx.points < 0
                          ? "text-slate-700"
                          : "text-slate-400"
                    }`}
                  >
                    {tx.points > 0 ? `+${tx.points}` : tx.points} pts
                  </span>
                  {canReverse(tx) && (
                    <button
                      type="button"
                      onClick={() => reverseTransaction(tx)}
                      disabled={reversingId === tx.id}
                      className="rounded-lg border border-red-200 px-2.5 py-1 text-xs font-semibold text-red-700 disabled:opacity-60"
                    >
                      {reversingId === tx.id ? "…" : "Annuler"}
                    </button>
                  )}
                </div>
              </li>
            ))}
          </ul>
        )}
      </section>

      {scanTarget && (
        <QrScanner
          onScan={handleScan}
          onClose={() => setScanTarget(null)}
        />
      )}
    </div>
  );
}
