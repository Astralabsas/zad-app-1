import { assertEquals } from "jsr:@std/assert";
import {
  activeTravelMode,
  spendFromWallet,
  travelDailyRemaining,
  walletView,
  type TravelMode,
  type Wallet,
} from "./memberWallets.ts";

Deno.test("spendFromWallet: خصم داخل الرصيد", () => {
  const r = spendFromWallet({ memberId: "m1", currency: "EGP", balance: 100 }, 40, "EGP");
  assertEquals(r.ok, true);
  if (r.ok) assertEquals(r.wallet.balance, 60);
});

Deno.test("spendFromWallet: السحب على المكشوف مرفوض", () => {
  const r = spendFromWallet({ memberId: "m1", currency: "EGP", balance: 100 }, 101, "EGP");
  assertEquals(r, { ok: false, reason: "overdraft" });
});

Deno.test("spendFromWallet: عملة مختلفة مرفوضة من غير تحويل", () => {
  const r = spendFromWallet({ memberId: "m1", currency: "EGP", balance: 100 }, 10, "USD");
  assertEquals(r, { ok: false, reason: "currency_mismatch" });
});

Deno.test("activeTravelMode: البداية والنهاية شاملين، والمنتهي بيتجاهل", () => {
  const mode: TravelMode = {
    memberId: "m1",
    startDate: new Date("2026-12-01T00:00:00Z"),
    endDate: new Date("2026-12-10T00:00:00Z"),
    currency: "USD",
    dailyLimit: 50,
  };
  assertEquals(activeTravelMode([mode], new Date("2026-12-01T00:00:00Z")), mode);
  assertEquals(activeTravelMode([mode], new Date("2026-12-10T00:00:00Z")), mode);
  assertEquals(activeTravelMode([mode], new Date("2026-12-11T00:00:00Z")), null);
});

Deno.test("walletView وtravelDailyRemaining: ترتيب صح والباقي مابيبقاش سالب", () => {
  const wallets: Wallet[] = [
    { memberId: "m2", currency: "EGP", balance: 500 },
    { memberId: "m1", currency: "EGP", balance: 300 },
    { memberId: "m1", currency: "USD", balance: 80 },
  ];
  const mode: TravelMode = {
    memberId: "m1",
    startDate: new Date("2026-12-01T00:00:00Z"),
    endDate: new Date("2026-12-10T00:00:00Z"),
    currency: "USD",
    dailyLimit: 50,
  };
  const now = new Date("2026-12-05T00:00:00Z");
  const view = walletView(wallets, [mode], now);
  assertEquals(view[0], { memberId: "m1", currency: "USD", balance: 80 });
  assertEquals(view.length, 3);
  // بعد انتهاء الوضع الترتيب بيرجع للأصلي
  assertEquals(walletView(wallets, [mode], new Date("2026-12-20T00:00:00Z")), wallets);

  assertEquals(travelDailyRemaining(mode, 20), 30);
  assertEquals(travelDailyRemaining(mode, 999), 0);
});
