// «الحليب خلص — جهزتلك لينك أمازون» (صاحب التطبيق، ٢٠٢٦-١٠-١٠).
//
// لما صنف ضروري يخلص من المخزون (الكمية تنزل لصفر)، تريجر على zad_inventory
// (20261011120000_restock_link.sql) بيكتب مهمة restock_link بعد ربع ساعة، وكل صنف يخلص في
// الربع ساعة دي بيتجمع في نفس المهمة. المنفّذ هنا مابيندهش الموديل: الرسالة ثابتة ورخيصة،
// واللينك لازم يوصل زي ما هو بالتاج — موديل ممكن يختصره أو يغيّره.
//
// شروط صاحب التطبيق عشان ماتبقاش إعلان مزعج:
// - الأساسيات بس: حاجات بتخلص وبتتطلب بانتظام (ألبان، قهوة، منظفات…)، مش أي صنف في المخزن.
//   الطازة (خضار، فاكهة، لحمة، عيش، بيض) بتتشرى من تحت البيت مش من أمازون.
// - صياغة خدمة مش إعلان: جملة زي صاحبك، مفيش «عرض» ولا «اشتري الآن».
// وكمان: رسالة واحدة في اليوم بالكتير (التريجر)، ومفيش رسالة لو العميل رجّع الصنف قبل ما
// تتبعت، ولا في وضع الطوارئ (مفيش اقتراح شراء خالص)، والكتم والساعات الهادية زي أي مبادرة.

import { proactiveTurn } from "../_shared/conversationLog.ts";
import type { SupabaseClient } from "jsr:@supabase/supabase-js@2";
import { marketFor, searchUrl } from "../_shared/amazonMarket.ts";
import { isBrokeModeActive } from "../_shared/brokeMode.ts";
import { householdFamilyId, householdFilter } from "../_shared/household.ts";
import { acceptStoredDeal } from "../_shared/dealFreshness.ts";
import { normalizeItemName, productFamilyOf } from "./lowStock.ts";
import { offerMatchesNeed } from "./productIdentity.ts";
import { householdUserIds } from "./restockJudge.ts";
import { customerCity, dealCountry, dealsForCity, type StoredDealRow, withoutPausedSources } from "./tasteDeals.ts";

/** كلمات الأساسيات اللي بتتطلب أونلاين — كلمة كاملة من اسم الصنف (بعد «ال»). بيانات مطابقة، مش نص واجهة. */
const ESSENTIAL_WORDS = new Set([
  // ألبان طويلة العمر ومشروبات
  "حليب", "لبن", "قهوه", "بن", "نسكافيه", "كابتشينو", "شاي", "كاكاو", "مياه", "ميه",
  // بقالة جافة
  "رز", "ارز", "سكر", "زيت", "مكرونه", "معكرونه", "دقيق", "ملح", "شوفان", "كورن", "عسل",
  // تنظيف
  "منظف", "منظفات", "مسحوق", "صابون", "كلور", "ديتول", "فلاش", "معطر", "اسفنج", "سلك",
  // عناية شخصية وبيت
  "شامبو", "بلسم", "معجون", "فرشه", "مزيل", "مناديل", "حفاض", "حفاضات", "بامبرز",
  "فوط", "قطن", "شفرات", "لوشن", "اكياس",
]);

/** «سائل غسيل»، «ورق تواليت» — عبارات من كلمتين. */
const ESSENTIAL_PHRASES = ["سائل غسيل", "ورق تواليت", "ورق مطبخ", "غسيل صحون", "معجون اسنان"];

/** فئات بتتطلب كلها: تنظيف وعناية. (الألبان والبقالة فيها طازة، فبتعدّي على الكلمات.) */
const ESSENTIAL_CATEGORIES = new Set(["منظفات", "العنايه", "عنايه", "عنايه شخصيه"]);

