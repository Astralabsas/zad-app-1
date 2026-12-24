import { assertEquals, assertStringIncludes } from "jsr:@std/assert@1";
import {
  assembleFamilyDigests,
  familyDigestEnabled,
  type FamilyDigestInput,
} from "./familyDigestWiring.ts";

const F = "fam";
const base: FamilyDigestInput = {
  members: [
    { id: "m-dad", family_id: F, user_id: "dad", role: "admin", alias: "بابا" },
    {
      id: "m-mom",
      family_id: F,
      user_id: "mom",
      role: "member",
      alias: "ماما",
    },
    { id: "m-kid", family_id: F, user_id: "kid", role: "child", alias: "سلمى" },
  ],
  householdMinors: [],
  chores: [
    {
      id: "c1",
      assigned_to: "m-kid",
      title: "ترتيب الأوضة",
      due_date: "2026-11-28",
      is_completed: false,
    },
    {
      id: "c2",
      assigned_to: "m-mom",
      title: "الغسيل",
      due_date: "2026-11-28",
      is_completed: false,
    },
    {
      id: "c3",
      assigned_to: "m-mom",
      title: "قديمة خلصت",
      due_date: "2026-11-20",
      is_completed: true,
    },
    {
      id: "c4",
      assigned_to: "m-mom",
      title: "بكرة",
      due_date: "2026-11-29",
      is_completed: false,
    },
  ],
  medicines: [
    {
      id: "d1",
      user_id: "mom",
      name: "دوا الضغط",
      remaining_quantity: 2,
      daily_dose_count: 1,
      is_private: true,
    },
    {
      id: "d2",
      user_id: "dad",
      name: "فيتامين",
      remaining_quantity: 2,
      daily_dose_count: 1,
      is_private: false,
    },
    {
      id: "d3",
      user_id: "dad",
      name: "كتير",
      remaining_quantity: 90,
      daily_dose_count: 1,
      is_private: false,
    },
  ],
  shares: [],
  today: "2026-11-28",
};
const of = (r: ReturnType<typeof assembleFamilyDigests>, u: string) =>
  r.find((d) => d.userId === u);

Deno.test("flag is closed unless explicitly on", () => {
  assertEquals(familyDigestEnabled(() => undefined), false);
  assertEquals(familyDigestEnabled(() => "0"), false);
  assertEquals(familyDigestEnabled(() => "on"), true);
});

Deno.test("child sees only own task: no medicines, no other member's items", () => {
  const d = of(assembleFamilyDigests(base), "kid")!;
  assertEquals(d.itemIds, ["chore:c1"]);
  assertEquals(d.body.includes("دوا"), false);
  assertEquals(d.body.includes("الغسيل"), false);
});

Deno.test("adult never sees another adult's private medicine, even though it is the last day", () => {
  const dad = of(assembleFamilyDigests(base), "dad")!;
  assertEquals(dad.body.includes("دوا الضغط"), false);
  assertStringIncludes(dad.body, "فيتامين");
  assertEquals(dad.itemIds.includes("med:d3"), false);
});

Deno.test("another adult's chore needs explicit tasks consent; guardian sees the child's chore", () => {
  const noConsent = assembleFamilyDigests(base);
  assertEquals(of(noConsent, "dad")!.itemIds.includes("chore:c2"), false);
  assertEquals(of(noConsent, "dad")!.itemIds.includes("chore:c1"), true);
  const granted = assembleFamilyDigests({
    ...base,
    shares: [{
      owner_id: "mom",
      viewer_id: "dad",
      scope: "tasks",
      status: "granted",
    }],
  });
  assertEquals(of(granted, "dad")!.itemIds.includes("chore:c2"), true);
  // الموافقة للمشاهد ده بس: ماما ماتشوفش مهام بابا بموافقة اتدّت لبابا
  assertEquals(of(granted, "mom")!.itemIds.includes("chore:c2"), true); // بتاعتها هي
});

Deno.test("pending / revoked / declined consent is not consent; consent is per viewer", () => {
  for (const status of ["pending", "revoked", "declined"]) {
    const r = assembleFamilyDigests({
      ...base,
      shares: [{ owner_id: "mom", viewer_id: "dad", scope: "tasks", status }],
    });
    assertEquals(of(r, "dad")!.itemIds.includes("chore:c2"), false, status);
  }
  const r = assembleFamilyDigests({
    ...base,
    members: [...base.members, {
      id: "m-aunt",
      family_id: F,
      user_id: "aunt",
      role: "member",
      alias: "عمتو",
    }],
    chores: [...base.chores, {
      id: "c9",
      assigned_to: "m-dad",
      title: "فاتورة النور",
      due_date: "2026-11-28",
      is_completed: false,
    }],
    shares: [{
      owner_id: "dad",
      viewer_id: "mom",
      scope: "tasks",
      status: "granted",
    }],
    budget: 10,
  });
  assertEquals(of(r, "mom")!.itemIds.includes("chore:c9"), true);
  assertEquals(of(r, "aunt")?.itemIds.includes("chore:c9") ?? false, false);
});

Deno.test("a household child with a linked account is treated as a minor", () => {
  const r = assembleFamilyDigests({
    ...base,
    members: base.members.map((m) =>
      m.user_id === "kid" ? { ...m, role: "member" } : m
    ),
    householdMinors: ["kid"],
  });
  assertEquals(of(r, "kid")!.itemIds, ["chore:c1"]);
});

