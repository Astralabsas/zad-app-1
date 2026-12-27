// The one exit for text the server writes itself (push, in-app row, Telegram): the account's language and dialect.
// Arabic is written once in Egyptian and reworded for the Gulf (gulfWording.ts). English and Turkish cannot be reworded,
// so the fixed sentences are listed below. What a person typed is never changed: the caller says what that is, and a
// caller that cannot say leaves the text as written (no `typed` = no rewording).
// shortcut: an Arabic sentence with no template here still reaches en/tr accounts. Add a row, or give its builder the
// language, when one is seen.

import type { SupabaseClient } from "jsr:@supabase/supabase-js@2";
import { localizeArabicCurrencies } from "./arabicText.ts";
import { customerWords } from "./conversationLog.ts";
import { type DialectCode, normalizeLockedLanguage, resolveDialect, writesArabic } from "./dialect.ts";
import { inDialect } from "./gulfWording.ts";

type Say = (...typed: string[]) => string;
type Template = readonly [pattern: RegExp, en: Say, tr: Say];

const AREAS: Record<string, readonly [string, string]> = {
  "المشتريات": ["shopping", "alışveriş"],
};

const TEMPLATES: readonly Template[] = [
  [/^دواءك قرب يخلص$/, () => "Your medicine is running low", () => "İlacın bitmek üzere"],
  [/^ناقصك حاجة وقريبة منك$/, () => "Something you need is nearby", () => "İhtiyacın olan bir şey yakınında"],
  [/^زاد بيفكّرك بالعربية$/, () => "Car reminder from Zad", () => "Zad'dan araç hatırlatması"],
  [/^دواك في السفر$/, () => "Your medicine while travelling", () => "Yolculukta ilacın"],
  [
    /^خد معاك دوا يكفّي السفرية وزيادة، ومعاك الروشتة\. لو بتاخد إنسولين وفيه فرق توقيت، اسأل دكتورك على المواعيد\.$/,
    () => "Pack enough medicine for the trip and some extra, with your prescription. If you take insulin and the time zone changes, ask your doctor about the timing.",
    () => "Yolculuğa yetecek ve biraz fazla ilaç al, reçeten de yanında olsun. İnsülin kullanıyorsan ve saat farkı varsa saatleri doktoruna sor.",
  ],
  [/^أدوية جديدة في صيدليتك$/, () => "New medicine in your pharmacy", () => "Eczanende yeni ilaç"],
  [
    /^(.+) سجّل دوا في صيدليتك: (.+)\.\nهفكّرك بمواعيدها\.$/,
    (who, list) => `${who} added a medicine to your pharmacy: ${list}.\nI will remind you when it is due.`,
    (who, list) => `${who} eczanene bir ilaç ekledi: ${list}.\nSaati gelince hatırlatacağım.`,
  ],
  [
    /^(.+) سجّل دوا في صيدليتك: (.+)\.\n(«.+») بيتاخد الساعة كام؟ قولّي وأنا أفكّرك في ميعاده\.$/,
    (who, list, med) => `${who} added a medicine to your pharmacy: ${list}.\nWhat time do you take ${med}? Tell me and I will remind you.`,
    (who, list, med) => `${who} eczanene bir ilaç ekledi: ${list}.\n${med} saat kaçta alınıyor? Söyle, zamanında hatırlatayım.`,
  ],
  [/^دواك وصل$/, () => "Your medicine has arrived", () => "İlacın geldi"],
  [
    /^(.+) اشترى (.+) وضافه لصيدليتك\.$/,
    (who, list) => `${who} bought ${list} and added it to your pharmacy.`,
    (who, list) => `${who} ${list} aldı ve eczanene ekledi.`,
  ],
  [
    /^(.+) سأل عن (.+): «([\s\S]+)»\. أرد عليه باللي أعرفه؟$/,
    (who, area, q) => `${who} asked about ${AREAS[area]?.[0] ?? "your things"}: «${q}». Should I answer with what I know?`,
    (who, area, q) => `${who} ${AREAS[area]?.[1] ?? "bir konu"} hakkında sordu: «${q}». Bildiklerimle cevaplayayım mı?`,
  ],
  [/^عقل (.+) رد: ([\s\S]+)$/, (who, a) => `${who}'s Zad answered: ${a}`, (who, a) => `${who} adlı kişinin Zad'ı cevapladı: ${a}`],
  [/^(.+) مش عايز يشارك ده دلوقتي\.$/, (who) => `${who} does not want to share this right now.`, (who) => `${who} bunu şu an paylaşmak istemiyor.`],
  // answerNews (familyQuestion.ts): the answer to a question between relatives.
  [/^رد من (.+)$/, (who) => `${who} answered`, (who) => `${who} cevap verdi`],
  [/^كل اللي سألتهم ردوا$/, () => "Everyone you asked has answered", () => "Sorduğun herkes cevap verdi"],
  [/^(«[^\n]+»)\nعلى سؤالك: («[^\n]+»)$/, (a, q) => `${a}\nTo your question: ${q}`, (a, q) => `${a}\nSoruna cevap: ${q}`],
  [
    /^(«[^\n]+»)\nعلى سؤالك: («[^\n]+»)\nباقي رد (.+)\.$/,
    (a, q, who) => `${a}\nTo your question: ${q}\nStill waiting for ${who}.`,
    (a, q, who) => `${a}\nSoruna cevap: ${q}\nCevabı beklenen: ${who}.`,
  ],
  [/^(.+) ردّ$/, (who) => `${who} replied`, (who) => `${who} cevap verdi`],
  [/^(.+) وافق$/, (who) => `${who} agreed`, (who) => `${who} kabul etti`],
  [/^(.+) مش هيقدر$/, (who) => `${who} can't do it`, (who) => `${who} yapamayacak`],
  [/^(.+) مارّدش$/, (who) => `${who} didn't reply`, (who) => `${who} cevap vermedi`],
  // errandNotice (the sentences for both Arabic wordings). The longer "sent it on to" rows come first.
  [
    /^(.+) (?:مش هيقدر، فبعتّها|ما يقدر، أرسلتها) لـ(.+)$/,
    (who, next) => `${who} can't do it, so I sent it to ${next}`,
    (who, next) => `${who} yapamıyor, ben de ${next} kişisine gönderdim`,
  ],
  [
    /^(.+) (?:مارّدش، فبعتّها|ما رد، أرسلتها) لـ(.+)$/,
    (who, next) => `${who} didn't reply, so I sent it to ${next}`,
    (who, next) => `${who} cevap vermedi, ben de ${next} kişisine gönderdim`,
  ],
  [
    /^(.+) (?:مش هيقدر\. تحب تطلبها من حد تاني|ما يقدر\. تبي تطلبها من أحد ثاني)؟$/,
    (who) => `${who} can't do it. Ask someone else?`,
    (who) => `${who} yapamıyor. Başka birinden isteyelim mi?`,
  ],
  [
    /^(.+) (?:مارّدش\. تحب تطلبها من حد تاني|ما رد\. تبي تطلبها من أحد ثاني)؟$/,
    (who) => `${who} didn't reply. Ask someone else?`,
    (who) => `${who} cevap vermedi. Başka birinden isteyelim mi?`,
  ],
];