/** صنف ضروري بيتطلب من أمازون لما يخلص؟ */
export function isRestockEssential(name: string, category?: string | null): boolean {
  const n = normalizeItemName(name);
  if (!n) return false;
  if (ESSENTIAL_CATEGORIES.has(normalizeItemName(category ?? ""))) return true;
  const family = productFamilyOf(name);
  if (family === "مياه") return true;
  if (ESSENTIAL_PHRASES.some((p) => n.includes(p))) return true;
  return n.split(" ").some((w) => ESSENTIAL_WORDS.has(w.startsWith("ال") && w.length > 3 ? w.slice(2) : w));
}

export interface RestockRow { item_name: string | null; quantity: number | string | null; category?: string | null }

/**
 * الأصناف اللي تستاهل لينك: من أسماء المهمة، اللي لسه خلصانة دلوقتي (كل صفوفها صفر — رجّعها
 * في الربع ساعة = مفيش رسالة) وضرورية. ٣ بالكتير، بترتيب ما خلصت.
 */
export function restockItems(taskNames: string[], pantry: RestockRow[], limit = 3): string[] {
  const byName = new Map<string, RestockRow[]>();
  for (const row of pantry) {
    const key = normalizeItemName(row.item_name ?? "");
    if (!key) continue;
    byName.set(key, [...(byName.get(key) ?? []), row]);
  }
  const out: string[] = [];
  const seen = new Set<string>();
  for (const raw of taskNames) {
    const name = raw.trim();
    const key = normalizeItemName(name);
    if (!key || seen.has(key)) continue;
    seen.add(key);
    const rows = byName.get(key);
    if (!rows?.length) continue; // اتمسح من المخزون — مش عارفين لسه محتاجه ولا لأ.
    if (rows.some((r) => Number(r.quantity) > 0)) continue;
    if (!isRestockEssential(name, rows.find((r) => r.category)?.category)) continue;
    out.push(name);
    if (out.length >= limit) break;
  }
  return out;
}

/**
 * الرسالة: جملة صاحب، ولينك لكل صنف. اللينكات في سطور «• اسم: لينك» — التطبيق بيحوّل السطور
 * دي لزراير في مركز الإشعارات (amazon_links.dart)، وتليجرام بياخد [plain] من غير لينكات
 * والزراير من [links] (لينك متشفّر بالعربي في نص الرسالة شكله وحش).
 */
export function restockMessage(items: Array<{ name: string; url: string }>): {
  title: string; body: string; plain: string; push: string; links: Array<{ name: string; url: string }>;
} {
  const linkLines = items.map((i) => `• ${i.name}: ${i.url}`).join("\n");
  if (items.length === 1) {
    const [{ name }] = items;
    const plain = `${name} خلص عندك. جهزتلك لينك أمازون لو تحب تطلبه دلوقتي ويوصلك لحد البيت.`;
    return {
      title: `${name} خلص`,
      body: `${plain}\n${linkLines}`,
      plain,
      push: `${name} خلص — جهزتلك لينك أمازون لو تحب تطلبه.`,
      links: items,
    };
  }
  const names = items.map((i) => i.name).join("، ");
  const plain = `خلصوا عندك: ${names}. جهزتلك لينكات أمازون لو تحب تطلبهم دلوقتي.`;
  return {
    title: "حاجات خلصت عندك",
    body: `${plain}\n${linkLines}`,
    plain,
    push: `خلصوا: ${names} — جهزتلك لينكات أمازون لو تحب تطلبهم.`,
    links: items,
  };
}

export interface RestockTask { id: string; user_id: string; task_description: string }

export interface RestockDeps {
  pushDevice: (userId: string, title: string, body: string, data?: Record<string, string>) => Promise<unknown>;
  pushTelegram: (userId: string, title: string, body: string, taskId: string, links: Array<{ name: string; url: string }>) => Promise<unknown>;
  env: (name: string) => string | undefined;
  nowMs?: number;
}

