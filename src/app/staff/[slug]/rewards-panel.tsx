"use client";

import { useState, type FormEvent } from "react";
import { NETWORK_ERROR } from "@/lib/errors";
import { createClient } from "@/lib/supabase/client";
import type { Reward } from "./types";

const SAVE_ERROR =
  "L’enregistrement a échoué. Vérifiez les champs et réessayez.";

export function RewardsPanel({
  shopId,
  initialRewards,
}: {
  shopId: string;
  initialRewards: Reward[];
}) {
  const [rewards, setRewards] = useState<Reward[]>(initialRewards);
  const [busy, setBusy] = useState(false);
  const [error, setError] = useState<string | null>(null);
  const [notice, setNotice] = useState<string | null>(null);
  const [name, setName] = useState("");
  const [cost, setCost] = useState("");
  const [editing, setEditing] = useState<{
    id: string;
    name: string;
    cost: string;
  } | null>(null);

  async function addReward(event: FormEvent) {
    event.preventDefault();
    const cleanName = name.trim();
    const costNumber = Number(cost);
    if (cleanName.length < 1 || cleanName.length > 60) {
      setError("Le nom doit contenir entre 1 et 60 caractères.");
      return;
    }
    if (!/^\d+$/.test(cost.trim()) || costNumber <= 0) {
      setError("Le coût doit être un nombre entier positif.");
      return;
    }
    setBusy(true);
    setError(null);
    setNotice(null);
    try {
      const { data, error: insertError } = await createClient()
        .from("rewards")
        .insert({
          shop_id: shopId,
          name: cleanName,
          cost: costNumber,
          active: true,
        })
        .select("id, shop_id, name, cost, active, created_at")
        .single();
      if (insertError) {
        setError(SAVE_ERROR);
        return;
      }
      setRewards((prev) => [...prev, data as Reward]);
      setName("");
      setCost("");
      setNotice("Récompense ajoutée.");
    } catch {
      setError(NETWORK_ERROR);
    } finally {
      setBusy(false);
    }
  }

  async function toggleReward(reward: Reward) {
    setBusy(true);
    setError(null);
    setNotice(null);
    try {
      const { data, error: updateError } = await createClient()
        .from("rewards")
        .update({ active: !reward.active })
        .eq("id", reward.id)
        .eq("shop_id", shopId)
        .select("id, shop_id, name, cost, active, created_at")
        .single();
      if (updateError) {
        setError(SAVE_ERROR);
        return;
      }
      const updated = data as Reward;
      setRewards((prev) =>
        prev.map((item) => (item.id === updated.id ? updated : item)),
      );
      setNotice(updated.active ? "Récompense activée." : "Récompense désactivée.");
    } catch {
      setError(NETWORK_ERROR);
    } finally {
      setBusy(false);
    }
  }

  async function saveEdit(event: FormEvent) {
    event.preventDefault();
    if (!editing) return;
    const cleanName = editing.name.trim();
    const costNumber = Number(editing.cost);
    if (cleanName.length < 1 || cleanName.length > 60) {
      setError("Le nom doit contenir entre 1 et 60 caractères.");
      return;
    }
    if (!/^\d+$/.test(editing.cost.trim()) || costNumber <= 0) {
      setError("Le coût doit être un nombre entier positif.");
      return;
    }
    setBusy(true);
    setError(null);
    setNotice(null);
    try {
      const { data, error: updateError } = await createClient()
        .from("rewards")
        .update({ name: cleanName, cost: costNumber })
        .eq("id", editing.id)
        .eq("shop_id", shopId)
        .select("id, shop_id, name, cost, active, created_at")
        .single();
      if (updateError) {
        setError(SAVE_ERROR);
        return;
      }
      const updated = data as Reward;
      setRewards((prev) =>
        prev.map((item) => (item.id === updated.id ? updated : item)),
      );
      setEditing(null);
      setNotice("Récompense modifiée.");
    } catch {
      setError(NETWORK_ERROR);
    } finally {
      setBusy(false);
    }
  }

  return (
    <div className="space-y-5">
      <section className="rounded-2xl bg-white p-4 shadow-sm">
        <h2 className="text-sm font-bold">Ajouter une récompense</h2>
        <form onSubmit={addReward} className="mt-3 space-y-3">
          <div>
            <label htmlFor="reward-name" className="block text-xs font-medium text-slate-600">
              Nom
            </label>
            <input
              id="reward-name"
              value={name}
              onChange={(event) => setName(event.target.value)}
              maxLength={60}
              required
              placeholder="Ex. Café offert"
              className="mt-1 w-full rounded-xl border border-slate-300 bg-white px-3 py-2.5 text-base outline-none focus:border-emerald-600 focus:ring-2 focus:ring-emerald-100"
            />
          </div>
          <div>
            <label htmlFor="reward-cost" className="block text-xs font-medium text-slate-600">
              Coût en points
            </label>
            <input
              id="reward-cost"
              type="number"
              inputMode="numeric"
              min={1}
              step={1}
              value={cost}
              onChange={(event) => setCost(event.target.value)}
              required
              placeholder="Ex. 50"
              className="mt-1 w-full rounded-xl border border-slate-300 bg-white px-3 py-2.5 text-base outline-none focus:border-emerald-600 focus:ring-2 focus:ring-emerald-100"
            />
          </div>
          <button
            type="submit"
            disabled={busy}
            className="w-full rounded-xl bg-emerald-600 px-4 py-3 text-sm font-bold text-white disabled:opacity-60"
          >
            {busy ? "Enregistrement…" : "Ajouter la récompense"}
          </button>
        </form>
      </section>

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
          Récompenses de la boutique
        </h2>
        {rewards.length === 0 ? (
          <p className="mt-2 text-sm text-slate-500">
            Aucune récompense pour le moment.
          </p>
        ) : (
          <ul className="mt-2 space-y-2">
            {rewards.map((reward) => (
              <li key={reward.id} className="rounded-2xl bg-white p-3 shadow-sm">
                {editing?.id === reward.id ? (
                  <form onSubmit={saveEdit} className="space-y-2">
                    <input
                      aria-label="Nom de la récompense"
                      value={editing.name}
                      onChange={(event) =>
                        setEditing({ ...editing, name: event.target.value })
                      }
                      maxLength={60}
                      className="w-full rounded-xl border border-slate-300 px-3 py-2 text-sm outline-none focus:border-emerald-600"
                    />
                    <input
                      aria-label="Coût en points"
                      type="number"
                      inputMode="numeric"
                      min={1}
                      step={1}
                      value={editing.cost}
                      onChange={(event) =>
                        setEditing({ ...editing, cost: event.target.value })
                      }
                      className="w-full rounded-xl border border-slate-300 px-3 py-2 text-sm outline-none focus:border-emerald-600"
                    />
                    <div className="flex gap-2">
                      <button
                        type="submit"
                        disabled={busy}
                        className="flex-1 rounded-xl bg-emerald-600 px-3 py-2 text-sm font-bold text-white disabled:opacity-60"
                      >
                        Enregistrer
                      </button>
                      <button
                        type="button"
                        onClick={() => setEditing(null)}
                        className="rounded-xl border border-slate-300 px-3 py-2 text-sm font-semibold text-slate-700"
                      >
                        Annuler
                      </button>
                    </div>
                  </form>
                ) : (
                  <div className="flex items-center justify-between gap-3">
                    <div className="min-w-0">
                      <p className="truncate text-sm font-semibold">{reward.name}</p>
                      <p className="text-xs text-slate-500">
                        {reward.cost} pts ·{" "}
                        <span className={reward.active ? "text-emerald-600" : "text-slate-400"}>
                          {reward.active ? "Active" : "Inactive"}
                        </span>
                      </p>
                    </div>
                    <div className="flex shrink-0 gap-1.5">
                      <button
                        type="button"
                        onClick={() =>
                          setEditing({
                            id: reward.id,
                            name: reward.name,
                            cost: String(reward.cost),
                          })
                        }
                        className="rounded-lg border border-slate-300 px-2.5 py-1.5 text-xs font-semibold text-slate-700"
                      >
                        Modifier
                      </button>
                      <button
                        type="button"
                        onClick={() => toggleReward(reward)}
                        disabled={busy}
                        className="rounded-lg border border-slate-300 px-2.5 py-1.5 text-xs font-semibold text-slate-700 disabled:opacity-60"
                      >
                        {reward.active ? "Désactiver" : "Activer"}
                      </button>
                    </div>
                  </div>
                )}
              </li>
            ))}
          </ul>
        )}
      </section>
    </div>
  );
}
