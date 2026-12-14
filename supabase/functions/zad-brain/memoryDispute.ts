// 3.4: «مش صح» على حاجة زاد قالها من الذاكرة ⇒ الحقيقة اللي في رده اللي فات بتتسحب من الباب (memory.fact_disputed)،
// وبتتسجّل شاهد قبر فمفيش استخلاص ولا شات يرجّعها. الكشف والمطابقة بالكود (صفر توكنز)، والكتابة من commitIntent بس.
// shortcut: المطابقة بتقاطع كلمات الرد مع نص الحقيقة (مش تصريف الكلمة)؛ لو مفيش فايز واحد واضح مانسحبش حاجة والموديل يسأل.

import type { SupabaseClient } from "jsr:@supabase/supabase-js@2";
import type { AuditScope } from "./audit.ts";
import { commitIntent } from "./commitIntent.ts";

const norm = (t: string) =>
  t.replace(/[ً-ٰٟـ]/g, "").replace(/[أإآ]/g, "ا").replace(/ى/g, "ي").replace(/ة/g, "ه").toLowerCase();

/** رسالة قصيرة هي نفسها اعتراض («مش صح»، «غلط»، «لا مش كده»، «مش مظبوط»). الطويلة بتروح للموديل. */
const DISPUTE = /(^|[\s،,.!؟?])(مش\s*صح|مش\s*صحيح|غلط|لا\s*مش\s*كده|لا\s*مش\s*كدا|مش\s*كده|مش\s*كدا|مش\s*مظبوط|مش\s*دقيق)(?=$|[\s،,.!؟?])/;
export function isMemoryDispute(message: string): boolean {
  const t = norm(message).trim();
  return t.length > 0 && t.length <= 60 && DISPUTE.test(t);
}

const STOP = new Set(["انت", "انا", "بتاع", "بتاعك", "اللي", "عندك", "عندي", "كان", "كانت", "قلت", "قولت", "عشان", "بس", "ده", "دي", "ازاي", "ايه", "كمان"]);
const words = (t: string) => new Set(norm(t).replace(/[^\p{L}\p{N}\s]/gu, " ").split(/\s+/).filter((w) => w.length >= 3 && !STOP.has(w)));

export interface DisputableNote { id: string; scope?: string; note: string; shared_by?: string | null }

/** الحقيقة اللي ظهرت في الرد: الأكتر كلمات مشتركة (كلمتين مشتركتين أو ٥٠٪ من كلمات الحقيقة، وفايز واحد)، ولو فيه تعادل = null (مانخمّنش). الفرد التاني مالوش صلاحية. */
export function factUsedInReply(reply: string, notes: readonly DisputableNote[]): DisputableNote | null {
  const said = words(reply);
  let best: DisputableNote | null = null, bestScore = 0, tie = false;
  for (const n of notes) {
    if (n.shared_by) continue;
    const mine = words(n.note);
    const shared = [...mine].filter((w) => said.has(w));
    // حد أدنى: كلمتين مشتركتين أو نص كلمات الحقيقة على الأقل، وإلا مانخمّنش.
    const score = shared.length >= 2 || (mine.size > 0 && shared.length / mine.size >= 0.5) ? shared.length : 0;
    if (score > bestScore) { best = n; bestScore = score; tie = false; } else if (score === bestScore && score > 0) tie = true;
  }
  return tie ? null : best;
}

/** يسحب الحقيقة من الباب. true = اتسحبت. */
export async function disputeMemoryFact(sb: SupabaseClient, userId: string, scope: AuditScope, fact: DisputableNote): Promise<boolean> {
  const done = await commitIntent(sb, userId, scope, "memory_dispute", { id: fact.id }, "memory.fact_disputed", { id: fact.id });
  return done.ok;
}

/** سطر للبرومبت: الحقيقة اتسحبت، اعتذر بسطر ومتكررهاش، ولو العميل قال الصح سجّله. */
export function disputeBlock(note: string): string {
  return `\n=== تصحيح من العميل ===\nالعميل قال إن اللي قلته غلط، وكان من الملاحظة المحفوظة «${note}». اتسحبت من الذاكرة ومش هترجع. اعتذر بجملة قصيرة من غير تبرير، ماتكررش الحقيقة دي، ولو قال الصح في نفس الرسالة سجّله بـremember.\n=== نهاية ===\n`;
}

/** مفيش حقيقة واضحة: ماتسحبش حاجة، اسأله أنهي معلومة غلط. */
export function disputeAskBlock(): string {
  return "\n=== تصحيح من العميل ===\nالعميل قال إن حاجة قلتها غلط، ومش واضح أنهي ملاحظة محفوظة. ماتمسحش ولا تغيّر حاجة؛ اسأله بجملة واحدة أنهي معلومة هي الغلط.\n=== نهاية ===\n";
}
