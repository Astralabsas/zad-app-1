import { assert, assertEquals } from "jsr:@std/assert@1";
import { inDialect } from "../_shared/gulfWording.ts";
import { fixSaidWeekday, keepStated, statedAppointment } from "./clearAppointment.ts";
import { unbackedReminderClaim } from "./specialists.ts";

// Tuesday 10 March 2026, 08:00, +02:00.
const now = { date: "2026-03-10", time: "08:00", utc_offset: "+02:00", time_zone: "Africa/Cairo" };
const read = (words: string) => {
  const a = statedAppointment(words, now);
  return a && `${a.title} @ ${new Date(Date.parse(a.starts_at) + 2 * 3_600_000).toISOString().slice(8, 16).replace("T", " ")}`;
};

Deno.test("clearly stated appointments", () => {
  const cases: [string, string][] = [
    ["عندي امتحان يوم الاتنين من ١٠ لـ١٢ في الجامعة", "امتحان @ 16 10:00"],
    ["عندي امتحان بكرة من ١٠ لـ١٢", "امتحان @ 11 10:00"],
    ["يوم الخميس عندي اجتماع من ١ لـ٣", "اجتماع @ 12 13:00"],
    ["عندي مقابلة شغل يوم الاتنين الساعة ١ الضهر، ومش عايزة حد في البيت يعرف", "stop"],
    ["عندي مقابلة شغل يوم الاتنين الساعة ١ الضهر", "مقابلة شغل @ 16 13:00"],
    ["عندي دكتور أسنان يوم الخميس الساعة ١١ الصبح", "دكتور أسنان @ 12 11:00"],
    ["ورايا مشوار للبنك بعد بكرة الساعة ٩ الصبح", "مشوار للبنك @ 12 09:00"],
    ["معادي مع الدكتور بكرة الساعة ٥ العصر", "الدكتور @ 11 17:00"],
    ["أنا عندي محاضرة بكرا الساعة ٨", "محاضرة @ 11 08:00"],
    ["عندي كشف يوم السبت ٧ بالليل", "stop"],
    ["عندي كشف يوم السبت الساعة ٧ بالليل", "كشف @ 14 19:00"],
    ["عندي اجتماع بكرة الساعة ٣ بعد الضهر", "اجتماع @ 11 15:00"],
    ["عندي مشوار ع غدا الساعة ١ الضهر", "stop"],
    ["عندي تمرين بكرة من ٦ لـ٨ بالليل", "تمرين @ 11 18:00"],
    ["عندي امتحان يوم التلات من ١٠ لـ١٢", "امتحان @ 10 10:00"],
  ];
  for (const [words, want] of cases) assertEquals(read(words), want === "stop" ? null : want, words);
});

Deno.test("traps: nothing is written without the model", () => {
  for (
    const words of [
      "عندي امتحان يوم الاتنين من ١٠ لـ١٢؟",
      "عندي اجتماع بكرة الساعة ١٠ الصبح فكرني قبلها بساعة",
      "عندي امتحان يوم الاتنين الساعة كام",
      "هو عندي ميعاد بكرة الساعة ٥ العصر ولا لأ",
      "لو عندي امتحان بكرة الساعة ١٠ صحيني",
      "يمكن عندي اجتماع بكرة الساعة ١٠",
      "كان عندي امتحان يوم الاتنين من ١٠ لـ١٢",
      "عندي امتحان امبارح الساعة ١٠ الصبح",
      "خلصت، عندي امتحان بكرة الساعة ١٠",
      "معنديش امتحان بكرة الساعة ١٠",
      "عندي ميعاد بكرة الساعة ٥ العصر اتلغى",
      "عندي ميعاد الدكتور اتأجل لبكرة الساعة ٥ العصر",
      "ابني عنده امتحان بكرة الساعة ١٠",
      "عندي مشوار لماما بكرة الساعة ١٠ الصبح",
      "عندي ميعاد دكتور لابني بكرة الساعة ٥ العصر",
      "بنتي عندها تمرين وعندي شغل بكرة الساعة ٥ العصر",
      "عندي تمرين كل يوم اتنين الساعة ٧ بالليل",
      "عندي محاضرة كل خميس الساعة ١٠",
      "عندي امتحان الأسبوع الجاي يوم الاتنين الساعة ١٠",
      "عندي امتحان يوم ١٥ مارس الساعة ١٠",
      "عندي امتحان يوم الاتنين",
      "عندي امتحان الساعة ١٠",
      "عندي امتحان النهارده الساعة ١٠",
      "عندي امتحان يوم الاتنين أو التلات الساعة ١٠",
      "عندي امتحان بكرة الساعة ١٠ أو ١١",
      "عندي ميعاد بكرة الساعة ٥",
      "عندي شيفت بكرة من ١٠ لـ٦",
      "عندي اجتماع بكرة قبل الساعة ١٠",
      "عندي ٣ عيال وبشتغل يوم الاحد الساعة ٩ الصبح",
      "عندي لحمة في الفريزر من بكرة الساعة ١٠ الصبح",
      "اشتريت امتحان بكرة الساعة ١٠",
      "التلاجة عطلت والفني مش هييجي غير يوم الاتنين بين ١٢ و٣ العصر",
    ]
  ) assertEquals(statedAppointment(words, now), null, words);
});

