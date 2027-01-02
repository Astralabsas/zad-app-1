import { assert, assertEquals } from "jsr:@std/assert@1";
import { courseButton, type CourseDeps, courseText, parseCourseCallback, parseCourseDays, parseDoseTimesReply, startCourse } from "./medicineCourse.ts";

Deno.test("dose times and durations", () => {
  assertEquals(parseDoseTimesReply("٨ الصبح و٨ بالليل"), "08:00,20:00");
  assertEquals(parseDoseTimesReply("الساعة ٣ العصر"), "15:00");
  assertEquals(parseDoseTimesReply("14:30"), "14:30");
  assertEquals(parseDoseTimesReply("اشتريت ٣ كيلو رز"), null);
  assertEquals(parseDoseTimesReply("بعد الغدا"), null);
  assertEquals(
    ["أسبوع", "أسبوعين", "١٠ أيام", "شهر", "لمدة ٣ شهور", "14"].map(parseCourseDays),
    [7, 14, 10, 30, 90, 14],
  );
  assertEquals([parseCourseDays("مش عارف"), parseCourseDays("0")], [null, null]);
});

/** صف pending واحد في الذاكرة: كل سلسلة supabase بترجّعه. */
function fake() {
  const row = { id: "11111111-1111-1111-1111-111111111111", status: "pending", expires_at: "2999-01-01", input: {} as Record<string, unknown> };
  const chain = (result: () => unknown): unknown =>
    new Proxy({}, {
      get: (_t, k) => {
        if (k === "then") return (ok: (v: unknown) => void) => ok({ data: result(), error: null });
        return (arg?: Record<string, unknown>) => {
          if (k === "insert" || (k === "update" && arg?.input)) row.input = arg!.input as Record<string, unknown>;
          if (k === "update" && arg?.status === "confirmed") row.status = "confirmed";
          if (k === "single" || k === "maybeSingle") return chain(() => row);
          if (k === "order") return chain(() => row.status === "pending" ? [row] : []);
          return chain(result);
        };
      },
    });
  const calls: Record<string, unknown>[] = [];
  const asked: Array<{ text: string; buttons: string[] }> = [];
  const deps: CourseDeps = {
    sb: { from: () => chain(() => null) } as unknown as CourseDeps["sb"],
    userId: "u",
    chatId: 1,
    exec: (_tool, input) => (calls.push(input), Promise.resolve({ ok: true })),
    ask: (text, kb) => Promise.resolve(asked.push({ text, buttons: (kb ?? []).flat().map((b) => b.callback_data ?? "") })),
    say: () => Promise.resolve(),
  };
  return { deps, row, calls, asked };
}

Deno.test("times, then the two buttons: دايم for the first medicine, لمدة for the second", async () => {
  const { deps, row, calls, asked } = fake();
  await startCourse(deps, ["ضغط", "مضاد"], { for_member_id: "m" });
  assert(asked[0].text.includes("بياخده إمتى"));
  assertEquals(await courseText(deps, "عايز أسجل مصروف"), false);
  assertEquals(await courseText(deps, "٨ الصبح"), true);
  assertEquals(asked[1].buttons.map((b) => parseCourseCallback(b)?.kind), ["permanent", "period"]);
  await courseButton(deps, { pendingId: row.id, kind: "permanent" });
  assertEquals(calls[0], { name: "ضغط", for_member_id: "m", dose_times: "08:00", times_explicit: true, is_recurring: true });
  await courseText(deps, "٩ بالليل");
  await courseButton(deps, { pendingId: row.id, kind: "period" });
  assertEquals(await courseText(deps, "أسبوع"), true);
  assertEquals(calls[1], { name: "مضاد", for_member_id: "m", dose_times: "21:00", times_explicit: true, is_recurring: false, course_days: 7 });
  assertEquals(row.status, "confirmed");
});
