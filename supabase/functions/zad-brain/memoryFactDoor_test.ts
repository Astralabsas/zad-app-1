// 3.4/3.7: الحقيقة المصحّحة أو المحذوفة مابترجعش للبرومبت. العقل بيقرا zad_memory_live_notes بس (صف واحد بنص واحد)،
// فالضمان في الباب: التصحيح بيعدّل نفس الصف والمسح بيشيله، والمجمّدة مابتتكتبش فوقها. التست ده بيثبّت ده في الميجريشن
// (التنفيذ الفعلي في sql/tests/memory_fact_door_test.sql على postgres) وإن الكاتب في الشات بيفهم 'frozen'.
import { assert, assertStringIncludes } from "jsr:@std/assert@1";

const sql = await Deno.readTextFile(new URL("../../migrations/20261232130000_memory_fact_door.sql", import.meta.url));
const exec = await Deno.readTextFile(new URL("./execInsightsMemory.ts", import.meta.url));

Deno.test("fact door: corrected row is updated in place, deleted row is removed, only the caller's own rows", () => {
  assertStringIncludes(sql, "set note = v_note, changed_at = now()");
  assertStringIncludes(sql, "delete from public.zad_memory where id = v_id and user_id = p_uid");
  assert(!/update public\.zad_memory[^;]*where id = v_id;/.test(sql), "every write is scoped to user_id");
});

Deno.test("frozen fact: upsert stops before strengthening, and the chat writer tells the model", () => {
  assertStringIncludes(sql, "return ''frozen''");
  assertStringIncludes(exec, 'written.status === "frozen"');
});
