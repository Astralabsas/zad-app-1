import { assert, assertEquals } from "https://deno.land/std@0.224.0/assert/mod.ts";
import { freshContext, validateTool } from "./validators.ts";
import {
  BUNDLEABLE_TOOLS,
  buildReceiptBundleLines,
  bundleProposal,
  bundleReceiptWrites,
  confirmBundle,
  MAX_RECEIPT_INVENTORY_ITEMS,
  MAX_RECEIPT_SHOPPING_ITEMS,
  oneCardEnabled,
  receiptBundleReply,
  shouldBundle,
} from "./oneCard.ts";

// What the model returns for «اشترينا لحمة بـ٨٥٠ ومحتاجين لبن وميعاد أحمد الأحد ٦».
const calls = [
  { tool: "log_transaction", input: { txn_kind: "expense", amount: 850, title: "لحمة" } },
  { tool: "add_shopping_item", input: { item_name: "لبن", quantity: 1 } },
  { tool: "add_appointment", input: { title: "ميعاد", for_person: "أحمد", starts_at: "2026-12-20T18:00:00+02:00" } },
];

Deno.test("flag is off by default", () => {
  assert(!oneCardEnabled(() => undefined));
  assert(oneCardEnabled(() => "1"));
  assert(!shouldBundle(false, calls.map((c) => c.tool)));
});

Deno.test("one write is not a bundle; three are", () => {
  assert(!shouldBundle(true, ["add_shopping_item", "find_appointments"]));
  assert(shouldBundle(true, calls.map((c) => c.tool)));
});

Deno.test("the acceptance sentence becomes 3 lines in one proposal, one tap runs them in order", async () => {
  const card = bundleProposal(calls.map((c) => ({ ...c, summary: c.tool })));
  assertEquals(card.tool, "bundle");
  assertEquals(card.input.items.length, 3);
  const ran: string[] = [];
  const out = await confirmBundle(card.input.items, async (t) => { ran.push(t); return "تم"; });
  assertEquals(ran, calls.map((c) => c.tool));
  assert(out.ok);
});

Deno.test("a removed line is simply not sent", async () => {
  const kept = calls.filter((c) => c.tool !== "add_shopping_item").map((c) => ({ ...c, summary: "" }));
  const ran: string[] = [];
  await confirmBundle(kept, async (t) => { ran.push(t); return "تم"; });
  assertEquals(ran, ["log_transaction", "add_appointment"]);
});

Deno.test("partial failure: the rest stay committed and the failed line is named", async () => {
  const ran: string[] = [];
  const out = await confirmBundle(calls, async (t) => {
    ran.push(t);
    if (t === "add_shopping_item") throw new Error("boom");
    if (t === "add_appointment") return "مرفوض: تعارض";
    return "تم";
  });
  assertEquals(ran.length, 3);
  assert(!out.ok);
  assertEquals(out.results.map((r) => r.ok), [true, false, false]);
  assert(out.summary.includes("من 3"));
  assert(out.summary.includes("boom") && out.summary.includes("تعارض"));
});

Deno.test("a tool outside the bundle set is refused", async () => {
  const out = await confirmBundle([{ tool: "delete_transaction", input: {} }], async () => "تم");
  assert(!out.ok);
});

Deno.test("4.6 receipt bundle: flag is OFF by default and returns null when disabled", () => {
  const receipt = {
    store: "كارفور",
    total: 420.5,
    currency: "EGP",
    items: [{ name: "لبن جهينة", quantity: 2, category: "الألبان" }],
  };
  assertEquals(bundleReceiptWrites(receipt), null);
  assertEquals(bundleReceiptWrites(receipt, { getEnv: () => undefined }), null);
  assertEquals(bundleReceiptWrites(receipt, { enabled: false }), null);
});

Deno.test("4.6 receipt bundle: merchant/total + pantry + shopping + follow-up becomes ONE confirm card routed via BUNDLEABLE_TOOLS", async () => {
  const receipt = {
    store: "كارفور",
    total: 850,
    currency: "جنيه",
    occurred_on: "2026-12-18",
    payment_method: "card",
    items: [
      { name: "لبن جهينة", quantity: 2, price: 90, category: "الألبان" },
      { name: "أرز مصري", quantity: 1, price: 65, category: "البقالة" },
      { name: "أرز مصري", quantity: 1, price: 65 }, // duplicate item deduped
      { name: "بيض", quantity: 1, target: "shopping" },
    ],
    shopping_items: [{ name: "زيت ذرة", quantity: 1 }],
    follow_up_appointment: {
      title: "استلام طلبية السوبرماركت",
      starts_at: "2026-12-19T18:00:00+02:00",
      for_person: "أحمد",
      kind: "errand",
    },
  };

  const card = bundleReceiptWrites(receipt, { getEnv: (k) => k === "ZAD_ONE_CARD" ? "1" : undefined });
  assert(card !== null);
  assertEquals(card.tool, "bundle");
  assertEquals(card.input.items.map((l) => l.tool), [
    "log_transaction",
    "add_inventory_item",
    "add_inventory_item",
    "add_shopping_item",
    "add_shopping_item",
    "add_appointment",
  ]);
  for (const line of card.input.items) {
    assert(BUNDLEABLE_TOOLS.has(line.tool));
  }
  assertEquals(card.input.items[0].input, {
    txn_kind: "expense",
    amount: 850,
    title: "كارفور",
    source_type: "receipt",
    merchant_name: "كارفور",
    occurred_on: "2026-12-18",
    wallet: "card",
  });
  assertEquals(card.input.items[1].input, {
    item_name: "لبن جهينة",
    quantity: 2,
    category: "الألبان",
  });
  assert(receiptBundleReply(card).includes("6 عمليات من الفاتورة في كارت واحد"));

  // One tap on «تمام» runs every line through the One Door callback in order.
  const executedTools: string[] = [];
  const outcome = await confirmBundle(card.input.items, async (t) => {
    executedTools.push(t);
    return "تم";
  });
  assert(outcome.ok);
  assertEquals(executedTools, card.input.items.map((l) => l.tool));
});

