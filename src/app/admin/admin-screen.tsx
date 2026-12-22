"use client";

import { useCallback, useState, type FormEvent } from "react";
import { SignOutButton } from "@/components/sign-out-button";
import { NETWORK_ERROR, frenchError } from "@/lib/errors";
import { formatDate } from "@/lib/format";
import { createClient } from "@/lib/supabase/client";
import type { AdminShop } from "./types";

const STATUS_LABELS: Record<AdminShop["status"], string> = {
  pending: "En attente",
  trial: "Essai",
  active: "Actif",
  grace: "Grâce",
  expired: "Expiré",
};

const STATUS_CLASSES: Record<AdminShop["status"], string> = {
  pending: "bg-sky-50 text-sky-700",
  trial: "bg-slate-100 text-slate-700",
  active: "bg-emerald-50 text-emerald-700",
  grace: "bg-amber-50 text-amber-800",
  expired: "bg-red-50 text-red-700",
};

export function AdminScreen({ initialShops }: { initialShops: AdminShop[] }) {
  const [shops, setShops] = useState(initialShops);
  const [reloadError, setReloadError] = useState<string | null>(null);

  const reload = useCallback(async () => {
    setReloadError(null);
    try {
      const { data, error } = await createClient().rpc("admin_list_shops");
      if (error) {
        setReloadError(frenchError(error.message));
        return;
      }
      setShops((Array.isArray(data) ? data : []) as AdminShop[]);
    } catch {
      setReloadError(NETWORK_ERROR);
    }
  }, []);

  const monthTotal = shops.reduce((sum, shop) => sum + shop.month_total_da, 0);

  return (
    <div className="mx-auto w-full max-w-md px-4 pb-12 pt-5">
      <header className="mb-4 flex items-start justify-between gap-3">
        <div>
          <p className="text-xs font-semibold uppercase tracking-wider text-slate-500">
            Plateforme
          </p>
          <h1 className="mt-0.5 text-2xl font-bold">Administration</h1>
        </div>
        <SignOutButton className="shrink-0 rounded-full px-3 py-1.5 text-sm font-semibold text-slate-600 underline-offset-2 hover:underline disabled:opacity-60">
          Se déconnecter
        </SignOutButton>
      </header>

      <section className="mb-5 rounded-2xl bg-slate-900 p-4 text-white shadow-sm">
        <p className="text-xs font-semibold uppercase tracking-wider text-slate-400">
          Encaissé ce mois
        </p>
        <p className="mt-1 text-3xl font-bold tabular-nums">{monthTotal} DA</p>
      </section>

      <NewShopForm onCreated={reload} />

      {reloadError && (
        <p role="alert" className="mb-4 rounded-xl bg-red-50 px-3 py-2 text-sm text-red-700">
          {reloadError}
        </p>
      )}

      {shops.length === 0 ? (
        <p className="rounded-2xl bg-white p-4 text-sm text-slate-500 shadow-sm">
          Aucune boutique.
        </p>
      ) : (
        <ul className="space-y-4">
          {shops.map((shop) => (
            <li key={shop.shop_id}>
              <ShopCard shop={shop} onReload={reload} />
            </li>
          ))}
        </ul>
      )}
    </div>
  );
}

function CopyLink({ label, path }: { label: string; path: string }) {
  const [copied, setCopied] = useState(false);

  async function copy() {
    try {
      await navigator.clipboard.writeText(`${window.location.origin}${path}`);
      setCopied(true);
      setTimeout(() => setCopied(false), 2000);
    } catch {
      setCopied(false);
    }
  }

  return (
    <div className="rounded-xl bg-white p-2.5">
      <p className="text-xs font-medium text-slate-500">{label}</p>
      <div className="mt-1 flex items-center justify-between gap-2">
        <p className="truncate font-mono text-xs text-slate-700">{path}</p>
        <button
          type="button"
          onClick={copy}
          className="shrink-0 rounded-lg border border-slate-300 px-2.5 py-1 text-xs font-semibold text-slate-700"
        >
          {copied ? "Copié" : "Copier"}
        </button>
      </div>
    </div>
  );
}

