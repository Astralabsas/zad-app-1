// abilityAnswer.ts — Fixed, truthful answers (before the model) to two capability questions:
//   (a) "Do you read app notifications?" -> exact rule + real zad_notification_offers count/date + real Flutter path.
//   (b) "Can you message my <relative>?" -> exact family-on-Zad check + clarifying question (NEVER sends before yes).
// Zero sends / zero mutations. Egyptian Arabic constants (passed through inDialect by callers).

import type { SupabaseClient } from "jsr:@supabase/supabase-js@2";
import { type FamilyPartner, resolvePartner } from "../_shared/familyRelay.ts";
import { kinRelation, type Relation } from "../_shared/kinship.ts";
import { groupOf } from "./execFamilyRelay.ts";
import { readOrders } from "./familyOrders.ts";
import { askedFirst, mayAsk, plain, readAsk } from "./familyQuestion.ts";
import { type FamilyTurnPort, homeOf } from "./familyQuestionTurn.ts";
import { parseRelay } from "./fastPath.ts";

export interface AbilityReply {
  kind: "ability:notifications" | "ability:message_relative";
  reply: string;
  names: string[];
}

const SEVEN_DAYS_MS = 7 * 86_400_000;

/**
 * Exact real path verified in zad_flutter:
 * - settings_screen.dart:129,149,718,751 (الإعدادات -> الفلوس -> «السماح بقراءة الإشعارات» -> «فعّلها خطوة بخطوة»)
 * - settings_screen.dart:336-352 (الإعدادات -> «اللي زاد بيقراه ويعرفه» -> «قراءة الإشعارات»)
 */
const NOTIF_PATH_LABELS = [
  "السماح بقراءة الإشعارات",
  "فعّلها خطوة بخطوة",
  "اللي زاد بيقراه ويعرفه",
  "قراءة الإشعارات",
] as const;

const NOTIF_PATH_TEXT =
  "عشان تفعّلها افتح التطبيق: الإعدادات ← الفلوس ← «السماح بقراءة الإشعارات» («فعّلها خطوة بخطوة»)، ومن الإعدادات ← «اللي زاد بيقراه ويعرفه» ← «قراءة الإشعارات» تتحكم في اللي بيتقرا.";

const SAY_NOTIF = {
  minor: "حساب الطفل مابيتقريلوش إشعارات خالص.",
  rule: "آه، بقرا رسايل البنك والدفع وعروض تطبيقات التسوق والتوصيل بس، وبعد ما تسمح بده من موبايلك. المحادثات أو تطبيقات الشات مش بتتقرا أبداً.",
  count: (n: number, date: string) => `وصلني عندك ${n} عرض من الإشعارات، آخر واحد يوم ${date}.`,
  stale: "بس مفيش عروض وصلت في آخر 7 أيام، فممكن تكون الصلاحية مقفولة.",
  noneRecent: "وماوصلنيش عروض من الإشعارات في آخر 7 أيام، فممكن تكون الصلاحية مقفولة.",
  dbErr: "ومقدرتش أراجع سجل العروض دلوقتي، فممكن تتأكد إن الصلاحية مفتوحة.",
};

// ── (a) "Do you read app notifications?" matcher ───────────────────────────────────────────────────

const NOTIF_WORD = /(?:^| )[وفبل]?(?:ال)?(?:اشعار|اشعارات|تنبيهات|نتفكيشن|نوتفكيشن|نوتيفكيشن|نوتيفيكيشن|نتفيكيشن)(?= |$)/;
const READ_ABILITY_VERB =
  /(?:^| )(?:بتقرا|تقرا|بيقرا|يقرا|بتشوف|تشوف|بيشوف|يشوف|بتتابع|تتابع|بتوصلك|بتوصل لك|بتوصل عندك)(?= |$)/;