const run = async (wrote: boolean, done: string[] = [], clash: string | null = null) => {
  const written: unknown[] = [];
  const reply = await keepStated({
    words: "عندي امتحان بكرة من ١٠ لـ١٢", now, done,
    write: (tool, input) => (written.push([tool, input]), Promise.resolve({ wrote })),
    conflicts: () => Promise.resolve(clash ? [{ kind: "clash", text: clash, say: clash }] : []),
  });
  return { reply, written };
};

Deno.test("written once, asked on a clash, never twice", async () => {
  const ok = await run(true);
  assertEquals(ok.written.length, 1);
  assert(ok.reply?.includes("«امتحان»") && ok.reply.includes("الأربعاء"), ok.reply!);
  for (const tool of ["add_appointment", "update_appointment", "bundle"]) assertEquals((await run(true, [tool])).written, []);
  const clash = await run(false, [], "في نفس الوقت تقريباً فيه «شغل»");
  assert(clash.reply?.startsWith("لسه ماسجّلتش"), clash.reply!);
  assertEquals((await run(false)).reply, null);
  for (const reply of [ok.reply!, clash.reply!]) assert(!/ماسجّلتش|هفكّرك|أسيبه|وقت تاني|لسه/.test(inDialect(reply, "SA")), inDialect(reply, "SA"));
});

Deno.test("a weekday the model made up becomes the stored one", () => {
  const moved = [{ tool: "add_appointment", new: { starts_at: "2026-03-16T11:00:00Z", model_starts_at: "2026-03-18T11:00:00Z" } }];
  const said = "عندي مقابلة يوم الاتنين الساعة ١ الضهر";
  const fix = (reply: string, mutations = moved) => fixSaidWeekday(reply, said, mutations, "Africa/Cairo");
  assertEquals(fix("سجلتها لك يوم الأربعاء ١:٠٠ الضهر"), "سجلتها لك يوم الإثنين ١:٠٠ الضهر");
  assertEquals(fix("يوم الاتنين، مش الأربع"), "يوم الاتنين، مش الإثنين");
  assertEquals(fix("الحد الأقصى الاتنين"), "الحد الأقصى الاتنين");
  const right = [{ tool: "add_appointment", new: { starts_at: "2026-03-16T11:00:00Z", model_starts_at: "2026-03-16T11:00:00Z" } }];
  assertEquals(fix("وإجازتك يوم الجمعة", right), "وإجازتك يوم الجمعة");
});

Deno.test("a saved appointment claimed with no write", () => {
  assert(unbackedReminderClaim("الفني جاي يوم الاتنين", "تمام، حطيت لك ميعاد الفني يوم الاتنين"));
  assert(unbackedReminderClaim("عندي ميعاد دكتور بكرة", "حجزت لك"));
  assert(!unbackedReminderClaim("الفني جاي يوم الاتنين", "ماحطيتش لك ميعاد لسه"));
  assert(!unbackedReminderClaim("عايز أوفر للعيد", "حجزت لك ٥٠٠ من المتاح"));
});
