import { assert, assertEquals, assertStringIncludes } from "jsr:@std/assert@1";
import { asksWhatWasSaid, forgetSaid, pickSaid, saidBeforeBlock, type SaidRow, topicStems } from "./saidBefore.ts";

const NOW = Date.parse("2026-12-20T12:00:00Z");
const row = (id: string, at: string, role: string, text: string, user_id = "me") => ({ id, role, text, created_at: `${at}T10:00:00Z`, user_id });
const TALK = [
  row("1", "2026-06-02", "user", "السباك اللي صلح مطبخنا اسمه رامي ورقمه عند ماما"),
  row("2", "2026-06-02", "assistant", "تمام، حفظت رامي السباك."),
  row("3", "2026-08-10", "user", "قررنا ندخل البنت حضانة الياسمين من سبتمبر"),
  row("4", "2026-10-01", "user", "هنسافر دهب في إجازة نص السنة لو قدرنا نوفر ٦ آلاف"),
  row("5", "2026-12-01", "user", "صرفت ٥٠ لبن"),
  row("6", "2026-12-02", "user", "ضيف لبن وعيش"),
  row("7", "2026-12-19", "user", "الغسالة بتطلع صوت غريب"),
  row("8", "2026-06-03", "user", "السباك رامي بتاعهم غالي", "other"),
];

/** جدول واحد في الذاكرة بنفس معاني PostgREST المستعملة هنا. */
function db(rows = TALK, fail = false) {
  const left = [...rows];
  const sb = {
    from: () => {
      let out = left, removing = false, max = Infinity;
      // deno-lint-ignore no-explicit-any
      const q: any = {
        select: () => q,
        delete: () => (removing = true, q),
        eq: (c: string, v: string) => (out = out.filter((r) => (r as Record<string, string>)[c] === v), q),
        in: (_c: string, v: string[]) => (out = out.filter((r) => v.includes(r.id)), q),
        gte: (_c: string, v: string) => (out = out.filter((r) => r.created_at >= v), q),
        lt: (_c: string, v: string) => (out = out.filter((r) => r.created_at < v), q),
        ilike: (_c: string, v: string) => {
          const re = new RegExp("^" + v.replace(/%/g, "[\\s\\S]*").replace(/_/g, "[\\s\\S]") + "$", "i");
          return (out = out.filter((r) => re.test(r.text)), q);
        },
        order: () => (out = [...out].sort((a, b) => b.created_at.localeCompare(a.created_at)), q),
        limit: (n: number) => (max = n, q),
        then: (ok: (v: unknown) => unknown) => {
          if (fail) return ok({ data: null, error: { message: "down" } });
          if (removing) for (const r of out) left.splice(left.indexOf(r), 1);
          return ok({ data: out.slice(0, max), error: null });
        },
      };
      return q;
    },
  };
  // deno-lint-ignore no-explicit-any
  return { sb: sb as any, left };
}

Deno.test("سؤال عن كلام قديم بيتعرف، والأمر والتذكير لأ", () => {
  for (const yes of ["فاكر اسم السباك؟", "أنا قلتلك هنسافر فين؟", "انت نصحتني بإيه في الغسالة", "تتذكر وش قلت لك عن الحضانة", "فاكر لما حكيتلك على المدرسة"]) {
    assert(asksWhatWasSaid(yes), yes);
  }
  for (const no of ["زي ما قلتلك ضيف لبن", "فكرني أكلم أحمد", "صرفت ٥٠ قهوة", "إيه الباقي؟", "قلتلك شيل اللبن من القايمة", "تفتكر أشتري الغسالة؟"]) {
    assert(!asksWhatWasSaid(no), no);
  }
});

Deno.test("الكلام القديم بيرجع بأشكال الكلمة المختلفة، ومن كلامه هو بس", async () => {
  const ask = async (q: string) => await saidBeforeBlock(db().sb, "me", q, NOW);
  const plumber = await ask("فاكر السبّاك اللي قلتلك عليه؟");
  assertStringIncludes(plumber, "2026-06-02 العميل قال: «السباك اللي صلح مطبخنا اسمه رامي");
  assert(!plumber.includes("غالي"), "كلام حساب تاني");
  assertStringIncludes(await ask("قلتلك حضانتها اسمها إيه؟"), "الياسمين");
  assertStringIncludes(await ask("فاكر كنا هنسافر فين؟"), "دهب");
  assertStringIncludes(await ask("أنا قلتلك إيه امبارح؟"), "الغسالة");
  assert(!(await ask("أنا قلتلك إيه امبارح؟")).includes("لبن"));
});

Deno.test("اللي مش موجود بيتقال إنه مش موجود، والقراية الواقعة مابتقولش كده", async () => {
  assertStringIncludes(await saidBeforeBlock(db().sb, "me", "فاكر اسم الميكانيكي؟", NOW), "مفيش كلام محفوظ");
  assertEquals(await saidBeforeBlock(db(TALK, true).sb, "me", "فاكر اسم السباك؟", NOW), "");
  assertEquals(await saidBeforeBlock(db().sb, "me", "ضيف لبن", NOW), "");
});

Deno.test("الكلمة النادرة بتغلب المتكررة، والأسئلة القديمة نفسها مش إجابة", () => {
  const many: SaidRow[] = Array.from({ length: 30 }, (_, i) => row(`m${i}`, "2026-12-10", "user", "ضيف لبن"));
  const picked = pickSaid([...many, row("r", "2026-01-01", "user", "الدكتور منع اللبن عن حازم"), row("q", "2026-12-11", "user", "فاكر حازم واللبن؟")], topicStems("فاكر حازم واللبن؟"));
  assertEquals(picked.map((r) => r.id), ["r"]);
});

Deno.test("«انسى» بتمسح الكلام اللي فيه أغلب الملاحظة، ومابتمسحش بكلمة واحدة ولا من حساب تاني", async () => {
  const a = db();
  assertEquals(await forgetSaid(a.sb, "me", "العميل سباك المطبخ اسمه رامي"), 2); // كلامه ورد زاد عليه
  assertEquals(a.left.map((r) => r.id), ["3", "4", "5", "6", "7", "8"]);
  const b = db();
  assertEquals(await forgetSaid(b.sb, "me", "بيحب اللبن"), 0);
  assertEquals(b.left.length, TALK.length);
});