const NOTIF_EXCLUDE =
  /(?:^| )(?:اقفل|قفل|وقف|اطفي|شغل|فعل|غير|بدل|امسح|احذف|اكتم|كتم|صوت|نغمه|مش بتوصل|ما توصل|مابتوصلش|ما بتوصل|مبتوصلش|وصلي اشعار|وصلني اشعار|جالي اشعار|جاني اشعار|ظهرلي اشعار|صوتيا)(?= |$)/;

function asksNotifAbility(said: string): boolean {
  const p = plain(said);
  if (!p || p.length > 160) return false;
  if (!NOTIF_WORD.test(p) || NOTIF_EXCLUDE.test(p)) return false;
  if (!READ_ABILITY_VERB.test(p)) return false;
  // Must ask about Zad reading notifications (question mark, ability/question lead, or 2nd-person/Zad subject).
  const asks =
    /[؟?]/.test(said) ||
    /(?:^| )(?:هل|تقدر|تقدري|بتقدر|ممكن|ينفع|انت|زاد|بتقرا|بيقرا|بتشوف|بيشوف)(?= |$)/.test(p);
  return asks;
}

// ── (b) "Can you message my <relative>?" matcher ───────────────────────────────────────────────────

const ABILITY_LEAD =
  /^(?:(?:يا زاد|زاد|لو سمحت|لو سمحتي|من فضلك|طب|طيب|بقولك) )*(?:(?:هل )?(?:انت )?(?:تقدر|تقدري|بتقدر|تستطيع|ينفع|ممكن|يمديك|فيك)|هل) /;

const MSG_VERB_ONE = /^(?:تبعت|تبعتي|تبعث|ترسل|تراسل|تكلم|توصل|تقول|تبلغ|تخبر|تدز|تطرش)$/;
const MSG_VERB_TWO = /^(?:تتواصل مع|تتواصل ويا)$/;

const GENERIC_FAMILY = /^(?:اهلي|عيلتي|عائلتي|عايلتي|اسرتي|قرايبي|اقاربي|شريكي|شريكتي|حد من اهلي|حد من العيله|حد في العيله)$/;

const CHILD_RELATIONS = new Set<Relation>(["son", "daughter"]);

interface ParsedRelAsk {
  target: string;
  relation: Relation | null;
  genericFamily: boolean;
  message: string | null;
}

const META_ONLY_TAIL =
  /^(?:رساله|رسايل|كلام|علي زاد|في زاد|من زاد|من هنا|عندي|علي تليجرام|في تليجرام|تليجرام|واتساب|الواتس|ولا لا|والا لا|او لا)$/;

function cleanMessageTail(rawTail: string): string | null {
  let msg = rawTail.trim().replace(/[\s.،,!؟?]+$/, "").trim();
  if (!msg) return null;
  // Strip leading message-intro connectors: «وتقولها ...», «تقوله ...», «وتبلغها ...», «رسالة إن ...»
  msg = msg
    .replace(/^(?:رساله|رسالة)\s+/u, "")
    .replace(/^(?:و\s*)?(?:تقول|قول|تبلغ|بلغ|تخبر|خبر)(?:لها|له|لهم|ها|ه|هم)?\s+/u, "")
    .replace(/^(?:عشان|علشان)\s+(?:تقول|تبلغ|تخبر)(?:لها|له|لهم|ها|ه|هم)?\s+/u, "")
    .replace(/^(?:إن|ان)\s+/u, "")
    .trim()
    .replace(/[\s.،,!؟?]+$/, "")
    .trim();
  if (!msg) return null;
  const mp = plain(msg);
  if (!mp || META_ONLY_TAIL.test(mp)) return null;
  return msg;
}

