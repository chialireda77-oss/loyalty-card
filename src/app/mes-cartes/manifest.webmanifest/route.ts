import { manifestResponse } from "@/lib/manifest";

export function GET() {
  return manifestResponse({
    name: "Mes cartes",
    shortName: "Mes cartes",
    startUrl: "/mes-cartes",
  });
}