/**
 * ينفّذ مهمة restock_link من غير موديل: يا إما رسالة باللينكات (done)، يا إما مفيش حاجة
 * تستاهل (cancelled — ومابتتحسبش في حد اليوم). الرسالة بتروح مركز الإشعارات وFCM (الضغطة
 * بتفتح الرئيسية، فيها كروت أمازون للنواقص) وتليجرام بأزرار الكتم، وبتتسجّل دور لزاد في
 * المحادثة المشتركة — عشان لو العميل رد «اطلبهولي» العقل يبقى عارف هو قال إيه.
 */
export async function deliverRestockLink(sb: SupabaseClient, task: RestockTask, deps: RestockDeps): Promise<"sent" | "skipped"> {
  const finish = (status: "done" | "cancelled", result: string) =>
    sb.from("agent_tasks").update({ status, result, updated_at: new Date().toISOString() }).eq("id", task.id);
  await sb.from("agent_tasks").update({ status: "running", updated_at: new Date().toISOString() }).eq("id", task.id);

  // مخزن البيت: الصنف ممكن يكون باسم الفرد التاني (قرار المالك ٢٠٢٦-١٠-١١).
  const family = await householdFamilyId(sb, task.user_id);
  const [inv, user, broke] = await Promise.all([
    sb.from("zad_inventory").select("item_name,quantity,category").or(householdFilter(task.user_id, family)).limit(500),
    sb.from("zad_users").select("country").eq("id", task.user_id).maybeSingle(),
    sb.from("zad_broke_mode").select("ends_at,ended_at").eq("user_id", task.user_id).maybeSingle(),
  ]);
  if (inv.error) throw new Error(`zad_inventory: ${inv.error.message}`);
  if (isBrokeModeActive(broke.data as { ends_at?: string; ended_at?: string } | null, deps.nowMs ?? Date.now())) {
    await finish("cancelled", "وضع الطوارئ: مفيش اقتراح شراء");
    return "skipped";
  }
  const items = restockItems(task.task_description.split("\n"), (inv.data ?? []) as RestockRow[]);
  if (!items.length) {
    await finish("cancelled", "مفيش صنف ضروري لسه خالص");
    return "skipped";
  }
  const market = marketFor((user.data as { country?: string | null } | null)?.country, deps.env);
  const msg = restockMessage(items.map((name) => ({ name, url: searchUrl(market, name) })));

  await finish("done", msg.body);
  const [note, turn] = await Promise.all([
    sb.from("app_notifications").insert({ user_id: task.user_id, title: msg.title, message: msg.body }),
    sb.from("zad_chat_turns").insert({ user_id: task.user_id, role: "assistant", text: proactiveTurn(msg.title, msg.body) }),
  ]);
  if (note.error) console.error(`[restock_link] app_notifications failed for task ${task.id}:`, note.error.message);
  if (turn.error) console.error(`[restock_link] zad_chat_turns failed for task ${task.id}:`, turn.error.message);
  const [device, telegram] = await Promise.all([
    // لحظة صوت: التطبيق المقفول بيقولها من قناته المسجّلة، و`speech` من غير لينك.
    deps.pushDevice(task.user_id, msg.title, msg.push, { route: "home", moment: "shortage", voice: "1", speech: msg.plain }),
    deps.pushTelegram(task.user_id, msg.title, msg.plain, task.id, msg.links),
  ]);
  console.log(`[restock_link] task ${task.id}: ${items.length} item(s) on ${market.domain} → device: ${device}, telegram: ${telegram}`);
  return "sent";
}

// ── لينك النواقص في تحية الصبح (قرار المالك ٢٠٢٦-١٢-٢٠) ─────────────────────────────────────────────────────
// صنف ضروري خلص من البيت وماحدش تاني عنده عرض أرخص منه ⇒ سطر ثابت في آخر التحية: «الحليب خلص — رابط شراكة على أمازون».
// الموديل مابيشوفش الحقيقة دي (بيتشالت من الـprompt) واللينك مابيتقالش في النص إلا في إشعار التطبيق الاحتياطي.

