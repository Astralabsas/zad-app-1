import { assertEquals } from "jsr:@std/assert@1";
import { onShoppingList } from "./onShoppingList.ts";

Deno.test("onShoppingList - basic match", () => {
  assertEquals(onShoppingList("هات لبن", ["عيش", "لبن"]), "لبن");
});

Deno.test("onShoppingList - matches with article", () => {
  assertEquals(onShoppingList("هات اللبن", ["لبن"]), "لبن");
});

Deno.test("onShoppingList - no match for different word", () => {
  assertEquals(onShoppingList("هات لبنة", ["لبن"]), null);
});

Deno.test("onShoppingList - multi-word item", () => {
  assertEquals(
    onShoppingList("هات جبنه رومي", ["جبنة رومي"]),
    "جبنة رومي",
  );
});

Deno.test("onShoppingList - empty list", () => {
  assertEquals(onShoppingList("هات لبن", []), null);
});

Deno.test("onShoppingList - one-letter item", () => {
  assertEquals(onShoppingList("هات ا", ["ا"]), null);
});