function NewShopForm({ onCreated }: { onCreated: () => Promise<void> }) {
  const [name, setName] = useState("");
  const [months, setMonths] = useState("1");
  const [monthlyPrice, setMonthlyPrice] = useState("0");
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [created, setCreated] = useState<{
    shop_name: string;
    shop_slug: string;
    invite_token: string;
    invite_months: number;
    invite_monthly_price_da: number;
  } | null>(null);

  const monthsNumber = Number(months);
  const priceNumber = Number(monthlyPrice);
  const monthsValid = /^\d+$/.test(months.trim()) && monthsNumber >= 1 && monthsNumber <= 36;
  const priceValid = /^\d+$/.test(monthlyPrice.trim()) && priceNumber >= 0;
  const total = monthsValid && priceValid ? monthsNumber * priceNumber : 0;

  async function createShop(event: FormEvent) {
    event.preventDefault();
    const cleanName = name.trim();
    if (cleanName.length < 1 || cleanName.length > 60) {
      setError("Le nom doit contenir entre 1 et 60 caractères.");
      return;
    }
    if (!monthsValid) {
      setError("Le nombre de mois doit être compris entre 1 et 36.");
      return;
    }
    if (!priceValid) {
      setError("Le prix par mois doit être un entier positif ou zéro.");
      return;
    }
    setBusy(true);
    setError(null);
    setCreated(null);
    try {
      const { data, error: rpcError } = await createClient().rpc(
        "admin_create_shop",
        {
          p_name: cleanName,
          p_months: monthsNumber,
          p_monthly_price_da: priceNumber,
        },
      );
      if (rpcError) {
        setError(frenchError(rpcError.message));
        return;
      }
      const result = data as {
        shop_name: string;
        shop_slug: string;
        invite_token: string;
        invite_months: number;
        invite_monthly_price_da: number;
      };
      setCreated(result);
      setName("");
      setMonths("1");
      setMonthlyPrice("0");
      await onCreated();
    } catch {
      setError(NETWORK_ERROR);
    } finally {
      setBusy(false);
    }
  }

  return (
    <section className="mb-5 rounded-3xl bg-white p-4 shadow-sm">
      <h2 className="text-sm font-bold">Nouvelle boutique</h2>
      <form onSubmit={createShop} className="mt-3 space-y-3">
        <div>
          <label htmlFor="new-shop-name" className="block text-xs font-medium text-slate-600">
            Nom du fast food
          </label>
          <input
            id="new-shop-name"
            value={name}
            onChange={(event) => setName(event.target.value)}
            maxLength={60}
            required
            placeholder="Ex. Café Central"
            className="mt-1 w-full rounded-xl border border-slate-300 bg-white px-3 py-2.5 text-base outline-none focus:border-emerald-600 focus:ring-2 focus:ring-emerald-100"
          />
        </div>
        <div className="grid grid-cols-2 gap-2">
          <div>
            <label htmlFor="new-shop-months" className="block text-xs font-medium text-slate-600">
              Nombre de mois (1-36)
            </label>
            <input
              id="new-shop-months"
              type="number"
              inputMode="numeric"
              min={1}
              max={36}
              step={1}
              value={months}
              onChange={(event) => setMonths(event.target.value)}
              required
              className="mt-1 w-full rounded-xl border border-slate-300 bg-white px-3 py-2.5 text-base outline-none focus:border-emerald-600 focus:ring-2 focus:ring-emerald-100"
            />
          </div>
          <div>
            <label htmlFor="new-shop-price" className="block text-xs font-medium text-slate-600">
              Prix par mois (DA)
            </label>
            <input
              id="new-shop-price"
              type="number"
              inputMode="numeric"
              min={0}
              step={1}
              value={monthlyPrice}
              onChange={(event) => setMonthlyPrice(event.target.value)}
              required
              className="mt-1 w-full rounded-xl border border-slate-300 bg-white px-3 py-2.5 text-base outline-none focus:border-emerald-600 focus:ring-2 focus:ring-emerald-100"
            />
          </div>
        </div>
        <p className="rounded-xl bg-slate-50 px-3 py-2 text-sm font-semibold">
          Total : {total} DA{priceNumber === 0 ? " (gratuit)" : ""}
        </p>
        <button
          type="submit"
          disabled={busy}
          className="w-full rounded-xl bg-emerald-600 px-4 py-3 text-sm font-bold text-white disabled:opacity-60"
        >
          {busy ? "Création…" : "Créer la boutique"}
        </button>
      </form>

      {error && (
        <p role="alert" className="mt-3 rounded-xl bg-red-50 px-3 py-2 text-sm text-red-700">
          {error}
        </p>
      )}

      {created && (
        <div className="mt-4 rounded-2xl bg-emerald-50 p-3">
          <p className="text-sm font-semibold text-emerald-900">
            Boutique créée : {created.shop_name}
          </p>
          <p className="mt-1 text-xs text-emerald-800">
            Envoyez ce lien au propriétaire. Le mois payé démarre à
            l’activation.
          </p>
          <div className="mt-3 space-y-2">
            <CopyLink
              label="Lien propriétaire"
              path={`/claim/${encodeURIComponent(created.invite_token)}`}
            />
            <CopyLink
              label="Lien étudiant"
              path={`/s/${encodeURIComponent(created.shop_slug)}`}
            />
          </div>
        </div>
      )}
    </section>
  );
}

