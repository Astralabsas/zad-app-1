import { assertEquals } from "jsr:@std/assert@1";
import { errandNotice } from "./errandNotice.ts";

Deno.test("errandNotice - accepted", () => {
  assertEquals(
    errandNotice({ status: "accepted", runner: "أحمد", item: "خبز" }, "eg"),
    "أحمد هيجيب خبز",
  );
  assertEquals(
    errandNotice({ status: "accepted", runner: "أحمد", item: "خبز" }, "sa"),
    "أحمد بيجيب خبز",
  );
});

Deno.test("errandNotice - declined with reroute", () => {
  assertEquals(
    errandNotice(
      { status: "declined", runner: "أحمد", item: "خبز", reroutedTo: "سارة" },
      "eg",
    ),
    "أحمد مش هيقدر، فبعتّها لـسارة",
  );
  assertEquals(
    errandNotice(
      { status: "declined", runner: "أحمد", item: "خبز", reroutedTo: "سارة" },
      "sa",
    ),
    "أحمد ما يقدر، أرسلتها لـسارة",
  );
});

Deno.test("errandNotice - declined no reroute", () => {
  assertEquals(
    errandNotice({ status: "declined", runner: "أحمد", item: "خبز" }, "eg"),
    "أحمد مش هيقدر. تحب تطلبها من حد تاني؟",
  );
  assertEquals(
    errandNotice({ status: "declined", runner: "أحمد", item: "خبز" }, "sa"),
    "أحمد ما يقدر. تبي تطلبها من أحد ثاني؟",
  );
});

Deno.test("errandNotice - expired with reroute", () => {
  assertEquals(
    errandNotice(
      { status: "expired", runner: "أحمد", item: "خبز", reroutedTo: "سارة" },
      "eg",
    ),
    "أحمد مارّدش، فبعتّها لـسارة",
  );
  assertEquals(
    errandNotice(
      { status: "expired", runner: "أحمد", item: "خبز", reroutedTo: "سارة" },
      "sa",
    ),
    "أحمد ما رد، أرسلتها لـسارة",
  );
});

Deno.test("errandNotice - expired no reroute", () => {
  assertEquals(
    errandNotice({ status: "expired", runner: "أحمد", item: "خبز" }, "eg"),
    "أحمد مارّدش. تحب تطلبها من حد تاني؟",
  );
  assertEquals(
    errandNotice({ status: "expired", runner: "أحمد", item: "خبز" }, "sa"),
    "أحمد ما رد. تبي تطلبها من أحد ثاني؟",
  );
});

Deno.test("errandNotice - alt_proposed", () => {
  assertEquals(
    errandNotice(
      { status: "alt_proposed", runner: "أحمد", item: "خبز", alt: "مخبوزات" },
      "eg",
    ),
    "خبز مش موجود، أحمد لقى مخبوزات. ينفع؟",
  );
  assertEquals(
    errandNotice(
      { status: "alt_proposed", runner: "أحمد", item: "خبز", alt: "مخبوزات" },
      "sa",
    ),
    "خبز مو موجود، أحمد لقى مخبوزات. يمشي؟",
  );
});

Deno.test("errandNotice - alt_proposed with null alt", () => {
  assertEquals(
    errandNotice(
      { status: "alt_proposed", runner: "أحمد", item: "خبز", alt: null },
      "eg",
    ),
    null,
  );
  assertEquals(
    errandNotice(
      { status: "alt_proposed", runner: "أحمد", item: "خبز", alt: null },
      "sa",
    ),
    null,
  );
});

Deno.test("errandNotice - unavailable", () => {
  assertEquals(
    errandNotice({ status: "unavailable", runner: "أحمد", item: "خبز" }, "eg"),
    "خبز مش موجود دلوقتي",
  );
  assertEquals(
    errandNotice({ status: "unavailable", runner: "أحمد", item: "خبز" }, "sa"),
    "خبز مو موجود الحين",
  );
});

Deno.test("errandNotice - done", () => {
  assertEquals(
    errandNotice({ status: "done", runner: "أحمد", item: "خبز" }, "eg"),
    "أحمد جاب خبز",
  );
  assertEquals(
    errandNotice({ status: "done", runner: "أحمد", item: "خبز" }, "sa"),
    "أحمد جاب خبز",
  );
});

Deno.test("errandNotice - unknown status", () => {
  assertEquals(
    errandNotice({ status: "unknown", runner: "أحمد", item: "خبز" }, "eg"),
    null,
  );
  assertEquals(
    errandNotice({ status: "unknown", runner: "أحمد", item: "خبز" }, "sa"),
    null,
  );
});

Deno.test("errandNotice - null runner", () => {
  assertEquals(
    errandNotice({ status: "accepted", runner: null, item: "خبز" }, "eg"),
    "فرد من العيلة هيجيب خبز",
  );
  assertEquals(
    errandNotice({ status: "accepted", runner: null, item: "خبز" }, "sa"),
    "فرد من العيلة بيجيب خبز",
  );
  assertEquals(
    errandNotice({ status: "done", runner: null, item: "خبز" }, "eg"),
    "فرد من العيلة جاب خبز",
  );
  assertEquals(
    errandNotice({ status: "done", runner: null, item: "خبز" }, "sa"),
    "فرد من العيلة جاب خبز",
  );
});

Deno.test("errandNotice - null item", () => {
  assertEquals(
    errandNotice({ status: "accepted", runner: "أحمد", item: null }, "eg"),
    "أحمد هيجيب الطلب",
  );
  assertEquals(
    errandNotice({ status: "accepted", runner: "أحمد", item: null }, "sa"),
    "أحمد بيجيب الطلب",
  );
  assertEquals(
    errandNotice({ status: "unavailable", runner: "أحمد", item: null }, "eg"),
    "الطلب مش موجود دلوقتي",
  );
  assertEquals(
    errandNotice({ status: "unavailable", runner: "أحمد", item: null }, "sa"),
    "الطلب مو موجود الحين",
  );
});