Deno.test("4.6 receipt bundle: single write (only log_transaction) is NOT bundled; restaurant/general receipt never fills pantry", () => {
  // Valid receipt with no items -> only 1 write -> should NOT bundle
  assertEquals(bundleReceiptWrites({ store: "كافيه", total: 95, items: [] }, { enabled: true }), null);

  // Restaurant receipt with food items must NOT auto-add pantry items -> only 1 write -> null
  assertEquals(
    bundleReceiptWrites({
      store: "مطعم الشام",
      total: 320,
      receiptType: "restaurant",
      items: [{ name: "شاورما لحمة", quantity: 2 }],
    }, { enabled: true }),
    null,
  );

  // General receipt WITH explicit shopping follow-up still bundles the 2 writes cleanly
  const withFollowUp = bundleReceiptWrites({
    store: "بنزينة وطنية",
    total: 400,
    receiptType: "fuel",
    items: [{ name: "بنزين 92", quantity: 1 }],
    shopping_items: [{ name: "زيت موتور", quantity: 1 }],
  }, { enabled: true });
  assert(withFollowUp !== null);
  assertEquals(withFollowUp.input.items.map((l) => l.tool), ["log_transaction", "add_shopping_item"]);
});

Deno.test("4.6 receipt bundle: strict input validation, item caps, and zero PII/base64 leakage", () => {
  // Invalid totals / missing titles rejected
  assertEquals(buildReceiptBundleLines({ store: "كارفور", total: 0 }), []);
  assertEquals(buildReceiptBundleLines({ store: "كارفور", total: -50 }), []);
  assertEquals(buildReceiptBundleLines({ store: "كارفور", total: 2_000_000 }), []);
  assertEquals(buildReceiptBundleLines({ store: "   ", total: 100 }), []);
  assertEquals(buildReceiptBundleLines(null), []);

  // Caps enforced (max 10 inventory + max 5 shopping)
  const manyItems = Array.from({ length: 20 }, (_, i) => ({ name: `صنف رقم ${i + 1}`, quantity: 1 }));
  const manyShop = Array.from({ length: 12 }, (_, i) => ({ name: `طلب رقم ${i + 1}`, quantity: 1 }));
  const capped = buildReceiptBundleLines({
    store: "سبينيس",
    total: 1200,
    items: manyItems,
    shopping_items: manyShop,
  });
  assertEquals(capped.filter((l) => l.tool === "add_inventory_item").length, MAX_RECEIPT_INVENTORY_ITEMS);
  assertEquals(capped.filter((l) => l.tool === "add_shopping_item").length, MAX_RECEIPT_SHOPPING_ITEMS);

  // PII and base64 image payloads are stripped/redacted from outputs
  const fakeBase64 = "data:image/jpeg;base64," + "A".repeat(400);
  const lines = buildReceiptBundleLines({
    store: "كارفور card 4532 1234 5678 9012 +201012345678",
    total: 150,
    image_base64: "B".repeat(500),
    items: [
      { name: fakeBase64, quantity: 1 },
      { name: "سكر أبيض user@example.com", quantity: 1, category: "فئة غير معروفة" },
    ],
  });
  const serialized = JSON.stringify(lines);
  assert(!serialized.includes("4532 1234 5678 9012"));
  assert(!serialized.includes("+201012345678"));
  assert(!serialized.includes("user@example.com"));
  assert(!serialized.includes("AAAA"));
  assert(!serialized.includes("BBBB"));
  // Unknown inventory category falls back to valid "البقالة"
  assertEquals(lines.length, 2);
  assertEquals(lines[1].input.category, "البقالة");
});

Deno.test("4.6 receipt bundle: every emitted line passes real validateTool before One Door commit", async () => {
  const futureIso = new Date(Date.now() + 2 * 86_400_000).toISOString().replace(/\.\d{3}Z$/, "+02:00");
  const card = bundleReceiptWrites({
    store: "كارفور",
    total: 520,
    currency: "EGP",
    items: [
      { name: "لبن كامل الدسم", quantity: 2, category: "الألبان" },
      { name: "مناديل مطبخ", quantity: 1, target: "shopping" },
    ],
    follow_up_appointment: {
      title: "استلام باقي الطلبية",
      starts_at: futureIso,
      kind: "errand",
    },
  }, { enabled: true });
  assert(card !== null);
  const ctx = freshContext("u1");
  const snap = { stock: [], shopping_list_pending: [], now_local: { date: new Date().toISOString().slice(0, 10), utc_offset: "+02:00" } };
  for (const line of card.input.items) {
    const res = await validateTool(line.tool, line.input, snap, ctx);
    assert(res.ok, `validateTool failed for ${line.tool}: ${!res.ok ? res.reason : ""}`);
    ctx.counts[line.tool] = (ctx.counts[line.tool] ?? 0) + 1;
  }
});