function parseMessageRelativeAsk(said: string): ParsedRelAsk | null {
  const p = plain(said);
  if (!p || p.length > 220) return null;
  if (!ABILITY_LEAD.test(p)) return null;

  // Work on raw tokens aligned with plain words so we preserve original spelling of any embedded message.
  const rawTokens = said.trim().split(/\s+/).map((raw) => ({ raw, word: plain(raw) })).filter((t) => t.word);
  let i = 0;

  // Skip leading fillers
  while (i < rawTokens.length && /^(?:يا|زاد|لو|سمحت|سمحتي|من|فضلك|طب|طيب|بقولك|هل|انت)$/.test(rawTokens[i].word)) {
    i++;
  }
  // Skip ability verb (optional if preceded by هل)
  if (i < rawTokens.length && /^(?:تقدر|تقدري|بتقدر|تستطيع|ينفع|ممكن|يمديك|فيك)$/.test(rawTokens[i].word)) {
    i++;
  }
  // Skip optional vocative after ability verb («تقدر يا زاد تبعت...»)
  while (i < rawTokens.length && /^(?:يا|زاد)$/.test(rawTokens[i].word)) i++;

  // Match messaging verb (2-word «تتواصل مع» first, else single verb token)
  if (i >= rawTokens.length) return null;
  const twoVerb = i + 1 < rawTokens.length ? `${rawTokens[i].word} ${rawTokens[i + 1].word}` : "";
  if (MSG_VERB_TWO.test(twoVerb)) {
    i += 2;
  } else if (MSG_VERB_ONE.test(rawTokens[i].word)) {
    i += 1;
  } else {
    return null;
  }

  // Skip optional «رسالة» / «رسايل» / «كلام» before recipient («تبعت رسالة لماما»)
  while (i < rawTokens.length && /^(?:رساله|رسايل|كلام)$/.test(rawTokens[i].word)) i++;
  // Skip optional standalone preposition («إلى», «مع», «حق», «ل», «علي»)
  if (i < rawTokens.length && /^(?:الي|مع|حق|ل|علي|ويا)$/.test(rawTokens[i].word)) i++;
  if (i >= rawTokens.length) return null;

  // Check multi-word generic family phrase («حد من أهلي» / «حد في العيلة»)
  const three = rawTokens.slice(i, i + 3).map((t) => t.word).join(" ");
  if (GENERIC_FAMILY.test(three)) {
    const tail = rawTokens.slice(i + 3).map((t) => t.raw).join(" ");
    return { target: three, relation: null, genericFamily: true, message: cleanMessageTail(tail) };
  }

  // Extract candidate recipient word (strip leading «ل» / «لل» when attached, e.g. «لمراتي», «لأخويا», «للوالدة»)
  const tok = rawTokens[i];
  const rawWord = tok.word;
  const stripped = rawWord.startsWith("لل")
    ? `ال${rawWord.slice(2)}`
    : rawWord.startsWith("ل") && rawWord.length > 2
    ? rawWord.slice(1)
    : rawWord;

  const rel = kinRelation(rawWord) ?? kinRelation(stripped);
  const generic = GENERIC_FAMILY.test(rawWord) || GENERIC_FAMILY.test(stripped);

  if (!rel && !generic) return null;
  // Never offer to message children.
  if (rel && CHILD_RELATIONS.has(rel)) return null;

  const tail = rawTokens.slice(i + 1).map((t) => t.raw).join(" ");
  return {
    target: rel ? (kinRelation(rawWord) ? rawWord : stripped) : stripped,
    relation: rel,
    genericFamily: generic,
    message: cleanMessageTail(tail),
  };
}

/** The exact words parseRelay sends without the model, so what the customer is told to write does work. */
const relayLine = (to: string, message: string): string =>
  `ابعت ${to.startsWith("ال") ? `لل${to.slice(2)}` : `ل${to}`} إن ${message}`;

// ── Public helpers ─────────────────────────────────────────────────────────────────────────────────

export function mayAskAbility(said: string): boolean {
  return asksNotifAbility(said) || parseMessageRelativeAsk(said) !== null;
}

