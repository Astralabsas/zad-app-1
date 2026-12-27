import { assertEquals } from "jsr:@std/assert@1";
import { webPick, type Hit } from "./webPick.ts";

Deno.test("empty input", () => {
  const res = webPick([]);
  assertEquals(res.picks.length, 0);
  assertEquals(res.blocked, 0);
});

Deno.test("invalid URLs are skipped, not blocked", () => {
  const hits: Hit[] = [
    { title: "A", url: "ftp://example.com", price: null, snippet: "" },
    { title: "B", url: "not a url", price: null, snippet: "" },
  ];
  const res = webPick(hits);
  assertEquals(res.picks.length, 0);
  assertEquals(res.blocked, 0);
});

Deno.test("blocked counting", () => {
  const hits: Hit[] = [
    { title: "Login page", url: "https://good.com", price: null, snippet: "" },
    { title: "Nice", url: "https://site.com/checkout", price: null, snippet: "" },
    { title: "Ok", url: "https://ok.com", price: null, snippet: "" },
  ];
  const res = webPick(hits);
  assertEquals(res.blocked, 2);
  assertEquals(res.picks.length, 1);
  assertEquals(res.picks[0].host, "ok.com");
});

Deno.test("dedupe by host, stripping www", () => {
  const hits: Hit[] = [
    { title: "First", url: "https://www.example.com/a", price: null, snippet: "" },
    { title: "Second", url: "https://example.com/b", price: null, snippet: "" },
    { title: "Third", url: "https://other.com", price: null, snippet: "" },
  ];
  const res = webPick(hits);
  assertEquals(res.picks.length, 2);
  assertEquals(res.picks[0].host, "example.com");
  assertEquals(res.picks[1].host, "other.com");
});

Deno.test("price ordering with nulls last", () => {
  const hits: Hit[] = [
    { title: "A", url: "https://a.com", price: null, snippet: "" },
    { title: "B", url: "https://b.com", price: 30, snippet: "" },
    { title: "C", url: "https://c.com", price: 10, snippet: "" },
    { title: "D", url: "https://d.com", price: null, snippet: "" },
  ];
  const res = webPick(hits, 10);
  const prices = res.picks.map((p) => p.price);
  assertEquals(prices, [10, 30, null, null]);
});

Deno.test("max limit", () => {
  const hits: Hit[] = [
    { title: "1", url: "https://1.com", price: null, snippet: "" },
    { title: "2", url: "https://2.com", price: null, snippet: "" },
    { title: "3", url: "https://3.com", price: null, snippet: "" },
    { title: "4", url: "https://4.com", price: null, snippet: "" },
  ];
  const res = webPick(hits, 3);
  assertEquals(res.picks.length, 3);
});

Deno.test("long title cut and ellipsis", () => {
  const longTitle = "A".repeat(70);
  const hits: Hit[] = [
    { title: longTitle, url: "https://long.com", price: null, snippet: "" },
  ];
  const res = webPick(hits);
  const line = res.picks[0].line;
  assertEquals(line.startsWith("A".repeat(60) + "… (long.com)"), true);
});

Deno.test("Arabic-Indic digits for price", () => {
  const hits: Hit[] = [
    { title: "Pricey", url: "https://price.com", price: 1234.6, snippet: "" },
  ];
  const res = webPick(hits);
  const line = res.picks[0].line;
  // 1235 rounded, Arabic-Indic digits: ١٢٣٥
  assertEquals(line, "Pricey (price.com) - ١٢٣٥");
});
