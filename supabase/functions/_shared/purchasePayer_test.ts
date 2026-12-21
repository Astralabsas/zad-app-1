import { assertEquals } from "jsr:@std/assert@1";
import { pickPayer } from "./purchasePayer.ts";

Deno.test("pickPayer - Rule 2: NaN and 0 amount", () => {
  const cands = [{
    userId: "u1",
    holdsMoney: true,
    minor: false,
    headroomEgp: 1000,
  }];
  assertEquals(pickPayer(NaN, cands, "u1"), {
    payerId: null,
    why: "المبلغ مش واضح",
  });
  assertEquals(pickPayer(0, cands, "u1"), {
    payerId: null,
    why: "المبلغ مش واضح",
  });
  assertEquals(pickPayer(-10, cands, "u1"), {
    payerId: null,
    why: "المبلغ مش واضح",
  });
});

Deno.test("pickPayer - Rule 3: Largest headroom and tie-break", () => {
  const cands = [
    { userId: "u1", holdsMoney: true, minor: false, headroomEgp: 200 },
    { userId: "u2", holdsMoney: true, minor: false, headroomEgp: 300 },
    { userId: "u3", holdsMoney: true, minor: false, headroomEgp: 300 },
  ];
  // Pick largest (u2)
  assertEquals(pickPayer(100, cands, "u1"), {
    payerId: "u2",
    why: "ماسك فلوس البيت وفي ميزانيته",
  });
  // Tie-break (u2 comes before u3)
  assertEquals(pickPayer(100, cands, "u1"), {
    payerId: "u2",
    why: "ماسك فلوس البيت وفي ميزانيته",
  });
});

Deno.test("pickPayer - Rule 4: Holder exists but insufficient headroom", () => {
  const cands = [
    { userId: "u1", holdsMoney: true, minor: false, headroomEgp: 50 },
    { userId: "u2", holdsMoney: true, minor: false, headroomEgp: null },
  ];
  assertEquals(pickPayer(100, cands, "u3"), {
    payerId: "u1",
    why: "ماسك فلوس البيت بس الميزانية مش مكفية",
  });
});

Deno.test("pickPayer - Rule 5: No holders, requester is adult", () => {
  const cands = [
    { userId: "u1", holdsMoney: false, minor: false, headroomEgp: 1000 },
  ];
  assertEquals(pickPayer(100, cands, "u1"), {
    payerId: "u1",
    why: "مفيش حد ماسك الفلوس",
  });
});

Deno.test("pickPayer - Rule 6: No holders, requester is minor or missing", () => {
  const cands = [
    { userId: "m1", holdsMoney: false, minor: true, headroomEgp: 1000 },
    { userId: "a1", holdsMoney: false, minor: false, headroomEgp: 1000 },
  ];
  // Requester is minor
  assertEquals(pickPayer(100, cands, "m1"), {
    payerId: null,
    why: "محتاج حد يدفع",
  });
  // Requester not in list
  assertEquals(pickPayer(100, cands, "u2"), {
    payerId: null,
    why: "محتاج حد يدفع",
  });
});

Deno.test("pickPayer - Rule 1: Minor never picked even if holdsMoney", () => {
  const cands = [
    { userId: "m1", holdsMoney: true, minor: true, headroomEgp: 1000 },
    { userId: "a1", holdsMoney: false, minor: false, headroomEgp: 10 },
  ];
  // m1 is ignored despite being a holder with enough money. 
  // a1 is not a holder, so Rule 5 applies if a1 is requester.
  assertEquals(pickPayer(100, cands, "a1"), {
    payerId: "a1",
    why: "مفيش حد ماسك الفلوس",
  });
  // If requester is minor m1, Rule 6 applies.
  assertEquals(pickPayer(100, cands, "m1"), {
    payerId: null,
    why: "محتاج حد يدفع",
  });
});