/** `typed`: what a person wrote inside `text`. It is set aside first, so neither a template nor a Gulf rule sees it. */
export function wordNotice(text: string, dialect: DialectCode, typed: readonly string[] = []): string {
  const kept = [...new Set(typed)].filter((t) => t.trim()).sort((x, y) => y.length - x.length);
  if (kept.some((t) => t.includes(text))) return text; // all of it is theirs (or a cut of it)
  const held = kept.reduce((s, t, i) => s.replaceAll(t, `\uE000${i}\uE001`), text);
  return word(held, dialect).replace(/\uE000(\d+)\uE001/g, (_, i) => kept[Number(i)]);
}

function word(text: string, dialect: DialectCode): string {
  for (const [pattern, en, tr] of TEMPLATES) {
    const m = pattern.exec(text);
    if (!m) continue;
    const slots = m.slice(1);
    if (dialect === "EN") return en(...slots);
    if (dialect === "TR") return tr(...slots);
    return localizeArabicCurrencies(inDialect(text, dialect, slots));
  }
  const out = inDialect(text, dialect);
  return dialect === "EN" || dialect === "TR" ? out : localizeArabicCurrencies(out);
}

/**
 * The one rule for chat and notices: app language, stored dialect, own words, country. [said] is the message being
 * answered. Never throws: a notification is still sent, as written.
 */
export async function accountDialect(sb: SupabaseClient, userId: string, said = ""): Promise<DialectCode> {
  try {
    const [u, p, words] = await Promise.all([
      sb.from("zad_users").select("ui_language,country,currency").eq("id", userId).maybeSingle(),
      sb.from("zad_customer_profile").select("dialect").eq("user_id", userId).maybeSingle(),
      customerWords(sb, userId),
    ]);
    const user = u.data as { ui_language?: string | null; country?: string | null; currency?: string | null } | null;
    const app = normalizeLockedLanguage(user?.ui_language);
    return resolveDialect({
      // An Arabic message is answered in an Arabic dialect even when the app is in English or Turkish.
      lockedLanguage: app && app !== "ar" && writesArabic(said) ? "ar" : app,
      preferred: (p.data as { dialect?: string | null } | null)?.dialect,
      text: `${words} ${said}`,
      country: user?.country,
      currency: user?.currency,
    });
  } catch {
    return "EG";
  }
}

export async function wordFor(
  sb: SupabaseClient,
  userId: string,
  title: string,
  message: string,
  typed: readonly string[],
): Promise<{ title: string; message: string }> {
  const d = await accountDialect(sb, userId);
  return { title: wordNotice(title, d, typed), message: wordNotice(message, d, typed) };
}
