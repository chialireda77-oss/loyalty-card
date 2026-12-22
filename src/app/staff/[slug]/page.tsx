import { headers } from "next/headers";
import Link from "next/link";
import { connection } from "next/server";
import { Suspense } from "react";
import { GoogleSignInButton } from "@/components/google-sign-in";
import { InAppBrowserNotice } from "@/components/in-app-browser-notice";
import { SignOutButton } from "@/components/sign-out-button";
import { frenchError } from "@/lib/errors";
import { isInAppBrowser } from "@/lib/in-app-browser";
import { createClient } from "@/lib/supabase/server";
import { loadTransactionRows } from "@/lib/transactions";
import { StaffScreen } from "./staff-screen";
import type {
  Reward,
  Shop,
  StaffMember,
  StaffRole,
  Subscription,
} from "./types";

type Props = {
  params: Promise<{ slug: string }>;
  searchParams: Promise<{ [key: string]: string | string[] | undefined }>;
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
        <StaffGate params={params} searchParams={searchParams} />
      </Suspense>
    </main>
  );
}

async function StaffGate({ params, searchParams }: Props) {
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
      <SignedOutStaff
        slug={slug}
        shopName={shopName}
        authError={Boolean(query.auth_error)}
      />
    );
  }

  const { data: shopRows, error: shopRowError } = await supabase
    .from("shops")
    .select(
      "id, name, slug, da_per_point, max_order_da, min_earn_interval_minutes, created_at",
    )
    .eq("slug", slug)
    .limit(1);

  if (shopRowError) {
    return <ErrorScreen slug={slug} message={frenchError(shopRowError.message)} />;
  }
  let shopRow = shopRows?.[0] ?? null;
  if (!shopRow) {
    const { error: claimError } = await supabase.rpc("claim_shop", {
      p_shop_slug: slug,
    });
    if (claimError) {
      if (claimError.message.trim() === "not_authorized") {
        return (
          <AccessDenied
            shopName={shopName}
            email={userData.user.email ?? ""}
          />
        );
      }
      return (
        <ErrorScreen slug={slug} message={frenchError(claimError.message)} />
      );
    }
    const { data: claimedRows, error: claimedError } = await supabase
      .from("shops")
      .select(
        "id, name, slug, da_per_point, max_order_da, min_earn_interval_minutes, created_at",
      )
      .eq("slug", slug)
      .limit(1);
    if (claimedError) {
      return (
        <ErrorScreen slug={slug} message={frenchError(claimedError.message)} />
      );
    }
    shopRow = claimedRows?.[0] ?? null;
    if (!shopRow) {
      return (
        <AccessDenied
          shopName={shopName}
          email={userData.user.email ?? ""}
        />
      );
    }
  }

  const shop = shopRow as Shop;
  const { data: staffRows } = await supabase
    .from("staff")
    .select("id, role, active")
    .eq("user_id", userData.user.id)
    .eq("shop_id", shop.id)
    .limit(1);
  const staffRow = staffRows?.[0] ?? null;

  if (!staffRow || !staffRow.active) {
    return (
      <AccessDenied
        shopName={shopName}
        email={userData.user.email ?? ""}
      />
    );
  }

  const initialTransactions = await loadTransactionRows(supabase).catch(
    () => [],
  );
  let initialRewards: Reward[] = [];
  let initialStaff: StaffMember[] = [];
  let initialSubscription: Subscription | null = null;
  if (staffRow.role === "owner") {
    const { data: rewardsData } = await supabase
      .from("rewards")
      .select("id, shop_id, name, cost, active, created_at")
      .eq("shop_id", shop.id)
      .order("cost", { ascending: true })
      .order("name", { ascending: true });
    initialRewards = (rewardsData ?? []) as Reward[];
    const { data: staffData } = await supabase.rpc("list_staff", {
      p_shop_slug: slug,
    });
    initialStaff = (staffData ?? []) as StaffMember[];
    const { data: subscriptionData } = await supabase.rpc("get_subscription", {
      p_shop_slug: slug,
    });
    initialSubscription = (subscriptionData as Subscription) ?? null;
  }

  return (
    <StaffScreen
      slug={slug}
      initialShop={shop}
      role={staffRow.role as StaffRole}
      staffId={staffRow.id}
      email={userData.user.email ?? ""}
      initialTransactions={initialTransactions}
      initialRewards={initialRewards}
      initialStaff={initialStaff}
      initialSubscription={initialSubscription}
    />
  );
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
        href={`/staff/${encodeURIComponent(slug)}`}
        className="mx-auto mt-6 rounded-2xl bg-slate-900 px-5 py-3 text-sm font-semibold text-white"
      >
        Réessayer
      </Link>
    </div>
  );
}

function SignedOutStaff({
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
        Espace commerçant
      </p>
      <h1 className="mt-1 text-3xl font-bold">{shopName}</h1>
      <p className="mt-3 text-slate-600">
        Connectez-vous avec le compte Google autorisé par la boutique.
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
        <GoogleSignInButton next={`/staff/${slug}`} />
      </div>
    </div>
  );
}

function AccessDenied({
  shopName,
  email,
}: {
  shopName: string;
  email: string;
}) {
  return (
    <div className="mx-auto flex min-h-dvh w-full max-w-md flex-col justify-center px-5 py-10">
      <p className="text-xs font-semibold uppercase tracking-wider text-slate-500">
        Espace commerçant
      </p>
      <h1 className="mt-1 text-2xl font-bold">{shopName}</h1>
      <p className="mt-3 text-slate-600">
        Vous n’avez pas accès à cet espace avec le compte
        {email ? ` ${email}` : " connecté"}. Demandez au propriétaire de vous
        ajouter avec votre adresse Google.
      </p>
      <div className="mt-6">
        <SignOutButton className="w-full rounded-2xl border border-slate-300 bg-white px-5 py-4 text-base font-semibold text-slate-900 shadow-sm disabled:opacity-60">
          Changer de compte
        </SignOutButton>
      </div>
    </div>
  );
}
