export function manifestResponse({
  name,
  shortName,
  startUrl,
}: {
  name: string;
  shortName: string;
  startUrl: string;
}) {
  const manifest = {
    id: startUrl,
    name,
    short_name: shortName,
    description: "Carte de fidélité",
    lang: "fr",
    start_url: startUrl,
    scope: "/",
    display: "standalone",
    background_color: "#f8fafc",
    theme_color: "#047857",
    icons: [
      {
        src: "/icons/icon-192.png",
        sizes: "192x192",
        type: "image/png",
        purpose: "any",
      },
      {
        src: "/icons/icon-512.png",
        sizes: "512x512",
        type: "image/png",
        purpose: "any maskable",
      },
    ],
  };

  return new Response(JSON.stringify(manifest), {
    headers: {
      "Content-Type": "application/manifest+json",
      "Cache-Control": "no-cache",
    },
  });
}
