import Link from "next/link";
import { headers } from "next/headers";
import { connection } from "next/server";
import { Suspense } from "react";
import { GoogleSignInButton } from "@/components/google-sign-in";
import { InAppBrowserNotice } from "@/components/in-app-browser-notice";
import { SignOutButton } from "@/components/sign-out-button";
import { frenchError } from "@/lib/errors";
import { isInAppBrowser } from "@/lib/in-app-browser";
import { createClient } from "@/lib/supabase/server";
import { ClaimScreen } from "./claim-screen";

type Props = {
  params: Promise<{ token: string }>;
  searchParams: Promise<{ [key: string]: string | string[] | undefined }>;
};

type ClaimInvite = {
  shop_name: string;
  shop_slug: string;
  months: number;
  monthly_price_da: number;
};

export default function Page({ params, searchParams }: Props) {
  return (
    <main className="min-h-dvh bg-slate-50 text-slate-900">
      <Suspense
        fallback={
          <div className="flex min-h-dvh items-center justify-center px-5 text-sm text-slate-500">
            Chargement…
          </div>
        }
      >
        <ClaimGate params={params} searchParams={searchParams} />
      </Suspense>
    </main>
  );
}

async function ClaimGate({ params, searchParams }: Props) {
  await connection();
  const { token } = await params;
  const query = await searchParams;
  const userAgent = (await headers()).get("user-agent") ?? "";

  if (isInAppBrowser(userAgent)) {
    return <InAppBrowserNotice shopName="Invitation propriétaire" />;
  }

  const supabase = await createClient();
  const { data: userData } = await supabase.auth.getUser();
  if (!userData.user) {
    return (
      <SignedOut
        token={token}
        authError={Boolean(query.auth_error)}
      />
    );
  }

  const { data, error } = await supabase.rpc("get_claim_invite", {
    p_token: token,
  });
  if (error) {
    if (error.message.trim() === "invalid_link") {
      return <InvalidLink />;
    }
    return <ErrorScreen message={frenchError(error.message)} />;
  }
  if (!data) {
    return <InvalidLink />;
  }

  return (
    <ClaimScreen
      token={token}
      invite={data as ClaimInvite}
      email={userData.user.email ?? ""}
    />
  );
}

function SignedOut({ token, authError }: { token: string; authError: boolean }) {
  return (
    <div className="mx-auto flex min-h-dvh w-full max-w-md flex-col justify-center px-5 py-10">
      <p className="text-xs font-semibold uppercase tracking-wider text-slate-500">
        Invitation propriétaire
      </p>
      <h1 className="mt-1 text-3xl font-bold">Activer ma boutique</h1>
      <p className="mt-3 text-slate-600">
        Connectez-vous avec votre compte Google pour activer votre boutique.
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
        <GoogleSignInButton next={`/claim/${encodeURIComponent(token)}`} />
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

function InvalidLink() {
  return (
    <div className="mx-auto flex min-h-dvh w-full max-w-md flex-col justify-center px-5 py-10 text-center">
      <h1 className="text-2xl font-bold">Lien invalide</h1>
      <p className="mt-3 text-slate-600">
        Ce lien d’invitation n’est pas valide ou a déjà été utilisé.
      </p>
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
        href="/"
        className="mx-auto mt-6 rounded-2xl bg-slate-900 px-5 py-3 text-sm font-semibold text-white"
      >
        Retour à l’accueil
      </Link>
    </div>
  );
}