function ShopCard({
  shop,
  onReload,
}: {
  shop: AdminShop;
  onReload: () => Promise<void>;
}) {
  const [months, setMonths] = useState("");
  const [monthlyPrice, setMonthlyPrice] = useState("");
  const [note, setNote] = useState("");
  const [confirm, setConfirm] = useState<{
    months: number;
    monthlyPrice: number;
    total: number;
    note: string;
    requestId: string;
  } | null>(null);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [notice, setNotice] = useState<string | null>(null);
  const [voidingId, setVoidingId] = useState<string | null>(null);
  const [voidConfirmId, setVoidConfirmId] = useState<string | null>(null);
  const [resetConfirm, setResetConfirm] = useState(false);
  const [resetting, setResetting] = useState(false);

  const renewalMonthsNumber = Number(months);
  const renewalPriceNumber = Number(monthlyPrice);
  const renewalTotal =
    /^\d+$/.test(months.trim()) &&
    renewalMonthsNumber >= 1 &&
    /^\d+$/.test(monthlyPrice.trim()) &&
    renewalPriceNumber >= 1
      ? renewalMonthsNumber * renewalPriceNumber
      : 0;

  function startConfirm(event: FormEvent) {
    event.preventDefault();
    const monthsNumber = Number(months);
    const priceNumber = Number(monthlyPrice);
    if (!/^\d+$/.test(months.trim()) || monthsNumber <= 0) {
      setError("Le nombre de mois doit être un entier positif.");
      return;
    }
    if (!/^\d+$/.test(monthlyPrice.trim()) || priceNumber <= 0) {
      setError("Le prix par mois doit être un entier positif.");
      return;
    }
    setError(null);
    setNotice(null);
    setConfirm({
      months: monthsNumber,
      monthlyPrice: priceNumber,
      total: monthsNumber * priceNumber,
      note: note.trim(),
      requestId: crypto.randomUUID(),
    });
  }

  async function recordPayment() {
    if (!confirm) return;
    setBusy(true);
    setError(null);
    setNotice(null);
    try {
      const { error: rpcError } = await createClient().rpc(
        "admin_record_payment",
        {
          p_shop_id: shop.shop_id,
          p_months: confirm.months,
          p_amount_da: confirm.total,
          p_note: confirm.note || null,
          p_request_id: confirm.requestId,
        },
      );
      if (rpcError) {
        setError(frenchError(rpcError.message));
        return;
      }
      setConfirm(null);
      setMonths("");
      setMonthlyPrice("");
      setNote("");
      setNotice("Paiement enregistré.");
      await onReload();
    } catch {
      setError(NETWORK_ERROR);
    } finally {
      setBusy(false);
    }
  }

  async function voidPayment(paymentId: string) {
    setVoidingId(paymentId);
    setError(null);
    setNotice(null);
    try {
      const { error: rpcError } = await createClient().rpc("admin_void_payment", {
        p_payment_id: paymentId,
      });
      if (rpcError) {
        setError(frenchError(rpcError.message));
        return;
      }
      setVoidConfirmId(null);
      setNotice("Paiement annulé.");
      await onReload();
    } catch {
      setError(NETWORK_ERROR);
    } finally {
      setVoidingId(null);
    }
  }

  async function resetInviteLink() {
    setResetting(true);
    setError(null);
    setNotice(null);
    try {
      const { error: rpcError } = await createClient().rpc(
        "admin_reset_invite_token",
        { p_shop_id: shop.shop_id },
      );
      if (rpcError) {
        setError(frenchError(rpcError.message));
        return;
      }
      setResetConfirm(false);
      setNotice("Nouveau lien généré.");
      await onReload();
    } catch {
      setError(NETWORK_ERROR);
    } finally {
      setResetting(false);
    }
  }

  const latestPaymentId =
    shop.payments.find((payment) => payment.voided_at === null)?.id ?? null;
  const inviteMonths = shop.invite_months ?? 1;
  const invitePrice = shop.invite_monthly_price_da ?? 0;
  const inviteTotal = inviteMonths * invitePrice;

  return (
    <section className="rounded-3xl bg-white p-4 shadow-sm">
      <div className="flex items-start justify-between gap-3">
        <div className="min-w-0">
          <h2 className="truncate text-base font-bold">{shop.shop_name}</h2>
          <p className="text-xs text-slate-500">{shop.shop_slug}</p>
          <p className="truncate text-xs text-slate-500">
            {shop.owner_email ??
              (shop.status === "pending"
                ? "Invitation par lien"
                : "Aucun propriétaire")}
          </p>
        </div>
        <span
          className={`shrink-0 rounded-full px-2.5 py-1 text-xs font-semibold ${STATUS_CLASSES[shop.status]}`}
        >
          {STATUS_LABELS[shop.status]}
        </span>
      </div>

      <dl className="mt-3 grid grid-cols-3 gap-2 text-sm">
        <div>
          <dt className="text-xs text-slate-500">Jusqu’au</dt>
          <dd className="font-medium">
            {shop.status === "pending" ? "—" : formatDate(shop.paid_until)}
          </dd>
        </div>
        <div>
          <dt className="text-xs text-slate-500">Jours restants</dt>
          <dd className="font-medium tabular-nums">
            {shop.days_left === null ? "—" : Math.max(0, shop.days_left)}
          </dd>
        </div>
        <div>
          <dt className="text-xs text-slate-500">Ce mois</dt>
          <dd className="font-medium tabular-nums">{shop.month_total_da} DA</dd>
        </div>
      </dl>

      {error && (
        <p role="alert" className="mt-3 rounded-xl bg-red-50 px-3 py-2 text-sm text-red-700">
          {error}
        </p>
      )}
      {notice && (
        <p role="status" className="mt-3 rounded-xl bg-emerald-50 px-3 py-2 text-sm text-emerald-800">
          {notice}
        </p>
      )}

      {shop.status === "pending" ? (
        <div className="mt-4 space-y-2 border-t border-slate-100 pt-3">
          <p className="text-sm font-semibold">Invitation en attente</p>
          <p className="text-sm text-slate-600">
            {inviteMonths} mois ·{" "}
            {invitePrice > 0 ? `${invitePrice} DA/mois` : "Gratuit"} · Total{" "}
            {inviteTotal} DA
          </p>
          {shop.invite_token && (
            <>
              <CopyLink
                label="Lien d’invitation"
                path={`/claim/${encodeURIComponent(shop.invite_token)}`}
              />
              {resetConfirm ? (
                <div className="flex gap-2">
                  <button
                    type="button"
                    onClick={resetInviteLink}
                    disabled={resetting}
                    className="flex-1 rounded-xl bg-red-600 px-3 py-2 text-xs font-bold text-white disabled:opacity-60"
                  >
                    {resetting ? "…" : "Confirmer le nouveau lien"}
                  </button>
                  <button
                    type="button"
                    onClick={() => setResetConfirm(false)}
                    disabled={resetting}
                    className="rounded-xl border border-slate-300 px-3 py-2 text-xs font-semibold text-slate-700 disabled:opacity-60"
                  >
                    Annuler
                  </button>
                </div>
              ) : (
                <button
                  type="button"
                  onClick={() => setResetConfirm(true)}
                  className="w-full rounded-xl border border-slate-300 px-3 py-2 text-xs font-semibold text-slate-700"
                >
                  Nouveau lien
                </button>
              )}
            </>
          )}
          <p className="text-xs text-slate-500">
            Le lien est à usage unique. Le mois payé démarre à l’activation.
          </p>
        </div>
      ) : confirm ? (
        <div className="mt-4 rounded-2xl bg-slate-100 p-3">
          <p className="text-sm font-semibold">Confirmer le paiement</p>
          <p className="mt-1 text-sm text-slate-600">
            {confirm.months} mois × {confirm.monthlyPrice} DA ={" "}
            {confirm.total} DA
            {confirm.note ? ` · ${confirm.note}` : ""}
          </p>
          <div className="mt-3 flex gap-2">
            <button
              type="button"
              onClick={recordPayment}
              disabled={busy}
              className="flex-1 rounded-xl bg-emerald-600 px-3 py-2.5 text-sm font-bold text-white disabled:opacity-60"
            >
              {busy ? "Enregistrement…" : "Confirmer"}
            </button>
            <button
              type="button"
              onClick={() => setConfirm(null)}
              disabled={busy}
              className="rounded-xl border border-slate-300 px-3 py-2.5 text-sm font-semibold text-slate-700 disabled:opacity-60"
            >
              Annuler
            </button>
          </div>
        </div>
      ) : (
        <form
          onSubmit={startConfirm}
          className="mt-4 space-y-2 border-t border-slate-100 pt-3"
        >
          <p className="text-sm font-bold">Enregistrer un paiement en espèces</p>
          <div className="grid grid-cols-2 gap-2">
            <div>
              <label
                htmlFor={`months-${shop.shop_id}`}
                className="block text-xs font-medium text-slate-600"
              >
                Mois
              </label>
              <input
                id={`months-${shop.shop_id}`}
                type="number"
                inputMode="numeric"
                min={1}
                step={1}
                value={months}
                onChange={(event) => setMonths(event.target.value)}
                required
                className="mt-1 w-full rounded-xl border border-slate-300 bg-white px-3 py-2 text-base outline-none focus:border-emerald-600 focus:ring-2 focus:ring-emerald-100"
              />
            </div>
            <div>
              <label
                htmlFor={`price-${shop.shop_id}`}
                className="block text-xs font-medium text-slate-600"
              >
                Prix par mois (DA)
              </label>
              <input
                id={`price-${shop.shop_id}`}
                type="number"
                inputMode="numeric"
                min={1}
                step={1}
                value={monthlyPrice}
                onChange={(event) => setMonthlyPrice(event.target.value)}
                required
                className="mt-1 w-full rounded-xl border border-slate-300 bg-white px-3 py-2 text-base outline-none focus:border-emerald-600 focus:ring-2 focus:ring-emerald-100"
              />
            </div>
          </div>
          <p className="text-xs font-semibold text-slate-600">
            Total : {renewalTotal} DA
          </p>
          <div>
            <label
              htmlFor={`note-${shop.shop_id}`}
              className="block text-xs font-medium text-slate-600"
            >
              Note (optionnel)
            </label>
            <input
              id={`note-${shop.shop_id}`}
              value={note}
              onChange={(event) => setNote(event.target.value)}
              maxLength={500}
              className="mt-1 w-full rounded-xl border border-slate-300 bg-white px-3 py-2 text-base outline-none focus:border-emerald-600 focus:ring-2 focus:ring-emerald-100"
            />
          </div>
          <button
            type="submit"
            className="w-full rounded-xl bg-slate-900 px-4 py-3 text-sm font-bold text-white"
          >
            Enregistrer le paiement
          </button>
        </form>
      )}

      <div className="mt-4 border-t border-slate-100 pt-3">
        <h3 className="text-xs font-bold uppercase tracking-wider text-slate-500">
          Historique
        </h3>
        {shop.payments.length === 0 ? (
          <p className="mt-2 text-sm text-slate-500">Aucun paiement.</p>
        ) : (
          <ul className="mt-2 divide-y divide-slate-100">
            {shop.payments.map((payment) => (
              <li
                key={payment.id}
                className="flex items-start justify-between gap-3 py-2.5"
              >
                <div className="min-w-0">
                  <p className="text-sm font-medium">
                    {payment.months} mois · {payment.amount_da} DA
                  </p>
                  <p className="text-xs text-slate-500">
                    {formatDate(payment.created_at)}
                    {payment.note ? ` · ${payment.note}` : ""}
                  </p>
                  <p className="text-xs text-slate-400">
                    {formatDate(payment.period_before)} →{" "}
                    {formatDate(payment.period_after)}
                  </p>
                  {payment.voided_at && (
                    <p className="mt-0.5 text-xs font-medium text-amber-600">
                      Annulé
                    </p>
                  )}
                </div>
                {payment.id === latestPaymentId &&
                  (voidConfirmId === payment.id ? (
                    <div className="flex shrink-0 flex-col gap-1.5">
                      <button
                        type="button"
                        onClick={() => voidPayment(payment.id)}
                        disabled={voidingId !== null}
                        className="rounded-lg bg-red-600 px-2.5 py-1 text-xs font-semibold text-white disabled:opacity-60"
                      >
                        {voidingId === payment.id
                          ? "…"
                          : "Confirmer l’annulation"}
                      </button>
                      <button
                        type="button"
                        onClick={() => setVoidConfirmId(null)}
                        disabled={voidingId !== null}
                        className="rounded-lg border border-slate-300 px-2.5 py-1 text-xs font-semibold text-slate-700 disabled:opacity-60"
                      >
                        Retour
                      </button>
                    </div>
                  ) : (
                    <button
                      type="button"
                      onClick={() => setVoidConfirmId(payment.id)}
                      className="shrink-0 rounded-lg border border-red-200 px-2.5 py-1 text-xs font-semibold text-red-700"
                    >
                      Annuler le paiement
                    </button>
                  ))}
              </li>
            ))}
          </ul>
        )}
      </div>
    </section>
  );
}
