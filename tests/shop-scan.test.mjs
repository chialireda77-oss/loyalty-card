import test from "node:test";
import assert from "node:assert/strict";
import { parseShopScan } from "../src/lib/shop-scan.ts";

const ORIGIN = "https://carte.example.com";

test("accepts this site's shop URL and returns the path", () => {
  assert.equal(
    parseShopScan("https://carte.example.com/s/cafe-central", ORIGIN),
    "/s/cafe-central",
  );
});

test("accepts a relative shop path", () => {
  assert.equal(parseShopScan("/s/shop-a", ORIGIN), "/s/shop-a");
});

test("navigates using the path only", () => {
  assert.equal(
    parseShopScan(
      "https://carte.example.com/s/cafe-central?utm=poster#top",
      ORIGIN,
    ),
    "/s/cafe-central",
  );
});

test("rejects another domain", () => {
  assert.equal(
    parseShopScan("https://evil.example/s/cafe-central", ORIGIN),
    null,
  );
});

test("rejects a lookalike domain", () => {
  assert.equal(
    parseShopScan(
      "https://carte.example.com.evil.example/s/cafe-central",
      ORIGIN,
    ),
    null,
  );
  assert.equal(
    parseShopScan("https://carte.example.com@evil.example/s/cafe-central", ORIGIN),
    null,
  );
});

test("rejects staff and claim paths", () => {
  assert.equal(
    parseShopScan("https://carte.example.com/staff/cafe-central", ORIGIN),
    null,
  );
  assert.equal(
    parseShopScan("https://carte.example.com/claim/abcdef", ORIGIN),
    null,
  );
});

test("rejects plain text", () => {
  assert.equal(parseShopScan("cafe central", ORIGIN), null);
  assert.equal(parseShopScan("", ORIGIN), null);
});

test("rejects card and redeem QR codes", () => {
  assert.equal(parseShopScan("c:ABC123", ORIGIN), null);
  assert.equal(parseShopScan("r:token123", ORIGIN), null);
});

test("rejects invalid shop slugs", () => {
  assert.equal(parseShopScan("https://carte.example.com/s/ab", ORIGIN), null);
  assert.equal(
    parseShopScan("https://carte.example.com/s/Cafe_Central", ORIGIN),
    null,
  );
  assert.equal(
    parseShopScan("https://carte.example.com/s/cafe-central/extra", ORIGIN),
    null,
  );
});
