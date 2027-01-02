// «كريم يوديها»: the helper the customer named takes the appointment, and a reply that left two names is not auto-applied.
import { assert, assertEquals } from "jsr:@std/assert@1";
import { dayPlanYes } from "./dayPlanYes.ts";
import { execFamilyDay } from "./familyDayTool.ts";
import { appt, DAD, day, family, MOM } from "./familyDayFixture.ts";
import { freshContext } from "./validators.ts";

Deno.env.set("ZAD_FAMILY_MESH", "1");
const house = { appts: [appt("دكتور تيتا", "16:00", { kind: "medical", for_person: "تيتا", expected_cost: 600 })] };
const said = (taken_by: string) => ({ appointments: [{ title: "دكتور تيتا", at: "16:00", for_person: "تيتا", taken_by }] });

Deno.test("the named helper takes the appointment and is sent that part", async () => {
  const h = family(house);
  const shown = await h.plan(said("ماما"), "رتبلي يوم بكرة، ماما تودي تيتا للدكتور");
  assert(shown.includes("مع ماما زي ما قلت"), shown);
  await h.yes(shown, said("ماما"));
  assert(h.toldTo(MOM).includes("دكتور تيتا"), h.toldTo());
});

Deno.test("a named helper who is busy then is not given it, and the plan says so", async () => {
  const h = family(house);
  const busy = { ...said("ماما"), busy: [{ who: "ماما", from: "15:00", to: "18:00" }] };
  const shown = await h.plan(busy, "ماما تودي تيتا للدكتور، وهي مشغولة من ٣ لـ٦");
  assert(shown.includes("ماما ما ينفعش ياخد"), shown);
  assert(!shown.includes("مع ماما زي ما قلت"), shown);
});

Deno.test("«موافقة» after a reply naming two people is left to the model", async () => {
  const runs: Record<string, unknown>[] = [];
  const h = family({ ...house, runs });
  let key = "";
  await execFamilyDay(h.sb, DAD, { day, action: "plan", said: said("ماما") }, undefined, h.port, h.act, (d) => key = d.listKey);
  runs.push({ user_id: DAD, trigger: "chat", started_at: new Date().toISOString(), prompt_sizes: { day_plan: { day, plan_key: key, said: said("ماما"), after: "رتبلي" } } });
  const yes = (reply: string) =>
    dayPlanYes(h.sb, DAD, [{ role: "user", text: "رتبلي" }, { role: "assistant", text: reply }], { ...freshContext(DAD), said: "موافقة" }, h.act, h.port);
  assertEquals(await yes("ماما أو تيتا ممكن يودوها"), null);
  assertEquals(h.sentTo(), []);
  assert(await yes("ماما هتوديها، أبعتلها؟"));
  assert(h.sentTo().includes(MOM));
});

Deno.test("a recorded appointment saved under a kin word is the one said, and keeps its cost", async () => {
  const h = family({ appts: [{ id: "a1", title: "كشف الدكتور", kind: "personal", starts_at: "2026-12-30T17:00:00+02:00", user_id: "11111111-1111-4111-8111-111111111111", status: "upcoming", for_person: "مراتي", expected_cost: 600 }] });
  const r = await h.plan({ appointments: [{ title: "كشف الدكتور", at: "17:00", for_person: "مراتي" }] }, "مراتي عندها كشف الدكتور الساعة ٥");
  assert(!r.includes("تكلفة «كشف الدكتور»") && !r.includes("مش متسجّل عندي"), r);
});
