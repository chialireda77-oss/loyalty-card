import Link from "next/link";
import { connection } from "next/server";
import { Suspense } from "react";
import { GoogleSignInButton } from "@/components/google-sign-in";
import { SignOutButton } from "@/components/sign-out-button";
import { frenchError } from "@/lib/errors";
import { createClient } from "@/lib/supabase/server";
import { AdminScreen } from "./admin-screen";
import type { AdminShop } from "./types";

type Props = {
  searchParams: Promise<{ [key: string]: string | string[] | undefined }>;
};

export default function Page({ searchParams }: Props) {
  return (
    <main className="min-h-dvh bg-slate-50 text-slate-900">
      <Suspense
        fallback={
          <div className="flex min-h-dvh items-center justify-center px-5 text-sm text-slate-500">
            Chargement…
          </div>
        }
      >
        <AdminGate searchParams={searchParams} />
      </Suspense>
    </main>
  );
}

async function AdminGate({ searchParams }: Props) {
  await connection();
  const query = await searchParams;

  const supabase = await createClient();
  const { data: userData } = await supabase.auth.getUser();
  if (!userData.user) {
    return <SignedOut authError={Boolean(query.auth_error)} />;
  }

  const [shopsResult, totalResult] = await Promise.all([
    supabase.rpc("admin_list_shops"),
    supabase.rpc("admin_month_total"),
  ]);

  if (shopsResult.error) {
    if (shopsResult.error.message.trim() === "not_authorized") {
      return <NotFound />;
    }
    return <ErrorScreen message={frenchError(shopsResult.error.message)} />;
  }
  if (totalResult.error) {
    return <ErrorScreen message={frenchError(totalResult.error.message)} />;
  }

  const shops = (Array.isArray(shopsResult.data)
    ? shopsResult.data
    : []) as AdminShop[];
  const totalData = totalResult.data as {
    month_total_da?: number;
  } | null;
  const initialMonthTotal = Number(totalData?.month_total_da ?? 0);
  return (
    <AdminScreen
      initialShops={shops}
      initialMonthTotal={initialMonthTotal}
    />
  );
}

function SignedOut({ authError }: { authError: boolean }) {
  return (
    <div className="mx-auto flex min-h-dvh w-full max-w-md flex-col justify-center px-5 py-10">
      <p className="text-xs font-semibold uppercase tracking-wider text-slate-500">
        Plateforme
      </p>
      <h1 className="mt-1 text-3xl font-bold">Administration</h1>
      <p className="mt-3 text-slate-600">
        Connectez-vous avec votre compte Google administrateur.
      </p>
      {authError && (
        <p
          role="alert"
          className="mt-4 rounded-xl bg-red-50 px-3 py-2 text-sm text-red-700"
        >
          La connexion a échoué. Réessayez.
        </p>
      )}
      <div className="mt-6">
        <GoogleSignInButton next="/admin" />
      </div>
      <Link
        href="/"
        className="mt-4 text-center text-sm font-semibold text-slate-600 underline-offset-2 hover:underline"
      >
        Retour à l’accueil
      </Link>
    </div>
  );
}

function NotFound() {
  return (
    <div className="mx-auto flex min-h-dvh w-full max-w-md flex-col justify-center px-5 py-10 text-center">
      <h1 className="text-2xl font-bold">Page introuvable</h1>
      <p className="mt-3 text-slate-600">Cette page n’existe pas.</p>
      <div className="mt-6 flex justify-center">
        <SignOutButton className="rounded-2xl border border-slate-300 bg-white px-5 py-3 text-sm font-semibold text-slate-900 shadow-sm disabled:opacity-60">
          Changer de compte
        </SignOutButton>
      </div>
      <Link
        href="/"
        className="mt-4 text-sm font-semibold text-slate-600 underline-offset-2 hover:underline"
      >
        Retour à l’accueil
      </Link>
    </div>
  );
}

function ErrorScreen({ message }: { message: string }) {
  return (
    <div className="mx-auto flex min-h-dvh w-full max-w-md flex-col justify-center px-5 py-10 text-center">
      <h1 className="text-2xl font-bold">Une erreur est survenue</h1>
      <p className="mt-3 text-slate-600">{message}</p>
      <Link
        href="/admin"
        className="mx-auto mt-6 rounded-2xl bg-slate-900 px-5 py-3 text-sm font-semibold text-white"
      >
        Réessayer
      </Link>
    </div>
  );
}
