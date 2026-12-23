import type { Metadata } from "next";
import { headers } from "next/headers";
import Link from "next/link";
import { connection } from "next/server";
import { Suspense } from "react";
import { InAppBrowserNotice } from "@/components/in-app-browser-notice";
import { GoogleSignInButton } from "@/components/google-sign-in";
import { InstallPrompt } from "@/components/install-prompt";
import { frenchError } from "@/lib/errors";
import { isInAppBrowser } from "@/lib/in-app-browser";
import { createClient } from "@/lib/supabase/server";
import { CardScreen } from "./card-screen";
import { NameForm } from "./forms";
import type { CardData } from "./types";

type Props = {
  params: Promise<{ slug: string }>;
  searchParams: Promise<{ [key: string]: string | string[] | undefined }>;
};

export async function generateMetadata({
  params,
}: Pick<Props, "params">): Promise<Metadata> {
  const { slug } = await params;
  return {
    title: "Ma carte de fidélité",
    manifest: `/s/${encodeURIComponent(slug)}/manifest.webmanifest`,
  };
}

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
        <StudentScreen params={params} searchParams={searchParams} />
      </Suspense>
      <InstallPrompt className="bottom-4" />
    </main>
  );
}

async function StudentScreen({ params, searchParams }: Props) {
  await connection();
  const { slug } = await params;
  const query = await searchParams;
  const userAgent = (await headers()).get("user-agent") ?? "";

  const supabase = await createClient();
  const { data: shopData, error: shopError } = await supabase.rpc("get_shop", {
    p_shop_slug: slug,
  });

  if (shopError) {
    if (shopError.message.trim() === "shop_not_found") {
      return <ShopNotFound />;
    }
    return <ErrorScreen slug={slug} message={frenchError(shopError.message)} />;
  }
  if (!shopData) {
    return <ErrorScreen slug={slug} message="Une erreur est survenue. Réessayez." />;
  }

  const shopName = (shopData as { name: string }).name;

  if (isInAppBrowser(userAgent)) {
    return <InAppBrowserNotice shopName={shopName} />;
  }

  const { data: userData } = await supabase.auth.getUser();
  if (!userData.user) {
    return (
      <SignedOut
        slug={slug}
        shopName={shopName}
        authError={Boolean(query.auth_error)}
      />
    );
  }

  const { data: cardData, error: cardError } = await supabase.rpc(
    "get_my_card",
    { p_shop_slug: slug },
  );

  if (cardError) {
    if (cardError.message.trim() === "card_not_found") {
      const metadata = userData.user.user_metadata as
        | Record<string, unknown>
        | undefined;
      const fullName =
        typeof metadata?.full_name === "string"
          ? metadata.full_name.trim()
          : "";
      const shortName =
        typeof metadata?.name === "string" ? metadata.name.trim() : "";
      const emailName = (userData.user.email ?? "").split("@")[0]?.trim() ?? "";
      const initialName = (fullName || shortName || emailName).slice(0, 60);
      return (
        <NameForm
          slug={slug}
          shopName={shopName}
          initialName={initialName}
        />
      );
    }
    if (cardError.message.trim() === "not_authorized") {
      return <SignedOut slug={slug} shopName={shopName} authError={false} />;
    }
    return <ErrorScreen slug={slug} message={frenchError(cardError.message)} />;
  }
  if (!cardData) {
    return <ErrorScreen slug={slug} message="Une erreur est survenue. Réessayez." />;
  }

  return <CardScreen slug={slug} initialCard={cardData as CardData} />;
}

function ShopNotFound() {
  return (
    <div className="mx-auto flex min-h-dvh w-full max-w-md flex-col justify-center px-5 py-10 text-center">
      <h1 className="text-2xl font-bold">Boutique introuvable</h1>
      <p className="mt-3 text-slate-600">
        Ce lien ne correspond à aucune boutique. Vérifiez l’adresse ou demandez
        au commerçant un nouveau lien.
      </p>
    </div>
  );
}

function ErrorScreen({ slug, message }: { slug: string; message: string }) {
  return (
    <div className="mx-auto flex min-h-dvh w-full max-w-md flex-col justify-center px-5 py-10 text-center">
      <h1 className="text-2xl font-bold">Une erreur est survenue</h1>
      <p className="mt-3 text-slate-600">{message}</p>
      <Link
        href={`/s/${encodeURIComponent(slug)}`}
        className="mx-auto mt-6 rounded-2xl bg-slate-900 px-5 py-3 text-sm font-semibold text-white"
      >
        Réessayer
      </Link>
    </div>
  );
}

function SignedOut({
  slug,
  shopName,
  authError,
}: {
  slug: string;
  shopName: string;
  authError: boolean;
}) {
  return (
    <div className="mx-auto flex min-h-dvh w-full max-w-md flex-col justify-center px-5 py-10">
      <p className="text-xs font-semibold uppercase tracking-wider text-slate-500">
        Carte de fidélité
      </p>
      <h1 className="mt-1 text-3xl font-bold">{shopName}</h1>
      <p className="mt-3 text-slate-600">
        Connectez-vous pour accéder à votre carte et cumuler des points.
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
        <GoogleSignInButton next={`/s/${encodeURIComponent(slug)}`} />
      </div>
    </div>
  );
}
