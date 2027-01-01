import { assert, assertEquals, assertThrows } from "jsr:@std/assert@1";
import {
  ERRAND_WORDS,
  errandKeyboard,
  errandPaidFromKeyboard,
  type ErrandRole,
  isErrandCancelReply,
  parseErrandAmount,
  parseErrandCallback,
} from "./errandTelegram.ts";

const enc = new TextEncoder();
const UUID = "12345678-1234-1234-1234-123456789abc";

Deno.test("errandKeyboard - الشكل العام والزرارين الافتراضيين", () => {
  const kb = errandKeyboard("123");
  assertEquals(kb.inline_keyboard.length, 1);
  assertEquals(kb.inline_keyboard[0].length, 2);
  assertEquals(kb.inline_keyboard[0][0].text, "هعملها");
  assertEquals(kb.inline_keyboard[0][0].callback_data, "er:123:a");
  assertEquals(kb.inline_keyboard[0][1].text, "مش هقدر");
  assertEquals(kb.inline_keyboard[0][1].callback_data, "er:123:d");
});

Deno.test("errandKeyboard - runner buttons per status", () => {
  for (const status of ["pending", "delivered"]) {
    assertEquals(errandKeyboard(UUID, { status, role: "runner" }), {
      inline_keyboard: [[
        { text: ERRAND_WORDS.accept, callback_data: `er:${UUID}:a` },
        { text: ERRAND_WORDS.decline, callback_data: `er:${UUID}:d` },
      ]],
    });
  }
  assertEquals(errandKeyboard(UUID, { status: "accepted", role: "runner" }), {
    inline_keyboard: [[
      { text: ERRAND_WORDS.bought, callback_data: `er:${UUID}:b` },
      { text: ERRAND_WORDS.unavailable, callback_data: `er:${UUID}:u` },
    ]],
  });
  for (const status of ["alt_accepted", "approval_declined"]) {
    assertEquals(errandKeyboard(UUID, { status, role: "runner" }), {
      inline_keyboard: [[
        { text: ERRAND_WORDS.bought, callback_data: `er:${UUID}:b` },
      ]],
    });
  }
  for (
    const status of [
      "alt_proposed",
      "awaiting_approval",
      "done",
      "unavailable",
      "declined",
      "expired",
    ]
  ) {
    assertEquals(errandKeyboard(UUID, { status, role: "runner" }), {
      inline_keyboard: [],
    });
  }
});

Deno.test("errandKeyboard - asker buttons per status", () => {
  assertEquals(
    errandKeyboard(UUID, { status: "alt_proposed", role: "asker" }),
    {
      inline_keyboard: [[
        { text: ERRAND_WORDS.altYes, callback_data: `er:${UUID}:ly` },
        { text: ERRAND_WORDS.altNo, callback_data: `er:${UUID}:ln` },
      ]],
    },
  );
  for (
    const status of [
      "pending",
      "accepted",
      "awaiting_approval",
      "done",
      "unavailable",
    ]
  ) {
    assertEquals(errandKeyboard(UUID, { status, role: "asker" }), {
      inline_keyboard: [],
    });
  }
});

Deno.test("errandKeyboard - approver buttons per status", () => {
  assertEquals(
    errandKeyboard(UUID, { status: "awaiting_approval", role: "approver" }),
    {
      inline_keyboard: [[
        { text: ERRAND_WORDS.approve, callback_data: `er:${UUID}:py` },
        { text: ERRAND_WORDS.reject, callback_data: `er:${UUID}:pn` },
      ]],
    },
  );
  for (const status of ["pending", "accepted", "alt_proposed", "done"]) {
    assertEquals(errandKeyboard(UUID, { status, role: "approver" }), {
      inline_keyboard: [],
    });
  }
});

Deno.test("errandPaidFromKeyboard - with and without house money", () => {
  assertEquals(errandPaidFromKeyboard(UUID, true), {
    inline_keyboard: [[
      { text: ERRAND_WORDS.own, callback_data: `er:${UUID}:bo` },
      { text: ERRAND_WORDS.house, callback_data: `er:${UUID}:bh` },
    ]],
  });
  assertEquals(errandPaidFromKeyboard(UUID, false), {
    inline_keyboard: [[
      { text: ERRAND_WORDS.own, callback_data: `er:${UUID}:bo` },
    ]],
  });
});

