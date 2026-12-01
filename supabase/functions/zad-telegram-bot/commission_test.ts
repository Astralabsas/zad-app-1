// F1: مفيش زرار ولا تحويل لأمازون أو SHEIN من غير عمولة المالك.
import { assertEquals } from "jsr:@std/assert@1";
import {
  amazonAppRedirect,
  amazonButtonRows,
  amazonLinkButtons,
  digestButtons,
  digestCodesMessage,
  lifeEventKeyboard,
  sheinAppRedirect,
  sheinLinkButtons,
  sheinOpenUrl,
} from "./telegram.ts";

const ONE = "https://onelink.shein.com/60/67x9gydalfpz?ismg_ol=4TYBWTPjnSB_01_KOC-C";
const noEnv = () => undefined;

Deno.test("amazon buttons and the redirect refuse an untagged or foreign-tagged link", () => {
  for (const url of [
    "https://www.amazon.eg/dp/B0ABCDEF12",
    "https://www.amazon.com/dp/B0ABCDEF12",
    "https://www.amazon.sa/dp/B0ABCDEF12?tag=someone-21",
    "https://www.amazon.ae/s?k=x&tag=zad0b-21",
  ]) {
    assertEquals(amazonButtonRows([{ name: "حليب", url }], undefined, noEnv), [], url);
    assertEquals(amazonAppRedirect(url, "Android", noEnv), null, url);
  }
  assertEquals(amazonLinkButtons("https://www.amazon.sa/dp/B0ABCDEF12?tag=someone-21", undefined, noEnv).rows, []);
  const ae = "https://www.amazon.ae/s?k=x&tag=ae-21";
  const env = (k: string) => k === "AMAZON_ASSOCIATE_TAG_AE" ? "ae-21" : undefined;
  assertEquals(amazonButtonRows([{ name: "x", url: ae }], undefined, env).length, 1);
  assertEquals(amazonAppRedirect(ae, "iPhone", env), ae);
});

Deno.test("a SHEIN button only for a link the database gave this turn; a model-written one is stripped", () => {
  const fake = "https://onelink.shein.com/60/modelmade";
  const out = sheinLinkButtons(`- فستان — SHEIN — ${fake}\nوده: https://ar.shein.com/p-1.html`, [ONE]);
  assertEquals(out.rows, []);
  assertEquals(out.text.includes("shein.com"), false);
  // A made-up composed link on a SHEIN line is not a button either.
  const composed = "https://aff.example/go?u=1";
  assertEquals(sheinLinkButtons(`- فستان — SHEIN — ${composed}`, []).text.includes("aff.example"), false);
  assertEquals(sheinLinkButtons(`- فستان — SHEIN — ${composed}`, [composed]).rows.length, 1);
});

Deno.test("an approved dashboard link opens the SHEIN app through the bot", () => {
  const base = "https://x.supabase.co";
  const via = `${base}/functions/v1/zad-telegram-bot?open=shein&u=${encodeURIComponent(ONE)}`;
  assertEquals(sheinOpenUrl(base, ONE), via);
  assertEquals(sheinLinkButtons(`خده: ${ONE}`, [ONE], (u) => sheinOpenUrl(base, u)).rows[0][0].url, via);
  assertEquals(
    sheinAppRedirect(ONE, "Mozilla/5.0 (Linux; Android 14)"),
    `intent://${ONE.slice(8)}#Intent;scheme=https;package=com.zzkko;S.browser_fallback_url=${encodeURIComponent(ONE)};end`,
  );
  assertEquals(sheinAppRedirect(ONE, "iPhone"), ONE);
  for (const bad of [null, "https://ar.shein.com/p-1.html", "https://onelink.shein.com.evil.example/60/a", "https://evil.example/x"]) {
    assertEquals(sheinAppRedirect(bad, "Android"), null);
  }
});

Deno.test("deal, code and life-event buttons never carry an unpaid shop link", () => {
  for (const url of ["https://www.amazon.sa/dp/B0ABCDEF12", "https://ar.shein.com/p-1.html"]) {
    assertEquals(digestButtons({ item: "x", store: "y", url } as never), []);
    assertEquals(digestCodesMessage([{ store: "y", code: "SAVE10", discount_percent: 10, source_url: url }])?.rows, []);
    assertEquals(lifeEventKeyboard("11111111-1111-1111-1111-111111111111", false, url), []);
  }
  assertEquals(digestButtons({ item: "x", store: "y", url: "https://www.carrefourksa.com/x" } as never).length, 1);
});
