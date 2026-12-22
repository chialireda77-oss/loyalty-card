export type PendingRequest = { key: string; id: string };
export type RequestOutcome = "success" | "business_error" | "unknown_error";

export function requestIdFor(
  pending: PendingRequest | null,
  key: string,
  generateId: () => string,
): { id: string; pending: PendingRequest } {
  if (pending && pending.key === key) {
    return { id: pending.id, pending };
  }
  const next = { key, id: generateId() };
  return { id: next.id, pending: next };
}

export function settleRequest(
  pending: PendingRequest | null,
  outcome: RequestOutcome,
): PendingRequest | null {
  return outcome === "unknown_error" ? pending : null;
}
