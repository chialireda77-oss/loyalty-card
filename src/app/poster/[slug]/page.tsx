import { headers } from "next/headers";
import { connection } from "next/server";
import { Suspense } from "react";
import { QrCode } from "@/app/s/[slug]/qr-code";
import { createClient } from "@/lib/supabase/server";
import { PrintControls } from "./print-controls";

type Props = {
  params: Promise<{ slug: string }>;
  searchParams: Promise<{ [key: string]: string | string[] | undefined }>;
};

export default function Page({ params, searchParams }: Props) {
  return (
    <main className="poster-main min-h-dvh bg-slate-100 p-4 print:bg-white print:p-0">
      <Suspense
        fallback={
          <div className="print-hidden flex min-h-dvh items-center justify-center px-5 text-sm text-slate-500">
            Préparation de l’affiche…
          </div>
        }
      >
        <PosterScreen params={params} searchParams={searchParams} />
      </Suspense>
    </main>
  );
}

async function PosterScreen({ params, searchParams }: Props) {
  await connection();
  const { slug } = await params;
  const query = await searchParams;

  const supabase = await createClient();
  const { data, error } = await supabase.rpc("get_shop", {
    p_shop_slug: slug,
  });
  if (error || !data) {
    return (
      <div className="flex min-h-dvh items-center justify-center px-5 text-center">
        <div>
          <h1 className="text-2xl font-bold">Boutique introuvable</h1>
          <p className="mt-3 text-slate-600">
            Impossible de créer l’affiche pour cette boutique.
          </p>
        </div>
      </div>
    );
  }

  const shopName = (data as { name: string }).name;
  const requestHeaders = await headers();
  const host = requestHeaders.get("host") ?? "localhost:3000";
  const forwardedProto = requestHeaders
    .get("x-forwarded-proto")
    ?.split(",")[0]
    ?.trim();
  const local = host.startsWith("localhost") || host.startsWith("127.0.0.1");
  const protocol = forwardedProto || (local ? "http" : "https");
  const fullUrl = `${protocol}://${host}/s/${encodeURIComponent(slug)}`;

  return (
    <>
      <div className="poster-page mx-auto flex flex-col items-center justify-between bg-white p-8 text-center text-slate-900 shadow-xl">
        <div>
          <p className="text-sm font-bold uppercase tracking-[0.25em] text-emerald-700">
            Carte de fidélité
          </p>
          <h1 className="mt-4 text-4xl font-bold leading-tight">
            {shopName}
          </h1>
          <p className="mt-2 text-lg text-slate-600">
            Scannez pour rejoindre la boutique
          </p>
        </div>

        <QrCode value={fullUrl} className="my-6 h-[100mm] w-[100mm] max-w-full" />

        <ol className="grid w-full grid-cols-3 gap-3">
          <li className="rounded-2xl bg-emerald-50 p-3">
            <span className="mx-auto flex h-8 w-8 items-center justify-center rounded-full bg-emerald-700 text-sm font-bold text-white">
              1
            </span>
            <p className="mt-2 text-base font-bold">Scannez</p>
          </li>
          <li className="rounded-2xl bg-emerald-50 p-3">
            <span className="mx-auto flex h-8 w-8 items-center justify-center rounded-full bg-emerald-700 text-sm font-bold text-white">
              2
            </span>
            <p className="mt-2 text-base font-bold">Connectez-vous</p>
          </li>
          <li className="rounded-2xl bg-emerald-50 p-3">
            <span className="mx-auto flex h-8 w-8 items-center justify-center rounded-full bg-emerald-700 text-sm font-bold text-white">
              3
            </span>
            <p className="mt-2 text-base font-bold">Gagnez des points</p>
          </li>
        </ol>
      </div>

      <PrintControls autoPrint={query.print === "1"} />
    </>
  );
}
