"use client";

export function PrintPosterButton({
  slug,
  className,
}: {
  slug: string;
  className?: string;
}) {
  return (
    <button
      type="button"
      onClick={() =>
        window.open(`/poster/${encodeURIComponent(slug)}?print=1`, "_blank")
      }
      className={
        className ??
        "rounded-xl bg-slate-900 px-4 py-3 text-sm font-bold text-white"
      }
    >
      Imprimer l’affiche
    </button>
  );
}