const isChildPartner = (p: FamilyPartner): boolean =>
  [p.role, p.householdRole, p.relation].some((r) => ["child", "kid", "son", "daughter"].includes((r ?? "").toLowerCase()));

const partnerName = (p: FamilyPartner): string => (p.alias ?? p.label ?? p.aliases?.[0] ?? "").trim();

async function answerNotifications(
  sb: SupabaseClient,
  userId: string,
  opts?: { isMinor?: boolean; now?: number },
): Promise<AbilityReply> {
  if (opts?.isMinor) {
    return { kind: "ability:notifications", reply: SAY_NOTIF.minor, names: [] };
  }

  const now = opts?.now ?? Date.now();
  let statusLine = "";
  let needPath = false;

  try {
    const { data, error } = await sb
      .from("zad_notification_offers")
      .select("created_at")
      .eq("user_id", userId)
      .order("created_at", { ascending: false })
      .limit(500);

    if (error) {
      statusLine = SAY_NOTIF.dbErr;
      needPath = true;
    } else {
      const rows = (data ?? []) as Array<{ created_at?: string | null }>;
      let latestMs: number | null = null;
      for (const r of rows) {
        const ms = r.created_at ? Date.parse(r.created_at) : NaN;
        if (Number.isFinite(ms) && (latestMs === null || ms > latestMs)) latestMs = ms;
      }
      if (rows.length > 0 && latestMs !== null) {
        const lastDate = new Date(latestMs).toISOString().slice(0, 10);
        statusLine = SAY_NOTIF.count(rows.length, lastDate);
        if (now - latestMs > SEVEN_DAYS_MS) {
          statusLine += ` ${SAY_NOTIF.stale}`;
          needPath = true;
        }
      } else {
        statusLine = SAY_NOTIF.noneRecent;
        needPath = true;
      }
    }
  } catch {
    statusLine = SAY_NOTIF.dbErr;
    needPath = true;
  }

  const parts = [SAY_NOTIF.rule, statusLine];
  if (needPath) parts.push(NOTIF_PATH_TEXT);
  return {
    kind: "ability:notifications",
    reply: parts.join(" "),
    names: needPath ? [...NOTIF_PATH_LABELS] : [],
  };
}

