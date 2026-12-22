"use client";

import { useState, type FormEvent } from "react";
import { NETWORK_ERROR, frenchError } from "@/lib/errors";
import { createClient } from "@/lib/supabase/client";
import type { StaffMember } from "./types";

export function StaffPanel({
  slug,
  initialStaff,
}: {
  slug: string;
  initialStaff: StaffMember[];
}) {
  const [staff, setStaff] = useState<StaffMember[]>(initialStaff);
  const [error, setError] = useState<string | null>(null);
  const [notice, setNotice] = useState<string | null>(null);
  const [email, setEmail] = useState("");
  const [addBusy, setAddBusy] = useState(false);
  const [busyId, setBusyId] = useState<string | null>(null);

  async function addCashier(event: FormEvent) {
    event.preventDefault();
    const cleanEmail = email.trim();
    if (!cleanEmail) {
      setError("Saisissez une adresse email.");
      return;
    }
    setAddBusy(true);
    setError(null);
    setNotice(null);
    try {
      const { data, error: addError } = await createClient().rpc("add_cashier", {
        p_shop_slug: slug,
        p_email: cleanEmail,
      });
      if (addError) {
        setError(frenchError(addError.message));
        return;
      }
      setStaff((prev) => [...prev, data as StaffMember]);
      setEmail("");
      setNotice("Caissier ajouté.");
    } catch {
      setError(NETWORK_ERROR);
    } finally {
      setAddBusy(false);
    }
  }

  async function toggleActive(member: StaffMember) {
    setBusyId(member.id);
    setError(null);
    setNotice(null);
    try {
      const { data, error: toggleError } = await createClient().rpc(
        "set_staff_active",
        { p_staff_id: member.id, p_active: !member.active },
      );
      if (toggleError) {
        setError(frenchError(toggleError.message));
        return;
      }
      const updated = data as StaffMember;
      setStaff((prev) =>
        prev.map((item) => (item.id === updated.id ? updated : item)),
      );
      setNotice(updated.active ? "Caissier réactivé." : "Caissier désactivé.");
    } catch {
      setError(NETWORK_ERROR);
    } finally {
      setBusyId(null);
    }
  }

  return (
    <div className="space-y-5">
      <section className="rounded-2xl bg-white p-4 shadow-sm">
        <h2 className="text-sm font-bold">Ajouter un caissier</h2>
        <p className="mt-1 text-xs text-slate-500">
          La personne doit d’abord s’être connectée avec Google sur la page de la
          boutique pour que son compte existe.
        </p>
        <form onSubmit={addCashier} className="mt-3 flex gap-2">
          <label htmlFor="cashier-email" className="sr-only">
            Email du caissier
          </label>
          <input
            id="cashier-email"
            type="email"
            value={email}
            onChange={(event) => setEmail(event.target.value)}
            placeholder="email@gmail.com"
            autoComplete="off"
            required
            className="min-w-0 flex-1 rounded-xl border border-slate-300 bg-white px-3 py-2.5 text-sm outline-none focus:border-emerald-600 focus:ring-2 focus:ring-emerald-100"
          />
          <button
            type="submit"
            disabled={addBusy}
            className="shrink-0 rounded-xl bg-emerald-600 px-4 py-2.5 text-sm font-bold text-white disabled:opacity-60"
          >
            {addBusy ? "…" : "Ajouter"}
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
          Équipe
        </h2>
        {staff.length === 0 ? (
          <p className="mt-2 text-sm text-slate-500">Aucun membre.</p>
        ) : (
          <ul className="mt-2 divide-y divide-slate-200 rounded-2xl bg-white">
            {staff.map((member) => (
              <li
                key={member.id}
                className="flex items-center justify-between gap-3 px-4 py-3"
              >
                <div className="min-w-0">
                  <p className="truncate text-sm font-medium">{member.email}</p>
                  <p className="text-xs text-slate-500">
                    {member.role === "owner" ? "Propriétaire" : "Caissier"} ·{" "}
                    <span className={member.active ? "text-emerald-600" : "text-slate-400"}>
                      {member.active ? "Actif" : "Désactivé"}
                    </span>
                  </p>
                </div>
                {member.role === "cashier" && (
                  <button
                    type="button"
                    onClick={() => toggleActive(member)}
                    disabled={busyId === member.id}
                    className="shrink-0 rounded-lg border border-slate-300 px-2.5 py-1.5 text-xs font-semibold text-slate-700 disabled:opacity-60"
                  >
                    {busyId === member.id
                      ? "…"
                      : member.active
                        ? "Désactiver"
                        : "Réactiver"}
                  </button>
                )}
              </li>
            ))}
          </ul>
        )}
      </section>
    </div>
  );
}
