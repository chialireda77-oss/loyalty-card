import { manifestResponse } from "@/lib/manifest";

export async function GET(
  _request: Request,
  { params }: { params: Promise<{ slug: string }> },
) {
  const { slug } = await params;
  return manifestResponse({
    name: "Espace commerçant",
    shortName: "Boutique",
    startUrl: `/staff/${encodeURIComponent(slug)}`,
  });
}