export interface RestockLinkFact { item: string; url: string; key: string }

/** السطر الثابت: إفصاح الشراكة بس — مفيش «عرض» ولا «أرخص». */
export const restockLine = (item: string): string => `${item} خلص — رابط شراكة على أمازون`;

export function restockFactOf(facts: unknown): RestockLinkFact | null {
  const f = (facts as { restock_link?: Partial<RestockLinkFact> } | null | undefined)?.restock_link;
  return f && typeof f.item === "string" && typeof f.url === "string" && typeof f.key === "string" ? f as RestockLinkFact : null;
}

export function withoutRestockLink<T extends Record<string, unknown> | null | undefined>(facts: T): T {
  if (!facts || !("restock_link" in facts)) return facts;
  const { restock_link: _drop, ...rest } = facts;
  return rest as T;
}

/** السطر في آخر النص بس؛ الصوت يفضل زي ما كان. */
export function withRestockLine<T extends { text: string; speech?: string }>(composed: T, facts: unknown): T {
  const f = restockFactOf(facts);
  return f ? { ...composed, speech: composed.speech || composed.text, text: `${composed.text.trimEnd()}\n${restockLine(f.item)}` } : composed;
}

/** نص إشعار التطبيق الاحتياطي: اللينك في سطر «• اسم: لينك» (amazon_links.dart). */
export function withRestockUrl(text: string, facts: unknown): string {
  const f = restockFactOf(facts);
  return f ? `${text}\n• ${f.item}: ${f.url}` : text;
}

/** زرار تليجرام (amazonLinks في pushToTelegram). */
export function restockLinks(facts: unknown): Array<{ name: string; url: string }> | undefined {
  const f = restockFactOf(facts);
  return f ? [{ name: f.item, url: f.url }] : undefined;
}

const DEAD = new Set(["failed", "skipped"]);
interface MorningRow { id?: string; status?: string | null; created_at?: string | null; facts?: { local_date?: unknown; restock_link?: { key?: unknown } | null } | null }

/**
 * أول صنف ضروري خلص من مخزن البيت ومفيش عنده عرض حي. سعر أمازون مجهول، فأي عرض بسعر من محل تاني (مش شريك) في بلده
 * ومدينته بيمنع الصنف ده ونجرّب اللي بعده. مرة في اليوم للبيت كله، ومش نفس الصنف في ٧ أيام. أي قراية فشلت = مفيش لينك.
 * الشروط اللي برّه (طفل، ظرف، ميزانية، عرض على احتياج) بيحسبها morningFacts.
 */
