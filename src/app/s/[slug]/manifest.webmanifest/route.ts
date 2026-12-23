import { manifestResponse } from "@/lib/manifest";

export async function GET(
  _request: Request,
  { params }: { params: Promise<{ slug: string }> },
) {
  const { slug } = await params;
  return manifestResponse({
    name: "Carte de fidélité",
    shortName: "Fidélité",
    startUrl: `/s/${encodeURIComponent(slug)}`,
  });
}
