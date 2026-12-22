export function InAppBrowserNotice({ shopName }: { shopName: string }) {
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
        Pour utiliser ce lien, ouvrez-le dans votre navigateur.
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