export async function pickRestockLink(
  sb: SupabaseClient,
  userId: string,
  localDate: string,
  dayStartIso: string,
  nowMs: number,
  env: (name: string) => string | undefined,
): Promise<RestockLinkFact | null> {
  try {
    const family = await householdFamilyId(sb, userId);
    const ids = await householdUserIds(sb, userId, family);
    const [user, broke, inv, moments, tasks, paused] = await Promise.all([
      sb.from("zad_users").select("country,travel_country,travel_since").eq("id", userId).maybeSingle(),
      sb.from("zad_broke_mode").select("ends_at,ended_at").eq("user_id", userId).maybeSingle(),
      sb.from("zad_inventory").select("item_name,quantity,category").or(householdFilter(userId, family)).limit(1000),
      sb.from("zad_voice_moments").select("id,status,created_at,facts").in("user_id", ids).eq("moment", "morning_greeting")
        .gte("created_at", new Date(nowMs - 7 * 86_400_000).toISOString()).limit(300),
      sb.from("agent_tasks").select("id").in("user_id", ids).eq("kind", "restock_link").eq("status", "done").gte("updated_at", dayStartIso).limit(1),
      sb.rpc("zad_deal_paused_sources", { p_days: 14 }),
    ]);
    if ([user, broke, inv, moments, tasks, paused].some((r) => r.error)) return null;
    if (isBrokeModeActive(broke.data as { ends_at?: string; ended_at?: string } | null, nowMs)) return null;
    if (((tasks.data ?? []) as unknown[]).length) return null;
    const rows = ((moments.data ?? []) as MorningRow[]).filter((r) => !DEAD.has(String(r.status)) && r.facts?.restock_link);
    if (rows.some((r) => r.facts?.local_date === localDate)) return null;
    const recent = new Set(rows.map((r) => String(r.facts?.restock_link?.key)));

    const account = user.data as { country?: string | null; travel_country?: string | null; travel_since?: string | null } | null;
    const cc = String(account?.country ?? "").toUpperCase().replace(/[^A-Z]/g, "").slice(0, 2);
    const market = marketFor(cc, env);
    // marketFor يرجّع السعودية لأي بلد من غير سوق مضبوط: مصر والسعودية وبلد ليه دومين وتاج لنفسه بس.
    if (!cc || (cc !== "EG" && cc !== "SA" && market.domain === marketFor("SA", env).domain) || !market.tag) return null;
    const country = dealCountry(account, nowMs);
    if (!/^[A-Z]{2}$/.test(country)) return null;

    const deals = await sb.from("zad_deals").select("store,item_name,price,price_before,source_kind,source_url,valid_until,city")
      .eq("country", country).gt("expires_at", new Date(nowMs).toISOString()).limit(1000);
    if (deals.error) return null;
    const pantry = (inv.data ?? []) as RestockRow[];
    const names = pantry.map((r) => r.item_name ?? "");
    const now = new Date(nowMs);
    const pausedKinds = new Set(((paused.data ?? []) as Array<{ source_kind: string }>).map((r) => r.source_kind));
    const fresh = ((deals.data ?? []) as Array<StoredDealRow & { city?: string | null }>)
      .filter((r) => acceptStoredDeal(r, now));
    const live = withoutPausedSources(dealsForCity(fresh, await customerCity(sb, userId, country)), pausedKinds)
      .filter((r) => r.source_kind !== "partner" && Number(r.price) > 0);
    const item = restockItems(names, pantry, 50).find((n) =>
      !recent.has(normalizeItemName(n)) && !live.some((r) => offerMatchesNeed(n, r.item_name)));
    return item ? { item, url: searchUrl(market, item), key: normalizeItemName(item) } : null;
  } catch (e) {
    console.warn("[restock_link] morning pick failed:", (e as Error)?.message);
    return null;
  }
}

/**
 * بعد حفظ الحقائق: لو صف تاني في نفس اليوم للبيت شايل لينك (اتبعت، أو id أصغر) نشيل بتاعنا — فالسباق بين فردين
 * يطلّع لينك واحد. فشل القراية = نشيله. بيرجّع الحقائق اللي تتبعت.
 */
export async function keepOneRestockLink(
  sb: SupabaseClient,
  row: { id: string; user_id: string; facts: Record<string, unknown> },
): Promise<Record<string, unknown>> {
  if (!restockFactOf(row.facts)) return row.facts;
  let clash = true;
  try {
    const ids = await householdUserIds(sb, row.user_id, await householdFamilyId(sb, row.user_id));
    const { data, error } = await sb.from("zad_voice_moments").select("id,status,facts").in("user_id", ids).eq("moment", "morning_greeting")
      .gte("created_at", new Date(Date.now() - 2 * 86_400_000).toISOString()).limit(300);
    if (!error) {
      clash = ((data ?? []) as MorningRow[]).some((r) =>
        r.id !== row.id && !DEAD.has(String(r.status)) && r.facts?.restock_link && r.facts.local_date === row.facts?.local_date &&
        (r.status === "sent" || String(r.id) < row.id));
    }
  } catch { /* clash stays true */ }
  if (!clash) return row.facts;
  const facts = withoutRestockLink(row.facts);
  await sb.from("zad_voice_moments").update({ facts }).eq("id", row.id);
  return facts;
}