async function answerMessageRelative(
  userId: string,
  said: string,
  parsed: ParsedRelAsk,
  opts?: { familyPort?: FamilyTurnPort | null; familyOn?: boolean; isMinor?: boolean },
  half = false,
): Promise<AbilityReply | null> {
  if (opts?.isMinor) return null;
  if (!opts?.familyOn || !opts.familyPort) return null;

  // Leave anything already handled by the normal send path to it. That path reads the whole message, so it never sees [half].
  if (!half && parseRelay(said) !== null) return null;

  const [partners, speakerRole, home] = await Promise.all([
    opts.familyPort.who.partners(userId),
    opts.familyPort.who.speakerRole?.(userId) ?? null,
    homeOf(userId, opts.familyPort),
  ]);

  if (!half && mayAsk(said) && readAsk(said, home.book, groupOf, askedFirst(said)) !== null) return null;
  if (!half && readOrders(said, home.book, groupOf) !== null) return null;

  const adults = partners.filter((p) => !isChildPartner(p));
  const adultNames = adults.map(partnerName).filter(Boolean);

  if (adults.length === 0) {
    return {
      kind: "ability:message_relative",
      reply:
        "آه، أقدر أوصّل رسايل لأي قريب موجود في عيلتك على زاد. بس مفيش حد تاني في عيلتك على زاد لسه — ابعت دعوة من صفحة «عيلتي» في التطبيق وبعدها أقدر أوصّل الرسايل.",
      names: ["عيلتي"],
    };
  }

  const protect = [...new Set([...adultNames, ...(parsed.message ? [parsed.message, ...adultNames.map((n) => relayLine(n, parsed.message!))] : [])])];
  const listed = adultNames.join(" و");

  if (!parsed.genericFamily) {
    // If target explicitly resolved to a child account in partners, do not offer to message them.
    const anyHit = resolvePartner(partners, parsed.target, speakerRole);
    if (anyHit.kind === "ok" && isChildPartner(anyHit.partner)) return null;

    const hit = resolvePartner(adults, parsed.target, speakerRole);
    if (hit.kind === "ok") {
      const who = partnerName(hit.partner);
      const reply = parsed.message
        ? `آه، أقدر أوصّل رسايل لأي قريب في عيلتك على زاد (الموجود عندك: ${listed}). عشان أبعتها اكتبلي: «${relayLine(who, parsed.message)}».`
        : `آه، أقدر أوصّل رسايل لأي قريب في عيلتك على زاد (الموجود عندك: ${listed}). اكتبلي مثلاً: «${relayLine(who, "الغدا جاهز")}».`;
      return { kind: "ability:message_relative", reply, names: protect };
    }

    if (hit.kind === "ambiguous") {
      const cands = hit.candidates.map(partnerName).filter(Boolean).join(" و");
      const reply = parsed.message
        ? `آه، أقدر أوصّل رسايل لأي قريب في عيلتك على زاد، وعندك أكتر من واحد: ${cands}. تقصد مين فيهم عشان أوصّل: «${parsed.message}»؟`
        : `آه، أقدر أوصّل رسايل لأي قريب في عيلتك على زاد، وعندك أكتر من واحد: ${cands}. تقصد مين فيهم؟`;
      return { kind: "ability:message_relative", reply, names: protect };
    }
  }

  // Unmatched relative word (or generic family ask):
  if (adults.length === 1) {
    const only = adultNames[0];
    const reply = parsed.message
      ? `آه، أقدر أوصّل رسايل لأي قريب في عيلتك على زاد، والموجود عندك دلوقتي «${only}». تقصد «${only}»؟ لو آه، اكتبلي: «${relayLine(only, parsed.message)}».`
      : `آه، أقدر أوصّل رسايل لأي قريب في عيلتك على زاد، والموجود عندك دلوقتي «${only}». تقصد «${only}»؟`;
    return { kind: "ability:message_relative", reply, names: protect };
  }

  const reply = parsed.message
    ? `آه، أقدر أوصّل رسايل لأي قريب في عيلتك على زاد، والموجودين عندك: ${listed}. تقصد مين فيهم عشان أوصّل: «${parsed.message}»؟`
    : `آه، أقدر أوصّل رسايل لأي قريب في عيلتك على زاد، والموجودين عندك: ${listed}. تقصد مين فيهم؟`;
  return { kind: "ability:message_relative", reply, names: protect };
}

export async function answerAbility(
  sb: SupabaseClient,
  userId: string,
  said: string,
  opts?: { familyPort?: FamilyTurnPort | null; familyOn?: boolean; isMinor?: boolean; now?: number },
): Promise<AbilityReply | null> {
  // «بتقرا الإشعارات وتقدر تبعت لأختي؟» is two questions, and both are answered.
  const second = said.search(/\sو\s?(?:هل )?(?:تقدر|بتقدر|ممكن|ينفع)\s/);
  const parts = second > 0 && asksNotifAbility(said.slice(0, second))
    ? [said.slice(0, second), said.slice(second).trim().replace(/^و\s?/, "")]
    : [said];
  const notif = asksNotifAbility(parts[0]) ? await answerNotifications(sb, userId, opts) : null;
  const last = parts[parts.length - 1];
  const relAsk = parts.length > 1 || !notif ? parseMessageRelativeAsk(last) : null;
  const relative = relAsk ? await answerMessageRelative(userId, last, relAsk, opts, parts.length > 1) : null;
  return notif && relative
    ? { kind: notif.kind, reply: `${notif.reply}\n\n${relative.reply}`, names: [...notif.names, ...relative.names] }
    : notif ?? relative;
}
