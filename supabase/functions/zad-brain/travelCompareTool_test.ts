import { CHAT_TOOLS } from "./chatTools.ts";
import { intentToolHints, scopeToolsForSpecialist } from "./specialists.ts";
import { CHILD_BLOCKED_TOOLS, VALIDATORS } from "./validators.ts";
import { assert, assertEquals, assertStringIncludes } from "jsr:@std/assert@1";
import { execCompareTravel } from "./travelCompareTool.ts";

const enabledEnv = (n: string) => (n === "ZAD_TRAVEL_COMPARE" ? "1" : undefined);
const disabledEnv = (n: string) => undefined;

Deno.test("travelCompareTool - flag off", () => {
  const input = {
    currency: "SAR",
    options: [
      { category: "flight", provider: "A", base_price: 1000 },
      { category: "flight", provider: "B", base_price: 1200 },
    ],
  };
  const res = execCompareTravel(input, disabledEnv);
  assertEquals(res, "مرفوض: مقارنة السفر مش متاحة دلوقتي.");
});

Deno.test("travelCompareTool - less than two options refused", () => {
  const input = {
    currency: "SAR",
    options: [
      { category: "flight", provider: "A", base_price: 1000 },
    ],
  };
  const res = execCompareTravel(input, enabledEnv);
  assertEquals(res, "مرفوض: محتاج عرضين على الأقل بأسعارهم.");
});

Deno.test("travelCompareTool - missing price names the right option number", () => {
  const input = {
    currency: "SAR",
    options: [
      { category: "flight", provider: "A", base_price: 1000 },
      { category: "flight", provider: "B" },
    ],
  };
  const res = execCompareTravel(input, enabledEnv);
  assertEquals(res, "مرفوض: العرض رقم 2 ناقصه السعر أو الشركة أو النوع.");
});

Deno.test("travelCompareTool - mixed currencies refused", () => {
  const input = {
    options: [
      { category: "flight", provider: "A", base_price: 1000, currency: "SAR" },
      { category: "flight", provider: "B", base_price: 1200, currency: "USD" },
    ],
  };
  const res = execCompareTravel(input, enabledEnv);
  assertEquals(res, "مرفوض: العروض بعملات مختلفة. حوّلها لعملة واحدة الأول.");
});

Deno.test("travelCompareTool - hotel without nights refused", () => {
  const input = {
    currency: "SAR",
    options: [
      { category: "hotel", provider: "Hotel A", base_price: 100 },
      { category: "hotel", provider: "Hotel B", base_price: 120 },
    ],
  };
  const res = execCompareTravel(input, enabledEnv);
  assertEquals(res, "مرفوض: كام ليلة في الفندق؟");
});

Deno.test("travelCompareTool - 2 adults flight ranking and cost breakdown", () => {
  const input = {
    adults: 2,
    currency: "SAR",
    options: [
      { category: "flight", provider: "A", base_price: 1000, taxes_and_fees: 100 },
      { category: "flight", provider: "B", base_price: 1050 },
    ],
  };
  const res = execCompareTravel(input, enabledEnv);
  assertStringIncludes(res, "طيران:");
  assertStringIncludes(res, "1. B — 2100 SAR إجمالي");
  assertStringIncludes(res, "2. A — 2200 SAR إجمالي");
  assertStringIncludes(res, "الفرق بين الأرخص والأغلى: 100 SAR");
  assertStringIncludes(res, "الأسعار من اللي انت بعته، وزاد مابيحجزش لوحده.");
  assert(res.indexOf("1. B") < res.indexOf("2. A"), "Cheaper option B must be printed first");
});

Deno.test("travelCompareTool - negative fee refused", () => {
  const input = {
    currency: "SAR",
    options: [
      { category: "flight", provider: "A", base_price: 1000, extra_fees: -10 },
      { category: "flight", provider: "B", base_price: 1000 },
    ],
  };
  const res = execCompareTravel(input, enabledEnv);
  assertEquals(res, "مرفوض: العرض رقم 1 ناقصه السعر أو الشركة أو النوع.");
});

Deno.test("travelCompareTool - last line present", () => {
  const input = {
    currency: "SAR",
    options: [
      { category: "flight", provider: "A", base_price: 500 },
      { category: "flight", provider: "B", base_price: 600 },
    ],
  };
  const res = execCompareTravel(input, enabledEnv);
  assert(res.endsWith("الأسعار من اللي انت بعته، وزاد مابيحجزش لوحده."));
});

Deno.test("compare_travel: offered only with the flag and a comparison question, never to a child", () => {
  const asked = "لقيت تذكرتين طيران، واحدة بـ٥٠٠٠ والتانية ٤٢٠٠ غير الشنطة، أنهي أوفر؟";
  const prev = Deno.env.get("ZAD_TRAVEL_COMPARE");
  const offered = () => scopeToolsForSpecialist(CHAT_TOOLS, "general", null, ["compare_travel"]).some((t) => t.name === "compare_travel");
  try {
    Deno.env.delete("ZAD_TRAVEL_COMPARE");
    assertEquals(intentToolHints(asked).includes("compare_travel"), false);
    assertEquals(offered(), false);
    Deno.env.set("ZAD_TRAVEL_COMPARE", "1");
    assertEquals(intentToolHints(asked).includes("compare_travel"), true);
    assertEquals(intentToolHints("احجزلي ميعاد دكتور بكرة").includes("compare_travel"), false);
    assertEquals(offered(), true);
  } finally {
    if (prev === undefined) Deno.env.delete("ZAD_TRAVEL_COMPARE"); else Deno.env.set("ZAD_TRAVEL_COMPARE", prev);
  }
  assert(CHILD_BLOCKED_TOOLS.includes("compare_travel"));
  assert("compare_travel" in VALIDATORS);
});