Deno.test("members of other families never leak; empty digest means no notification", () => {
  const r = assembleFamilyDigests({
    ...base,
    members: [...base.members, {
      id: "m-x",
      family_id: "other",
      user_id: "x",
      role: "admin",
      alias: "غريب",
    }],
  });
  assertEquals(of(r, "x"), undefined);
  assertEquals(
    assembleFamilyDigests({ ...base, chores: [], medicines: [] }).length,
    0,
  );
});

Deno.test("attention budget caps non-critical lines; critical medicine goes beyond it", () => {
  const chores = Array.from(
    { length: 6 },
    (_, i) => ({
      id: `k${i}`,
      assigned_to: "m-mom",
      title: `م${i}`,
      due_date: "2026-11-28",
      is_completed: false,
    }),
  );
  const r = of(
    assembleFamilyDigests({
      ...base,
      chores,
      medicines: [{
        id: "z",
        user_id: "mom",
        name: "إنسولين",
        remaining_quantity: 1,
        daily_dose_count: 1,
        is_private: false,
      }],
      budget: 2,
    }),
    "mom",
  )!;
  assertEquals(r.itemIds.length, 3);
  assertEquals(r.itemIds.includes("med:z"), true);
});

// ── I/O: عميل مزيّف بيسجّل اللي اتكتب. مفيش شبكة. ──
// deno-lint-ignore no-explicit-any
function fakeSb(
  tables: Record<string, readonly any[]>,
  logged: Set<string>,
  updates: Array<Record<string, unknown>>,
  claims: Array<Record<string, unknown>> = [],
): any {
  const q = (rows: readonly unknown[]) => {
    const api: Record<string, unknown> = {};
    for (const m of ["select", "not", "in", "eq", "is", "order"]) api[m] = () => api;
    api.range = (from: number, to: number) => Promise.resolve({ data: rows.slice(from, to + 1), error: null });
    return api;
  };
  return {
    from(t: string) {
      if (t !== "zad_family_digest_log") return q(tables[t] ?? []);
      return {
        upsert: (row: { user_id: string; digest_date: string }) => ({
          select: () => {
            claims.push(row);
            const key = `${row.user_id}|${row.digest_date}`;
            const fresh = !logged.has(key);
            logged.add(key);
            return Promise.resolve({
              data: fresh ? [{ user_id: row.user_id }] : [],
              error: null,
            });
          },
        }),
        update: (patch: Record<string, unknown>) => {
          updates.push(patch);
          return { eq: () => ({ eq: () => Promise.resolve({ error: null }) }) };
        },
      };
    },
  };
}

Deno.test("runFamilyDigest: one push per member per day, second run sends nothing", async () => {
  const { runFamilyDigest } = await import("./familyDigestWiring.ts");
  const tables = {
    family_members: base.members,
    family_chores: base.chores,
    zad_pharmacy_items: base.medicines,
    zad_family_shares: [],
    zad_household_members: [],
  };
  const logged = new Set<string>();
  const pushed: string[] = [];
  const push = (u: string) => {
    pushed.push(u);
    return Promise.resolve("sent");
  };
  const now = new Date("2026-11-28T05:10:00Z");
  const first = await runFamilyDigest(fakeSb(tables, logged, []), push, now);
  assertEquals(first.sent, pushed.length);
  assertEquals(pushed.length >= 3, true);
  const again = await runFamilyDigest(fakeSb(tables, logged, []), push, now);
  assertEquals(again.sent, 0);
  assertEquals(pushed.length, first.sent);
});

Deno.test("runFamilyDigest: the claim stores the same title and body that are pushed, per member", async () => {
  const { runFamilyDigest } = await import("./familyDigestWiring.ts");
  const tables = {
    family_members: base.members,
    family_chores: base.chores,
    zad_pharmacy_items: base.medicines,
    zad_family_shares: [],
    zad_household_members: [],
  };
  const claims: Array<Record<string, unknown>> = [];
  const pushed: Array<{ user: string; title: string; body: string }> = [];
  await runFamilyDigest(
    fakeSb(tables, new Set(), [], claims),
    (user, title, body) => {
      pushed.push({ user, title, body });
      return Promise.resolve("sent");
    },
    new Date("2026-11-28T05:10:00Z"),
  );
  assertEquals(
    claims.map((c) => ({ user: c.user_id, title: c.title, body: c.body })),
    pushed,
  );
  const kid = claims.find((c) => c.user_id === "kid")!;
  assertEquals(String(kid.body).includes("دوا"), false);
});

Deno.test("runFamilyDigest: a family with a single account gets nothing and reads nothing more", async () => {
  const { runFamilyDigest } = await import("./familyDigestWiring.ts");
  const solo = [{
    id: "m1",
    family_id: "solo",
    user_id: "u1",
    role: "admin",
    alias: "أنا",
  }];
  const pushed: string[] = [];
  const r = await runFamilyDigest(
    fakeSb({ family_members: solo }, new Set(), []),
    (u) => {
      pushed.push(u);
      return Promise.resolve("sent");
    },
  );
  assertEquals(r, { families: 0, recipients: 0, sent: 0, skipped: 0 });
  assertEquals(pushed.length, 0);
});
