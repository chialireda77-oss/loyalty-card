"use client";

import { useCallback, useState, type FormEvent } from "react";
import { SignOutButton } from "@/components/sign-out-button";
import { NETWORK_ERROR, frenchError, isKnownErrorCode } from "@/lib/errors";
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

function networkRetryError() {
  return `${NETWORK_ERROR} Réessayez.`;
}

function slugify(value: string) {
  return value
    .normalize("NFD")
    .replace(/[\u0300-\u036f]/g, "")
    .toLowerCase()
    .replace(/[^a-z0-9]+/g, "-")
    .replace(/^-+|-+$/g, "")
    .slice(0, 40);
}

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
  const [slug, setSlug] = useState("");
  const [slugTouched, setSlugTouched] = useState(false);
  const [ownerEmail, setOwnerEmail] = useState("");
  const [daPerPoint, setDaPerPoint] = useState("10");
  const [maxOrder, setMaxOrder] = useState("5000");
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [created, setCreated] = useState<{
    name: string;
    slug: string;
  } | null>(null);

  function onNameChange(value: string) {
    setName(value);
    if (!slugTouched) setSlug(slugify(value));
  }

  async function createShop(event: FormEvent) {
    event.preventDefault();
    const cleanName = name.trim();
    const cleanSlug = slug.trim();
    const cleanEmail = ownerEmail.trim();
    const daNumber = Number(daPerPoint);
    const maxNumber = Number(maxOrder);
    if (cleanName.length < 1 || cleanName.length > 60) {
      setError("Le nom doit contenir entre 1 et 60 caractères.");
      return;
    }
    if (!/^[a-z0-9-]{3,40}$/.test(cleanSlug)) {
      setError(frenchError("invalid_slug"));
      return;
    }
    if (!cleanEmail) {
      setError(frenchError("invalid_email"));
      return;
    }
    if (!/^\d+$/.test(daPerPoint.trim()) || daNumber <= 0) {
      setError("Le nombre de DA par point doit être un entier positif.");
      return;
    }
    if (!/^\d+$/.test(maxOrder.trim()) || maxNumber <= 0) {
      setError("Le montant maximum doit être un entier positif.");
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
          p_slug: cleanSlug,
          p_owner_email: cleanEmail,
          p_da_per_point: daNumber,
          p_max_order_da: maxNumber,
        },
      );
      if (rpcError) {
        setError(
          isKnownErrorCode(rpcError.message)
            ? frenchError(rpcError.message)
            : networkRetryError(),
        );
        return;
      }
      const result = data as { name: string; slug: string };
      setCreated({ name: result.name, slug: result.slug });
      setName("");
      setSlug("");
      setSlugTouched(false);
      setOwnerEmail("");
      setDaPerPoint("10");
      setMaxOrder("5000");
      await onCreated();
    } catch {
      setError(networkRetryError());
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
            Nom
          </label>
          <input
            id="new-shop-name"
            value={name}
            onChange={(event) => onNameChange(event.target.value)}
            maxLength={60}
            required
            placeholder="Ex. Café Central"
            className="mt-1 w-full rounded-xl border border-slate-300 bg-white px-3 py-2.5 text-base outline-none focus:border-emerald-600 focus:ring-2 focus:ring-emerald-100"
          />
        </div>
        <div>
          <label htmlFor="new-shop-slug" className="block text-xs font-medium text-slate-600">
            Identifiant (slug)
          </label>
          <input
            id="new-shop-slug"
            value={slug}
            onChange={(event) => {
              setSlug(event.target.value);
              setSlugTouched(true);
            }}
            maxLength={40}
            required
            placeholder="cafe-central"
            className="mt-1 w-full rounded-xl border border-slate-300 bg-white px-3 py-2.5 font-mono text-sm outline-none focus:border-emerald-600 focus:ring-2 focus:ring-emerald-100"
          />
          <p className="mt-1 text-xs text-slate-500">
            3 à 40 caractères : minuscules, chiffres et tirets.
          </p>
        </div>
        <div>
          <label htmlFor="new-shop-email" className="block text-xs font-medium text-slate-600">
            Email propriétaire (Gmail)
          </label>
          <input
            id="new-shop-email"
            type="email"
            value={ownerEmail}
            onChange={(event) => setOwnerEmail(event.target.value)}
            required
            placeholder="nom@gmail.com"
            className="mt-1 w-full rounded-xl border border-slate-300 bg-white px-3 py-2.5 text-base outline-none focus:border-emerald-600 focus:ring-2 focus:ring-emerald-100"
          />
        </div>
        <div className="grid grid-cols-2 gap-2">
          <div>
            <label htmlFor="new-shop-da" className="block text-xs font-medium text-slate-600">
              DA par point
            </label>
            <input
              id="new-shop-da"
              type="number"
              inputMode="numeric"
              min={1}
              step={1}
              value={daPerPoint}
              onChange={(event) => setDaPerPoint(event.target.value)}
              required
              className="mt-1 w-full rounded-xl border border-slate-300 bg-white px-3 py-2.5 text-base outline-none focus:border-emerald-600 focus:ring-2 focus:ring-emerald-100"
            />
          </div>
          <div>
            <label htmlFor="new-shop-max" className="block text-xs font-medium text-slate-600">
              Montant max (DA)
            </label>
            <input
              id="new-shop-max"
              type="number"
              inputMode="numeric"
              min={1}
              step={1}
              value={maxOrder}
              onChange={(event) => setMaxOrder(event.target.value)}
              required
              className="mt-1 w-full rounded-xl border border-slate-300 bg-white px-3 py-2.5 text-base outline-none focus:border-emerald-600 focus:ring-2 focus:ring-emerald-100"
            />
          </div>
        </div>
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
            Boutique créée : {created.name}
          </p>
          <p className="mt-1 text-xs text-emerald-800">
            Le mois gratuit démarre à la première connexion du propriétaire.
          </p>
          <div className="mt-3 space-y-2">
            <CopyLink
              label="Lien propriétaire"
              path={`/staff/${encodeURIComponent(created.slug)}`}
            />
            <CopyLink
              label="Lien étudiant"
              path={`/s/${encodeURIComponent(created.slug)}`}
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
  const [amount, setAmount] = useState("");
  const [note, setNote] = useState("");
  const [confirm, setConfirm] = useState<{
    months: number;
    amount: number;
    note: string;
    requestId: string;
  } | null>(null);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [notice, setNotice] = useState<string | null>(null);
  const [voidingId, setVoidingId] = useState<string | null>(null);
  const [voidConfirmId, setVoidConfirmId] = useState<string | null>(null);

  function startConfirm(event: FormEvent) {
    event.preventDefault();
    const monthsNumber = Number(months);
    const amountNumber = Number(amount);
    if (!/^\d+$/.test(months.trim()) || monthsNumber <= 0) {
      setError("Le nombre de mois doit être un entier positif.");
      return;
    }
    if (!/^\d+$/.test(amount.trim()) || amountNumber <= 0) {
      setError("Le montant doit être un entier positif.");
      return;
    }
    setError(null);
    setNotice(null);
    setConfirm({
      months: monthsNumber,
      amount: amountNumber,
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
          p_amount_da: confirm.amount,
          p_note: confirm.note || null,
          p_request_id: confirm.requestId,
        },
      );
      if (rpcError) {
        setError(
          isKnownErrorCode(rpcError.message)
            ? frenchError(rpcError.message)
            : networkRetryError(),
        );
        return;
      }
      setConfirm(null);
      setMonths("");
      setAmount("");
      setNote("");
      setNotice("Paiement enregistré.");
      await onReload();
    } catch {
      setError(networkRetryError());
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
        setError(
          isKnownErrorCode(rpcError.message)
            ? frenchError(rpcError.message)
            : networkRetryError(),
        );
        return;
      }
      setVoidConfirmId(null);
      setNotice("Paiement annulé.");
      await onReload();
    } catch {
      setError(networkRetryError());
    } finally {
      setVoidingId(null);
    }
  }

  const latestPaymentId =
    shop.payments.find((payment) => payment.voided_at === null)?.id ?? null;

  return (
    <section className="rounded-3xl bg-white p-4 shadow-sm">
      <div className="flex items-start justify-between gap-3">
        <div className="min-w-0">
          <h2 className="truncate text-base font-bold">{shop.shop_name}</h2>
          <p className="text-xs text-slate-500">{shop.shop_slug}</p>
          <p className="truncate text-xs text-slate-500">
            {shop.owner_email ?? "Aucun propriétaire"}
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
        <div className="mt-4 rounded-2xl bg-slate-100 p-3 text-sm text-slate-600">
          En attente de la première connexion du propriétaire invité.
        </div>
      ) : confirm ? (
        <div className="mt-4 rounded-2xl bg-slate-100 p-3">
          <p className="text-sm font-semibold">Confirmer le paiement</p>
          <p className="mt-1 text-sm text-slate-600">
            {confirm.months} mois · {confirm.amount} DA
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
                htmlFor={`amount-${shop.shop_id}`}
                className="block text-xs font-medium text-slate-600"
              >
                Montant (DA)
              </label>
              <input
                id={`amount-${shop.shop_id}`}
                type="number"
                inputMode="numeric"
                min={1}
                step={1}
                value={amount}
                onChange={(event) => setAmount(event.target.value)}
                required
                className="mt-1 w-full rounded-xl border border-slate-300 bg-white px-3 py-2 text-base outline-none focus:border-emerald-600 focus:ring-2 focus:ring-emerald-100"
              />
            </div>
          </div>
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
