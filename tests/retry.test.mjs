import assert from "node:assert/strict";
import test from "node:test";
import { isKnownErrorCode } from "../src/lib/errors.ts";
import { requestIdFor, settleRequest } from "../src/lib/rpc-request.ts";

function outcomeFor(error) {
  if (!error) return "success";
  return isKnownErrorCode(error.message) ? "business_error" : "unknown_error";
}

function idGenerator() {
  let count = 0;
  return () => `request-${++count}`;
}

test("earn: network failure then retry sends the same request id", () => {
  let pending = null;
  const nextId = idGenerator();
  const key = "CARD-1:500";

  const first = requestIdFor(pending, key, nextId);
  pending = first.pending;
  assert.equal(first.id, "request-1");

  // supabase-js returns network failures in `error`, not as a throw
  const networkOutcome = outcomeFor({ message: "TypeError: Failed to fetch" });
  assert.equal(networkOutcome, "unknown_error");
  pending = settleRequest(pending, networkOutcome);

  const retry = requestIdFor(pending, key, nextId);
  pending = retry.pending;
  assert.equal(retry.id, "request-1");

  // server failure / unknown outcome also keeps the same id
  pending = settleRequest(pending, outcomeFor({ message: "Internal Server Error" }));
  const retryAgain = requestIdFor(pending, key, nextId);
  assert.equal(retryAgain.id, "request-1");
});

test("redeem: network failure then retry sends the same request id", () => {
  let pending = null;
  const nextId = idGenerator();
  const key = "TOKEN-1:reward-1";

  const first = requestIdFor(pending, key, nextId);
  pending = first.pending;
  assert.equal(first.id, "request-1");

  pending = settleRequest(pending, outcomeFor({ message: "TypeError: Failed to fetch" }));

  const retry = requestIdFor(pending, key, nextId);
  pending = retry.pending;
  assert.equal(retry.id, "request-1");

  pending = settleRequest(pending, outcomeFor({ message: "503 Service Unavailable" }));
  const retryAgain = requestIdFor(pending, key, nextId);
  assert.equal(retryAgain.id, "request-1");
});

test("success clears the pending id for the next operation", () => {
  let pending = null;
  const nextId = idGenerator();
  const key = "CARD-1:500";

  pending = requestIdFor(pending, key, nextId).pending;
  pending = settleRequest(pending, outcomeFor(null));
  assert.equal(pending, null);
  assert.equal(requestIdFor(pending, key, nextId).id, "request-2");
});

test("known business error clears the pending id", () => {
  let pending = null;
  const nextId = idGenerator();
  const key = "TOKEN-1:reward-1";

  pending = requestIdFor(pending, key, nextId).pending;
  const businessOutcome = outcomeFor({ message: "insufficient_balance" });
  assert.equal(businessOutcome, "business_error");
  pending = settleRequest(pending, businessOutcome);
  assert.equal(pending, null);
  assert.equal(requestIdFor(pending, key, nextId).id, "request-2");
});

test("same card or token lookup keeps the pending id", () => {
  let pending = null;
  const nextId = idGenerator();
  const earnKey = "CARD-1:500";
  const redeemKey = "TOKEN-1:reward-1";

  pending = requestIdFor(pending, earnKey, nextId).pending;
  pending = settleRequest(pending, outcomeFor({ message: "Failed to fetch" }));
  // Looking up the same card does not clear the pending request.
  assert.equal(requestIdFor(pending, earnKey, nextId).id, "request-1");

  let redeemPending = null;
  redeemPending = requestIdFor(redeemPending, redeemKey, nextId).pending;
  redeemPending = settleRequest(redeemPending, outcomeFor({ message: "Failed to fetch" }));
  // Looking up the same token does not clear the pending request.
  assert.equal(requestIdFor(redeemPending, redeemKey, nextId).id, "request-2");
});