Deno.test("all callback_data for a 36-char UUID stay under 64 bytes", () => {
  const roles: ErrandRole[] = ["runner", "asker", "approver"];
  const statuses = [
    "pending",
    "delivered",
    "accepted",
    "alt_proposed",
    "alt_accepted",
    "awaiting_approval",
    "approval_declined",
    "done",
    "unavailable",
    "declined",
    "expired",
  ];
  for (const role of roles) {
    for (const status of statuses) {
      for (const row of errandKeyboard(UUID, { status, role }).inline_keyboard) {
        for (const btn of row) {
          assert(enc.encode(btn.callback_data).length <= 64, btn.callback_data);
        }
      }
    }
  }
  for (const row of errandPaidFromKeyboard(UUID, true).inline_keyboard) {
    for (const btn of row) {
      assert(enc.encode(btn.callback_data).length <= 64, btn.callback_data);
    }
  }
});

Deno.test("parseErrandCallback - round-trip for all 10 codes", () => {
  assertEquals(parseErrandCallback("er:abc:a"), {
    id: "abc",
    action: "accept",
    accept: true,
  });
  assertEquals(parseErrandCallback("er:abc:d"), {
    id: "abc",
    action: "decline",
    accept: false,
  });
  assertEquals(parseErrandCallback("er:abc:b"), { id: "abc", action: "bought" });
  assertEquals(parseErrandCallback("er:abc:bo"), {
    id: "abc",
    action: "bought_own",
  });
  assertEquals(parseErrandCallback("er:abc:bh"), {
    id: "abc",
    action: "bought_house",
  });
  assertEquals(parseErrandCallback("er:abc:u"), {
    id: "abc",
    action: "unavailable",
  });
  assertEquals(parseErrandCallback("er:abc:ly"), {
    id: "abc",
    action: "alt_accept",
    ok: true,
  });
  assertEquals(parseErrandCallback("er:abc:ln"), {
    id: "abc",
    action: "alt_refuse",
    ok: false,
  });
  assertEquals(parseErrandCallback("er:abc:py"), {
    id: "abc",
    action: "approve",
    ok: true,
  });
  assertEquals(parseErrandCallback("er:abc:pn"), {
    id: "abc",
    action: "approve_decline",
    ok: false,
  });
});

Deno.test("parseErrandCallback - rejects malformed inputs", () => {
  assertEquals(parseErrandCallback("er::a"), null);
  assertEquals(parseErrandCallback("er:x:z"), null);
  assertEquals(parseErrandCallback("xx:1:a"), null);
  assertEquals(parseErrandCallback("er:1:a:extra"), null);
  assertEquals(parseErrandCallback(""), null);
  assertEquals(parseErrandCallback("er:abcxa"), null);
});

Deno.test("errandKeyboard - throws on empty or too-long id", () => {
  assertThrows(() => errandKeyboard(""));
  assertThrows(() => errandKeyboard("a".repeat(70)));
  assertThrows(() => errandKeyboard("a".repeat(59)));
  assertThrows(() => errandPaidFromKeyboard(""));
  assertThrows(() => errandPaidFromKeyboard("a".repeat(70)));
});

Deno.test("parseErrandAmount and isErrandCancelReply", () => {
  assertEquals(parseErrandAmount("٤٥"), 45);
  assertEquals(parseErrandAmount("35.5"), 35.5);
  assertEquals(parseErrandAmount("35 جنيه"), 35);
  assertEquals(parseErrandAmount("0"), null);
  assertEquals(parseErrandAmount("-5"), null);
  assertEquals(parseErrandAmount("−5"), null);
  assertEquals(parseErrandAmount("اشتريت حاجات كتير النهارده بـ 35 جنيه من السوبرماركت"), null);
  assertEquals(parseErrandAmount(""), null);

  assertEquals(isErrandCancelReply("إلغاء"), true);
  assertEquals(isErrandCancelReply("الغاء"), true);
  assertEquals(isErrandCancelReply("لأ"), true);
  assertEquals(isErrandCancelReply("لا"), true);
  assertEquals(isErrandCancelReply("مش دلوقتي"), true);
  assertEquals(isErrandCancelReply("cancel"), true);
  assertEquals(isErrandCancelReply("45"), false);
  assertEquals(isErrandCancelReply("هات لبن"), false);
});
