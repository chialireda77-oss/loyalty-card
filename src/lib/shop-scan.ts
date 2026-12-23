const SHOP_PATH = /^\/s\/([a-z0-9-]{3,40})$/;

export function parseShopScan(raw: string, origin: string): string | null {
  const value = raw.trim();
  if (!value) return null;

  let base: URL;
  let url: URL;
  try {
    base = new URL(origin);
    url = new URL(value, base);
  } catch {
    return null;
  }

  if (url.protocol !== "https:" && url.protocol !== "http:") return null;
  if (url.origin !== base.origin) return null;

  const match = url.pathname.match(SHOP_PATH);
  if (!match) return null;

  return `/s/${match[1]}`;
}
