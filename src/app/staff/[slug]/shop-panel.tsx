"use client";

import Link from "next/link";
import { useState, type FormEvent } from "react";
import { NETWORK_ERROR } from "@/lib/errors";
import { createClient } from "@/lib/supabase/client";
import type { Shop } from "./types";

const SAVE_ERROR =
  "L’enregistrement a échoué. Vérifiez les valeurs et réessayez.";

export function ConversionPanel({
  shop,
  onSaved,
}: {
  shop: Shop;
  onSaved: (shop: Shop) => void;
}) {
  const [daPerPoint, setDaPerPoint] = useState(String(shop.da_per_point));
  const [exampleAmount, setExampleAmount] = useState("");
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [notice, setNotice] = useState<string | null>(null);

  const daNumber = Number(daPerPoint);
  const daValid = /^\d+$/.test(daPerPoint.trim()) && daNumber > 0;
  const daRule = daValid ? String(daNumber) : "X";
  const exampleNumber = /^\d+$/.test(exampleAmount.trim())
    ? Number(exampleAmount)
    : null;
  const examplePoints =
    daValid && exampleNumber !== null
      ? Math.floor(exampleNumber / daNumber)
      : null;

  async function save(event: FormEvent) {
    event.preventDefault();
    if (!daValid) {
      setError("Entrez un nombre de DA valide.");
      return;
    }
    setBusy(true);
    setError(null);
    setNotice(null);
    try {
      const { data, error: updateError } = await createClient()
        .from("shops")
        .update({ da_per_point: daNumber })
        .eq("id", shop.id)
        .select(
          "id, name, slug, da_per_point, max_order_da, min_earn_interval_minutes, created_at",
        )
        .single();
      if (updateError) {
        setError(SAVE_ERROR);
        return;
      }
      const updated = data as Shop;
      onSaved(updated);
      setDaPerPoint(String(updated.da_per_point));
      setNotice("Conversion enregistrée.");
    } catch {
      setError(NETWORK_ERROR);
    } finally {
      setBusy(false);
    }
  }

  return (
    <section className="rounded-2xl bg-white p-4 shadow-sm">
      <h2 className="text-base font-bold">Conversion en points</h2>
      <p className="mt-1 text-sm text-slate-500">
        {daRule} DA = 1 point
      </p>
      <form onSubmit={save} className="mt-3 space-y-3">
        <div>
          <label htmlFor="da-per-point" className="block text-sm font-medium text-slate-700">
            DA par point
          </label>
          <input
            id="da-per-point"
            type="number"
            inputMode="numeric"
            min={1}
            step={1}
            value={daPerPoint}
            onChange={(event) => setDaPerPoint(event.target.value)}
            required
            className="mt-1 w-full rounded-xl border border-slate-300 bg-white px-3 py-3 text-base outline-none focus:border-emerald-600 focus:ring-2 focus:ring-emerald-100"
          />
        </div>
        <div>
          <label htmlFor="example-amount" className="block text-sm font-medium text-slate-700">
            Exemple de commande (DA)
          </label>
          <input
            id="example-amount"
            type="number"
            inputMode="numeric"
            min={0}
            step={1}
            value={exampleAmount}
            onChange={(event) => setExampleAmount(event.target.value)}
            placeholder="Ex. 2500"
            className="mt-1 w-full rounded-xl border border-slate-300 bg-white px-3 py-3 text-base outline-none focus:border-emerald-600 focus:ring-2 focus:ring-emerald-100"
          />
          <p className="mt-1 text-base font-semibold text-emerald-700">
            {examplePoints === null
              ? "Entrez un montant pour voir les points."
              : `= ${examplePoints} ${examplePoints > 1 ? "points" : "point"}`}
          </p>
        </div>
        <button
          type="submit"
          disabled={busy}
          className="w-full rounded-xl bg-emerald-600 px-4 py-3.5 text-base font-bold text-white disabled:opacity-60"
        >
          {busy ? "Enregistrement…" : "Enregistrer la conversion"}
        </button>
      </form>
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
    </section>
  );
}

