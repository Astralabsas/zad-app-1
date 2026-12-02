// «أيوه رحت»: الميعاد بيتكتب done من الباب بس، ولو لسه upcoming.
import { assertEquals, assertStringIncludes } from "jsr:@std/assert@1";
import { confirmAppointmentAttended } from "./appointmentDoor.ts";
import { DIRECT_INGRESS_TOOLS, NO_SNAPSHOT_INGRESS_TOOLS } from "../zad-brain/ingressTools.ts";

function fake(status: string, moment = "appointment_went_check", owner = "u1", recurrence = "once") {
  const intents: Array<Record<string, unknown>> = [];
  const tables: Record<string, Array<Record<string, unknown>>> = {
    zad_voice_moments: [{ id: "m1", user_id: owner, moment, facts: { appointment_id: "a1", starts_at: "2026-12-01T10:00:00+00:00" } }],
    zad_appointments: [{ id: "a1", user_id: owner, title: "دكتور", status, recurrence }],
  };
  const sb = {
    from: (table: string) => {
      const filters: Array<[string, unknown]> = [];
      const q = {
        select: () => q,
        eq: (c: string, v: unknown) => { filters.push([c, v]); return q; },
        maybeSingle: () => Promise.resolve({ data: tables[table].find((r) => filters.every(([c, v]) => r[c] === v)) ?? null }),
      };
      return q;
    },
    rpc: (name: string, args: { p_intent: Record<string, unknown> }) => {
      intents.push({ rpc: name, ...args.p_intent });
      return Promise.resolve({ data: { ok: true }, error: null });
    },
  };
  // deno-lint-ignore no-explicit-any
  return { sb: sb as any, intents };
}

Deno.test("upcoming ⇒ done through the one door", async () => {
  const { sb, intents } = fake("upcoming");
  assertStringIncludes(await confirmAppointmentAttended(sb, "u1", "m1"), "تم");
  assertEquals(intents.length, 1);
  assertEquals(intents[0].rpc, "zad_commit_intent");
  assertEquals(intents[0].kind, "appointment.updated");
  assertEquals(intents[0].payload, { item_id: "a1", patch: { status: "done" } });
});

Deno.test("recurring ⇒ that occurrence is confirmed, never the series marked done", async () => {
  const { sb, intents } = fake("upcoming", "appointment_went_check", "u1", "weekly");
  assertStringIncludes(await confirmAppointmentAttended(sb, "u1", "m1"), "المرة دي");
  assertEquals(intents.length, 1);
  assertEquals(intents[0].kind, "appointment.occurrence_confirmed");
  assertEquals(intents[0].payload, { item_id: "a1", occurrence_at: "2026-12-01T10:00:00+00:00" });
});

Deno.test("done, cancelled, another user's or another kind of moment ⇒ nothing is written", async () => {
  for (const f of [fake("done"), fake("cancelled"), fake("upcoming", "appointment_went_check", "u2"), fake("upcoming", "appointment_soon")]) {
    await confirmAppointmentAttended(f.sb, "u1", "m1");
    assertEquals(f.intents.length, 0);
  }
});

Deno.test("the bot can reach it by agent_execute", () => {
  assertEquals(DIRECT_INGRESS_TOOLS.has("confirm_appointment_attended"), true);
  assertEquals(NO_SNAPSHOT_INGRESS_TOOLS.has("confirm_appointment_attended"), true);
});

Deno.test("a minor's appointment (E29-3): only a confirmation through the door, from the asked adult's own moment", async () => {
  const { sb, intents } = fake("upcoming", "child_appointment_check");
  assertStringIncludes(await confirmAppointmentAttended(sb, "u1", "m1"), "راح ميعاد");
  assertEquals(intents.length, 1);
  assertEquals(intents[0].kind, "appointment.occurrence_confirmed");
  assertEquals(intents[0].payload, { item_id: "a1", occurrence_at: "2026-12-01T10:00:00+00:00" });
  const other = fake("upcoming", "child_appointment_check", "u2");
  await confirmAppointmentAttended(other.sb, "u1", "m1");
  assertEquals(other.intents.length, 0);
});
