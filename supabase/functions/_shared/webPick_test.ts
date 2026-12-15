import { assertEquals } from "jsr:@std/assert@1";
import { webPick, type Hit } from "./webPick.ts";

Deno.test("empty hits", () => {
  const result = webPick([]);
  assertEquals(result, { picks: [], blocked: 0 });
});

Deno.test("invalid url skipped", () => {
  const hits: Hit[] = [
    { title: "Valid", url: "https://example.com", price: null, snippet: "" },
    { title: "Invalid", url: "not-a-url", price: null, snippet: "" },
    { title: "FTP", url: "ftp://example.com", price: null, snippet: "" },
  ];
  const result = webPick(hits);
  assertEquals(result.picks.length, 1);
  assertEquals(result.picks[0].host, "example.com");
  assertEquals(result.blocked, 0);
});

Deno.test("blocked counting", () => {
  const hits: Hit[] = [
    { title: "Login Page", url: "https://example.com/login", price: null, snippet: "" },
    { title: "Checkout", url: "https://shop.com/cart", price: null, snippet: "" },
    { title: "Pay Now", url: "https://pay.com/pay/", price: null, snippet: "" },
    { title: "Book Now", url: "https://travel.com/book-now", price: null, snippet: "" },
    { title: "Sign In", url: "https://auth.com", price: null, snippet: "" },
    { title: "Payment", url: "https://billing.com", price: null, snippet: "" },
    { title: "Valid", url: "https://example.com", price: null, snippet: "" },
  ];
  const result = webPick(hits);
  assertEquals(result.blocked, 6);
  assertEquals(result.picks.length, 1);
  assertEquals(result.picks[0].title, "Valid");
});

Deno.test("dedupe by host and www", () => {
  const hits: Hit[] = [
    { title: "First", url: "https://example.com", price: null, snippet: "" },
    { title: "Second", url: "https://www.example.com", price: null, snippet: "" },
    { title: "Third", url: "https://other.com", price: null, snippet: "" },
  ];
  const result = webPick(hits);
  assertEquals(result.picks.length, 2);
  assertEquals(result.picks[0].host, "example.com");
  assertEquals(result.picks[0].title, "First");
  assertEquals(result.picks[1].host, "other.com");
});

Deno.test("price ordering with nulls last", () => {
  const hits: Hit[] = [
    { title: "No Price", url: "https://a.com", price: null, snippet: "" },
    { title: "Expensive", url: "https://b.com", price: 100, snippet: "" },
    { title: "Cheap", url: "https://c.com", price: 10, snippet: "" },
    { title: "Medium", url: "https://d.com", price: 50, snippet: "" },
  ];
  const result = webPick(hits, 4);
  assertEquals(result.picks.length, 4);
  assertEquals(result.picks[0].title, "Cheap");
  assertEquals(result.picks[1].title, "Medium");
  assertEquals(result.picks[2].title, "Expensive");
  assertEquals(result.picks[3].title, "No Price");
});

Deno.test("max limit", () => {
  const hits: Hit[] = [
    { title: "A", url: "https://a.com", price: 1, snippet: "" },
    { title: "B", url: "https://b.com", price: 2, snippet: "" },
    { title: "C", url: "https://c.com", price: 3, snippet: "" },
    { title: "D", url: "https://d.com", price: 4, snippet: "" },
  ];
  const result = webPick(hits, 2);
  assertEquals(result.picks.length, 2);
  assertEquals(result.picks[0].title, "A");
  assertEquals(result.picks[1].title, "B");
});

Deno.test("long title cut", () => {
  const longTitle = "A".repeat(61);
  const hits: Hit[] = [
    { title: longTitle, url: "https://example.com", price: null, snippet: "" },
  ];
  const result = webPick(hits);
  assertEquals(result.picks.length, 1);
  const expectedTitle = "A".repeat(60) + "…";
  assertEquals(result.picks[0].title, expectedTitle);
  assertEquals(result.picks[0].line, `${expectedTitle} (example.com)`);
});

Deno.test("Arabic-Indic digits", () => {
  const hits: Hit[] = [
    { title: "Item", url: "https://example.com", price: 123, snippet: "" },
  ];
  const result = webPick(hits);
  assertEquals(result.picks.length, 1);
  assertEquals(result.picks[0].line, "Item (example.com) - ١٢٣");
});
