import { assertEquals } from "jsr:@std/assert@1";
import { opsApproval, OpsAction, OpsPolicy } from "./opsApproval.ts";

const policy: OpsPolicy = {
  autoLimitEgp: 100,
  approverIds: ["user_admin", "user_spouse"],
};

Deno.test("Rule 1: reminder for oneself is ok", () => {
  const action: OpsAction = {
    kind: "reminder",
    forUserId: "user_a",
    byUserId: "user_a",
  };
  assertEquals(opsApproval(action, policy), { ok: true });
});

Deno.test("Rule 2: amount NaN is not ok", () => {
  const action: OpsAction = {
    kind: "purchase",
    amountEgp: NaN,
    forUserId: "user_a",
    byUserId: "user_a",
  };
  assertEquals(opsApproval(action, policy), {
    ok: false,
    approverIds: ["user_admin", "user_spouse"],
    why: "المبلغ مش واضح",
  });
});

Deno.test("Rule 2: amount negative is not ok", () => {
  const action: OpsAction = {
    kind: "purchase",
    amountEgp: -10,
    forUserId: "user_a",
    byUserId: "user_a",
  };
  assertEquals(opsApproval(action, policy), {
    ok: false,
    approverIds: ["user_admin", "user_spouse"],
    why: "المبلغ مش واضح",
  });
});

Deno.test("Rule 3: purchase > limit with payerId (not self)", () => {
  const action: OpsAction = {
    kind: "purchase",
    amountEgp: 150,
    forUserId: "user_a",
    byUserId: "user_a",
    payerId: "user_spouse",
  };
  assertEquals(opsApproval(action, policy), {
    ok: false,
    approverIds: ["user_spouse"],
    why: "فوق حد الصرف التلقائي",
  });
});

Deno.test("Rule 3: purchase > limit with payerId (self) falls back", () => {
  const action: OpsAction = {
    kind: "purchase",
    amountEgp: 150,
    forUserId: "user_a",
    byUserId: "user_a",
    payerId: "user_a",
  };
  assertEquals(opsApproval(action, policy), {
    ok: false,
    approverIds: ["user_admin", "user_spouse"],
    why: "فوق حد الصرف التلقائي",
  });
});

Deno.test("Rule 3: purchase > limit without payerId", () => {
  const action: OpsAction = {
    kind: "purchase",
    amountEgp: 150,
    forUserId: "user_a",
    byUserId: "user_a",
  };
  assertEquals(opsApproval(action, policy), {
    ok: false,
    approverIds: ["user_admin", "user_spouse"],
    why: "فوق حد الصرف التلقائي",
  });
});

Deno.test("Rule 3: purchase == limit is ok", () => {
  const action: OpsAction = {
    kind: "purchase",
    amountEgp: 100,
    forUserId: "user_a",
    byUserId: "user_a",
  };
  assertEquals(opsApproval(action, policy), { ok: true });
});

Deno.test("Rule 4: errand for someone else is not ok", () => {
  const action: OpsAction = {
    kind: "errand",
    forUserId: "user_b",
    byUserId: "user_a",
  };
  assertEquals(opsApproval(action, policy), {
    ok: false,
    approverIds: ["user_b"],
    why: "لازم صاحبه يوافق",
  });
});

Deno.test("Rule 4: occasion_task for someone else is not ok", () => {
  const action: OpsAction = {
    kind: "occasion_task",
    forUserId: "user_b",
    byUserId: "user_a",
  };
  assertEquals(opsApproval(action, policy), {
    ok: false,
    approverIds: ["user_b"],
    why: "لازم صاحبه يوافق",
  });
});

Deno.test("Rule 5: errand for self is ok", () => {
  const action: OpsAction = {
    kind: "errand",
    forUserId: "user_a",
    byUserId: "user_a",
  };
  assertEquals(opsApproval(action, policy), { ok: true });
});

Deno.test("Rule 5: reminder for someone else is ok", () => {
  const action: OpsAction = {
    kind: "reminder",
    forUserId: "user_b",
    byUserId: "user_a",
  };
  assertEquals(opsApproval(action, policy), { ok: true });
});

Deno.test("No self-approval: byUserId is never in approverIds", () => {
  const action: OpsAction = {
    kind: "purchase",
    amountEgp: 150,
    forUserId: "user_admin",
    byUserId: "user_admin",
  };
  const result = opsApproval(action, policy);
  if (!result.ok) {
    assertEquals(result.approverIds.includes("user_admin"), false);
    assertEquals(result.approverIds, ["user_spouse"]);
  } else {
    throw new Error("Should not be ok");
  }
});

Deno.test("Duplicates are removed, order kept", () => {
  const action: OpsAction = {
    kind: "purchase",
    amountEgp: -1,
    forUserId: "user_a",
    byUserId: "user_a",
  };
  const customPolicy: OpsPolicy = {
    autoLimitEgp: 100,
    approverIds: ["B", "A", "B"],
  };
  const result = opsApproval(action, customPolicy);
  if (!result.ok) {
    assertEquals(result.approverIds, ["B", "A"]);
  } else {
    throw new Error("Should not be ok");
  }
});