export function ShopPanel({
  shop,
  onSaved,
}: {
  shop: Shop;
  onSaved: (shop: Shop) => void;
}) {
  const [name, setName] = useState(shop.name);
  const [maxOrder, setMaxOrder] = useState(String(shop.max_order_da));
  const [interval, setIntervalMinutes] = useState(
    String(shop.min_earn_interval_minutes),
  );
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [notice, setNotice] = useState<string | null>(null);

  async function save(event: FormEvent) {
    event.preventDefault();
    const cleanName = name.trim();
    const maxNumber = Number(maxOrder);
    const intervalNumber = Number(interval);
    if (cleanName.length < 1 || cleanName.length > 60) {
      setError("Le nom doit contenir entre 1 et 60 caractères.");
      return;
    }
    if (!/^\d+$/.test(maxOrder.trim()) || maxNumber <= 0) {
      setError("Le montant maximum doit être un entier positif.");
      return;
    }
    if (!/^\d+$/.test(interval.trim()) || intervalNumber < 0) {
      setError("Le délai doit être un entier positif ou zéro.");
      return;
    }
    setBusy(true);
    setError(null);
    setNotice(null);
    try {
      const { data, error: updateError } = await createClient()
        .from("shops")
        .update({
          name: cleanName,
          max_order_da: maxNumber,
          min_earn_interval_minutes: intervalNumber,
        })
        .eq("id", shop.id)
        .select(
          "id, name, slug, da_per_point, max_order_da, min_earn_interval_minutes, created_at",
        )
        .single();
      if (updateError) {
        setError(SAVE_ERROR);
        return;
      }
      const updated = data as Shop;
      onSaved(updated);
      setName(updated.name);
      setMaxOrder(String(updated.max_order_da));
      setIntervalMinutes(String(updated.min_earn_interval_minutes));
      setNotice("Paramètres enregistrés.");
    } catch {
      setError(NETWORK_ERROR);
    } finally {
      setBusy(false);
    }
  }

  return (
    <div className="space-y-4">
      <form onSubmit={save} className="space-y-3">
        <div>
          <label htmlFor="shop-name" className="block text-xs font-medium text-slate-600">
            Nom de la boutique
          </label>
          <input
            id="shop-name"
            value={name}
            onChange={(event) => setName(event.target.value)}
            maxLength={60}
            required
            className="mt-1 w-full rounded-xl border border-slate-300 bg-white px-3 py-2.5 text-base outline-none focus:border-emerald-600 focus:ring-2 focus:ring-emerald-100"
          />
        </div>
        <div>
          <label htmlFor="max-order" className="block text-xs font-medium text-slate-600">
            Montant maximum par achat (DA)
          </label>
          <input
            id="max-order"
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
        <div>
          <label htmlFor="min-interval" className="block text-xs font-medium text-slate-600">
            Délai minimum entre deux achats (minutes)
          </label>
          <input
            id="min-interval"
            type="number"
            inputMode="numeric"
            min={0}
            step={1}
            value={interval}
            onChange={(event) => setIntervalMinutes(event.target.value)}
            required
            className="mt-1 w-full rounded-xl border border-slate-300 bg-white px-3 py-2.5 text-base outline-none focus:border-emerald-600 focus:ring-2 focus:ring-emerald-100"
          />
          <p className="mt-1 text-xs text-slate-500">
            0 = pas de délai.
          </p>
        </div>
        <button
          type="submit"
          disabled={busy}
          className="w-full rounded-xl bg-slate-900 px-4 py-3 text-sm font-bold text-white disabled:opacity-60"
        >
          {busy ? "Enregistrement…" : "Enregistrer"}
        </button>
      </form>

      {error && (
        <p role="alert" className="rounded-xl bg-red-50 px-3 py-2 text-sm text-red-700">
          {error}
        </p>
      )}
      {notice && (
        <p role="status" className="rounded-xl bg-emerald-50 px-3 py-2 text-sm text-emerald-800">
          {notice}
        </p>
      )}

      <section>
        <h2 className="text-xs font-bold uppercase tracking-wider text-slate-500">
          Liens de la boutique
        </h2>
        <dl className="mt-2 space-y-2 text-sm">
          <div className="flex items-center justify-between gap-3">
            <dt className="text-slate-500">Identifiant</dt>
            <dd className="font-mono text-xs">{shop.slug}</dd>
          </div>
          <div className="flex items-center justify-between gap-3">
            <dt className="text-slate-500">Page étudiante</dt>
            <dd>
              <Link
                href={`/s/${encodeURIComponent(shop.slug)}`}
                className="font-semibold text-emerald-700 underline underline-offset-2"
              >
                /s/{shop.slug}
              </Link>
            </dd>
          </div>
          <div className="flex items-center justify-between gap-3">
            <dt className="text-slate-500">Espace équipe</dt>
            <dd>
              <Link
                href={`/staff/${encodeURIComponent(shop.slug)}`}
                className="font-semibold text-emerald-700 underline underline-offset-2"
              >
                /staff/{shop.slug}
              </Link>
            </dd>
          </div>
        </dl>
      </section>
    </div>
  );
}
