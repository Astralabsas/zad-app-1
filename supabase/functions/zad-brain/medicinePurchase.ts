// medicinePurchase.ts — «اشتريت دوا الضغط لماما بـ١٢٠» حدث واحد مش مصروف بس.
//
// قبل كده الفلوس كانت بتتسجل، ودوا ماما مابيزيدش: السطر مكانش بيقول بتاع مين، و«دوا الضغط» من غير كمية كان بيتحسب
// حبة واحدة. هنا، قبل كارت التأكيد: أنهي دوا، في صيدلية مين، والعلبة فيها كام (زي آخر مرة اتجاب، وإلا سؤال واحد).
// الكتابة في صيدلية فرد تاني لسه بموافقته بس، والباب بيتأكد منها تاني (20261233930000).

import type { SupabaseClient } from "jsr:@supabase/supabase-js@2";
import { itemKey, matchMedicineByName, medicinesOfPerson, normalizeForPerson } from "./shared.ts";
import { familyMedicineCandidates, pickKinMember } from "../_shared/familyMembers.ts";

type Line = Record<string, unknown>;
interface MedicineRow {
  id: string;
  user_id: string;
  name: string;
  unit: string | null;
  remaining_quantity: number | null;
  for_person: string | null;
}

export interface BoughtMedicine {
  name: string;
  /** صاحب الصيدلية اللي الدوا فيها. */
  ownerId: string;
  /** بتاع مين، null = اللي اشترى. */
  who: string | null;
  /** العدد بعد الإضافة. */
  total: number;
  unit: string;
}

export interface MedicinePurchase {
  /** المدخلات زي ما الكارت والباب هياخدوها: الاسم المسجّل، العدد، وitem_id لصف الدوا. */
  input: Record<string, unknown>;
  bought: BoughtMedicine[];
  /** سؤال واحد للعميل لو الدوا أو العدد مش معروف. */
  ask: string | null;
}

const MEDICINE_WORD = /^(ال)?(دوا|دواء|ادويه|علاج|برشام|برشامه|medicine|meds)$/;
const TABLET = /قرص|اقراص|كبسول|tablet|capsule|pill/;
const STRIP = /شريط|شرايط|اشرطه|strip/;
const PACK = /علب|باكت|باكو|box|pack/;

const words = (text: unknown) => itemKey(String(text ?? "")).split(" ").filter(Boolean);

/** «دوا الضغط لماما» ⇒ «دوا الضغط». */
function withoutPerson(name: string, forPerson: string | null): string {
  if (!forPerson) return name;
  const who = itemKey(forPerson);
  const kept = name.split(/\s+/).filter((w) => {
    const k = itemKey(w);
    return k !== who && k !== `ل${who}` && normalizeForPerson(w) !== forPerson && !/^بتاع(ت|ه)?$/.test(k);
  });
  return kept.join(" ") || name;
}

/**
 * كام قرص دخل: العدد لو اتقال بالقرص، وإلا عدد العلب × آخر علبة اتجابت للدوا ده. null = نسأل، لأن رقم مخترع بيأخر
 * تنبيه «قرّب يخلص». اللي مش أقراص (شراب، كريم) بالعبوة زي ما اتقال.
 */
export function tabletsBought(line: Line, medicineUnit: string | null, lastPack: number | null): number | null {
  const said = Number(line.quantity);
  const n = Number.isFinite(said) && said > 0 ? Math.max(1, Math.round(said)) : 1;
  if (!TABLET.test(itemKey(medicineUnit ?? "قرص"))) return n;
  const unit = itemKey(String(line.unit ?? ""));
  if (STRIP.test(unit)) return null;
  // «١ حبة» من الموديل معناها «واحدة»، ومحدش بيشتري ٣ أقراص.
  if (TABLET.test(unit) || (n > 5 && !PACK.test(unit))) return n;
  // shortcut: آخر توريد = علبة واحدة. لو كان علبتين، العدد مكتوب في الكارت قبل التأكيد.
  return lastPack ? n * lastPack : null;
}

/** سطور الشرا اللي الموديل بعتها، أو سطر من الاسم لو مابعتش («دوا الضغط لماما»). */
function purchaseLines(input: Record<string, unknown>): { lines: Line[]; fromTitle: boolean } {
  const sent = (Array.isArray(input.lines) ? input.lines : []).filter((l): l is Line => !!l && typeof l === "object");
  if (sent.length > 0) {
    return {
      fromTitle: false,
      lines: sent.map((l) => l.to === undefined && words(l.name).some((w) => MEDICINE_WORD.test(w)) ? { ...l, to: "pharmacy" } : l),
    };
  }
  const medicine = input.txn_kind === "expense" && words(input.title).some((w) => MEDICINE_WORD.test(w));
  return { fromTitle: medicine, lines: medicine ? [{ name: String(input.title), to: "pharmacy" }] : [] };
}

