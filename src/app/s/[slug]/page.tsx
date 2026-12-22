import { headers } from "next/headers";
import Link from "next/link";
import { connection } from "next/server";
import { Suspense } from "react";
import { createClient } from "@/lib/supabase/server";
import { CardScreen } from "./card-screen";
import { frenchError } from "./errors";
import { GoogleSignInButton, NameForm } from "./forms";
import type { CardData } from "./types";

type Props = {
  params: Promise<{ slug: string }>;
  searchParams: Promise<{ [key: string]: string | string[] | undefined }>;
};

const IN_APP_BROWSER =
  /Instagram|FBAN|FBAV|FB_IAB|FBIOS|Messenger|musical_ly|TikTok|Bytedance|trill/i;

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

  if (IN_APP_BROWSER.test(userAgent)) {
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
      return <NameForm slug={slug} shopName={shopName} />;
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

function InAppBrowserNotice({ shopName }: { shopName: string }) {
  return (
    <div className="mx-auto flex min-h-dvh w-full max-w-md flex-col justify-center px-5 py-10">
      <p className="text-xs font-semibold uppercase tracking-wider text-slate-500">
        {shopName}
      </p>
      <h1 className="mt-2 text-2xl font-bold">
        Ouvrez ce lien dans Chrome ou Safari
      </h1>
      <p className="mt-3 text-slate-600">
        Vous êtes dans le navigateur intégré à Instagram, Facebook ou TikTok.
        Pour utiliser votre carte de fidélité, ouvrez ce lien dans votre
        navigateur.
      </p>
      <ul className="mt-4 space-y-2 text-sm text-slate-700">
        <li className="rounded-xl bg-white p-3">
          <strong>iPhone :</strong> appuyez sur ⋯ puis « Ouvrir dans Safari ».
        </li>
        <li className="rounded-xl bg-white p-3">
          <strong>Android :</strong> appuyez sur ⋮ puis « Ouvrir dans le
          navigateur ».
        </li>
      </ul>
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
        <GoogleSignInButton slug={slug} />
      </div>
    </div>
  );
}
