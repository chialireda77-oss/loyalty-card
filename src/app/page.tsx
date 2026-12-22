export default function Home() {
  return (
    <main className="min-h-dvh bg-slate-50 text-slate-900">
      <div className="mx-auto flex min-h-dvh w-full max-w-md flex-col justify-center px-5 py-12">
        <p className="text-xs font-semibold uppercase tracking-wider text-slate-500">
          Carte de fidélité
        </p>
        <h1 className="mt-2 text-3xl font-bold">
          Votre carte de fidélité, toujours dans votre téléphone.
        </h1>
        <p className="mt-4 text-slate-600">
          Cumulez des points à chaque achat chez votre commerçant et échangez-les
          contre des récompenses.
        </p>
        <ul className="mt-6 space-y-3 text-sm text-slate-700">
          <li className="rounded-2xl bg-white p-4 shadow-sm">
            <strong>Pour les clients :</strong> ouvrez le lien fourni par votre
            commerçant, connectez-vous avec Google et présentez votre carte QR au
            comptoir.
          </li>
          <li className="rounded-2xl bg-white p-4 shadow-sm">
            <strong>Pour les commerces :</strong> utilisez l’espace commerçant
            pour ajouter des points, échanger des récompenses et gérer votre
            équipe.
          </li>
        </ul>
        <p className="mt-6 text-sm text-slate-500">
          Un lien de boutique vous a été partagé ? Ouvrez-le directement pour
          accéder à votre carte.
        </p>
      </div>
    </main>
  );
}