export async function medicinePurchase(
  sb: SupabaseClient, buyerId: string, input: Record<string, unknown>,
): Promise<MedicinePurchase> {
  const { lines, fromTitle } = purchaseLines(input);
  const same: MedicinePurchase = { input, bought: [], ask: null };
  if (input.occurred_on || !lines.some((l) => l.to === "pharmacy")) return same;

  const forPerson = normalizeForPerson(input.for_person);
  const names = new Map<string, string>();
  const medicinesOf = async (id: string): Promise<MedicineRow[]> => {
    const { data, error } = await sb.from("zad_pharmacy_items")
      .select("id,user_id,name,unit,remaining_quantity,for_person,person_id,is_private").eq("user_id", id);
    if (error) throw new Error(error.message);
    return ((data ?? []) as Array<MedicineRow & { is_private?: boolean | null }>)
      // الدوا اللي الفرد مخلّيه خاص بيه مابيتذكرش لحد، ولا في سؤال.
      .filter((r) => id === buyerId || (!r.is_private && !normalizeForPerson(r.for_person)));
  };
  let mine: MedicineRow[];
  let relatives: MedicineRow[];
  try {
    const candidates = (await familyMedicineCandidates(sb, buyerId)).filter((c) => c.granted);
    candidates.forEach((c) => names.set(c.userId, c.name));
    const member = pickKinMember(forPerson, candidates);
    const holders = forPerson ? (member ? [member] : []) : candidates;
    const [own, ...theirs] = await Promise.all([medicinesOf(buyerId), ...holders.map((c) => medicinesOf(c.userId))]);
    mine = forPerson ? medicinesOfPerson(own, forPerson) : own;
    relatives = theirs.flat();
  } catch (e) {
    // القراية وقعت: الشرا يتسجل زي الأول، من غير تخمين.
    console.warn("[medicine_purchase] read failed:", (e as Error)?.message);
    return same;
  }
  // «لماما»: صيدليتها الأول. من غير «لمين»: أدوية اللي بيشتري الأول.
  const pools = forPerson ? [relatives, mine] : [mine, relatives];
  const pool = pools.flat();
  const whoseIs = (r: MedicineRow) => forPerson ?? normalizeForPerson(r.for_person) ?? (r.user_id === buyerId ? null : names.get(r.user_id) ?? null);

  const out: Line[] = [];
  const bought: BoughtMedicine[] = [];
  let ask: string | null = null;
  for (const line of lines) {
    if (line.to !== "pharmacy") { out.push(line); continue; }
    const name = withoutPerson(String(line.name ?? "").trim(), forPerson);
    const unnamed = words(name).every((w) => MEDICINE_WORD.test(w));
    if (unnamed && !forPerson) {
      if (fromTitle) return same;
      ask ??= "اسم الدوا إيه؟";
      continue;
    }
    let row = pool.find((r) => r.id === line.item_id);
    let several: MedicineRow[] = [];
    for (const rows of row ? [] : pools) {
      const m = unnamed
        ? (rows.length === 1 ? { item: rows[0] } : { ambiguous: rows.map((r) => r.name) })
        : matchMedicineByName(rows, name);
      row = m.item;
      several = rows.filter((r) => m.ambiguous?.includes(r.name));
      if (row || several.length > 0) break;
    }
    if (!row && several.length > 0) {
      const labels = new Set(several.map((r) => r.name));
      ask ??= labels.size > 1
        ? `أنهي دوا بالظبط: ${[...labels].join(" ولا ")}؟`
        : `«${several[0].name}» بتاع مين: ${[...new Set(several.map((r) => whoseIs(r) ?? "إنت"))].join(" ولا ")}؟`;
      continue;
    }
    if (!row) {
      if (!forPerson) { if (!fromTitle) out.push(line); continue; } // دوا جديد للعميل نفسه: الباب بيضيفه زي الأول.
      if (pool.length > 0) ask ??= `«${name}» مش متسجل في أدوية ${forPerson}. قصدك ${pool.map((r) => r.name).join(" ولا ")}، ولا ده دوا جديد؟`;
      else if (!fromTitle) ask ??= `«${name}» مش متسجل في أدوية ${forPerson}. أضيفه كدوا جديد؟`;
      continue;
    }
    const { data: last } = await sb.from("zad_pharmacy_restocks").select("quantity").eq("item_id", row.id)
      .order("created_at", { ascending: false }).limit(1).maybeSingle();
    const unit = row.unit?.trim() || "قرص";
    const added = tabletsBought(line, unit, Number((last as { quantity?: number } | null)?.quantity) || null);
    if (added === null) { ask ??= `العلبة من «${row.name}» فيها كام ${unit}؟`; continue; }
    out.push({ ...line, name: row.name, quantity: added, unit, to: "pharmacy", item_id: row.id });
    bought.push({
      name: row.name, ownerId: row.user_id, who: whoseIs(row),
      total: Math.max(0, Number(row.remaining_quantity) || 0) + added, unit,
    });
  }
  const theirs = String(input.for_person ?? "").trim() ? undefined : bought.find((b) => b.who);
  return {
    input: { ...input, ...(out.length > 0 || !fromTitle ? { lines: out } : {}), ...(theirs ? { for_person: theirs.who } : {}) },
    bought, ask,
  };
}

/** نتيجة الأداة للموديل لما الشرا محتاج سؤال: ولا حاجة اتكتبت. */
export function medicineAskResult(ask: string): string {
  return `مرفوض: ولا حاجة اتسجلت لسه. اسأل العميل السؤال ده بس: ${ask} ` +
    "ولما يرد نادي log_transaction تاني باسم الدوا المتسجل وquantity بالقرص وunit=\"قرص\". " +
    "لو قال إنه دوا جديد: add_pharmacy_item باسمه وfor_person، وlog_transaction من غير سطر الدوا.";
}

/** سطر للعميل بعد التسجيل: الدوا بقى كام. */
export function boughtNote(bought: readonly BoughtMedicine[]): string {
  return bought.map((b) => `\n«${b.name}»${b.who ? ` عند ${b.who}` : ""} بقى ${b.total} ${b.unit}`).join("");
}
