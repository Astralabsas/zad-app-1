// updateNudge.ts — «/update» في شات الأدمن: خبر الإصدار الجديد ولينكه، مرة واحدة لكل شخص. على تليجرام لو مربوط،
// وإلا إشعار على موبايله. مابيتبعتش غير بضغطة المالك، بعد ما الإصدار ينزل على جوجل بلاي.
import type { DialectCode } from "../_shared/dialect.ts";
import { inDialect } from "../_shared/gulfWording.ts";

export const PLAY_PAGE = "https://play.google.com/store/apps/details?id=com.aistudio.zad.wrtqvx";

interface Words {
  title: string;
  news: readonly string[];
  // النسخ الأقدم من ١.٤.١ واقفة وبتقول «حصل خطأ» بس، واللي متثبتة من ملف عمر جوجل بلاي ما بيحدّثها.
  howTo: string;
  closing: string;
  button: string;
}

/** بيتغيّر مع كل إصدار. النص هنا كامل بالتلات لغات، عشان مايبقاش محتاج سطر في ملف تاني. */
export const RELEASE: { version: string; ar: Words; en: Words; tr: Words } = {
  version: "1.4.4",
  ar: {
    title: "زاد نزل له تحديث جديد",
    news: [
      "«تحليل زاد»: صفحة واحدة تفهم منها شهرك: الفلوس والبيت والصحة والعيلة.",
      "اسأل زاد «أشتري إيه ومنين؟»: الأساسي الأول، ومنين، وآخر سعر دفعته.",
      "أدوات السكر بقت أول حاجة في صفحة الصحة.",
      "منبّه زاد بإيدك: تشغّله أو توقفه وتختار نغمته.",
    ],
    howTo: "افتح جوجل بلاي ودوس «تحديث». مفيش زرار تحديث؟ امسح زاد ونزّله من هناك، وحسابك محفوظ.",
    closing: "بنطوّر زاد كل يوم عشان تجربتك تبقى أحسن.",
    button: "حدّث زاد",
  },
  en: {
    title: "A new version of Zad is here",
    news: [
      "«Zad Analysis»: one page that explains your month: money, home, health and family.",
      "Ask Zad «what should I buy, and where?»: essentials first, the shop, and the last price you paid.",
      "Your glucose tools now come first on the health page.",
      "Zad's alarm is yours to control: on or off, with the tone you like.",
    ],
    howTo: "Open Google Play and tap «Update». No update button? Remove Zad and install it from there. Your account is safe.",
    closing: "We improve Zad every day to make it better for you.",
    button: "Update Zad",
  },
  tr: {
    title: "Zad'ın yeni sürümü geldi",
    news: [
      "«Zad Analizi»: ayını tek sayfada anlatır: para, ev, sağlık ve aile.",
      "Zad'a «ne almalıyım, nereden?» diye sor: önce temel ihtiyaçlar, dükkân ve son ödediğin fiyat.",
      "Şeker araçların artık sağlık sayfasının başında.",
      "Zad alarmı senin elinde: aç, kapat ve sesini seç.",
    ],
    howTo: "Google Play'i aç ve «Güncelle»ye dokun. Düğme yok mu? Zad'ı kaldırıp oradan yükle. Hesabın güvende.",
    closing: "Sana daha iyi bir deneyim için Zad'ı her gün geliştiriyoruz.",
    button: "Zad'ı güncelle",
  },
};

/** يقرأ رقم النسخة الحالية من صفحة جوجل بلاي العامة (شكل `[[["1.4.3"]]`). */
export function liveVersion(html: string): string | null {
  return html.match(/\[\[\["(\d+\.\d+\.\d+)"\]\]/)?.[1] ?? null;
}

export type ReleaseNewsDecision =
  | { send: true; reason: "live" }
  | { send: false; reason: "already_sent" | "not_live_yet" };

/** قرار الكرون: يتبعت تلقائي مرة واحدة بس، وبعد ما الإصدار يظهر فعلاً على جوجل بلاي. */
export function decideReleaseNews(
  input: { alreadySent: boolean; live: string | null; target?: string },
): ReleaseNewsDecision {
  if (input.alreadySent) return { send: false, reason: "already_sent" };
  if (input.live !== (input.target ?? RELEASE.version)) {
    return { send: false, reason: "not_live_yet" };
  }
  return { send: true, reason: "live" };
}

/** واحد لكل إصدار: القيد الفريد (user_id, dedupe_key) هو اللي بيمنع التكرار. */
export const RELEASE_KEY = `update:${RELEASE.version}`;

export const UPDATE_TEXT = {
  readFailed: "ماقدرتش أقرا الناس دلوقتي. جرّب تاني.",
  sending: "ببعت…",
} as const;

export function releaseNews(dialect: DialectCode): { title: string; telegram: string; push: string; button: string } {
  const w = dialect === "EN" ? RELEASE.en : dialect === "TR" ? RELEASE.tr : RELEASE.ar;
  const say = (text: string) => inDialect(text, dialect);
  const telegram = [w.title, "", ...w.news.map((n) => `• ${n}`), "", w.howTo, "", w.closing].map(say).join("\n");
  return { title: say(w.title), telegram, push: say(w.howTo), button: say(w.button) };
}

export interface Person {
  userId: string;
  chatId: number | null;
}

/** كل شخص مرة واحدة: المربوط بتليجرام بشاته، والباقي على الموبايل. الطفل على الموبايل بس: رسالة تليجرام فيها كلام عن إعلانات. */
export function whoToTell(
  linked: readonly { user_id: string | null; chat_id: number | string | null }[],
  phones: readonly { user_id: string | null }[],
  children: readonly { user_id: string | null }[],
): Person[] {
  const people = new Map<string, Person>();
  const child = new Set(children.map((c) => c.user_id));
  for (const l of linked) {
    const chatId = Number(l.chat_id);
    if (!l.user_id || child.has(l.user_id) || l.chat_id === null || !Number.isFinite(chatId)) continue;
    people.set(l.user_id, { userId: l.user_id, chatId });
  }
  for (const p of phones) {
    if (p.user_id && !people.has(p.user_id)) people.set(p.user_id, { userId: p.user_id, chatId: null });
  }
  return [...people.values()];
}

export interface ReleasePorts {
  /** false = الخبر وصله قبل كده. */
  claim: (p: Person) => Promise<boolean>;
  telegram: (p: Person) => Promise<void>;
  push: (p: Person) => Promise<string>;
  /** ماوصلش: الحجز يتفك، عشان الضغطة الجاية تجرّبه تاني. */
  release: (p: Person) => Promise<void>;
}

export interface ReleaseResult {
  telegram: number;
  phone: number;
  already: number;
  failed: number;
}

const BATCH = 5;

export async function sendRelease(people: readonly Person[], ports: ReleasePorts): Promise<ReleaseResult> {
  const r: ReleaseResult = { telegram: 0, phone: 0, already: 0, failed: 0 };
  const one = async (p: Person) => {
    try {
      if (!await ports.claim(p)) {
        r.already++;
        return;
      }
    } catch {
      r.failed++;
      return;
    }
    if (p.chatId !== null) {
      try {
        await ports.telegram(p);
        r.telegram++;
        return;
      } catch { /* قفل البوت؟ يبقى الموبايل */ }
    }
    if (await ports.push(p).catch(() => "failed") === "sent") {
      r.phone++;
      return;
    }
    r.failed++;
    await ports.release(p).catch(() => {});
  };
  for (let i = 0; i < people.length; i += BATCH) await Promise.all(people.slice(i, i + BATCH).map(one));
  return r;
}

export function releaseQuestion(people: readonly Person[]): string {
  if (!people.length) return "مفيش حد مربوط بتليجرام ولا عنده إشعارات.";
  const chats = people.filter((p) => p.chatId !== null).length;
  const news = releaseNews("EG");
  return [
    `خبر ${RELEASE.version}: ${chats} على تليجرام، و${people.length - chats} إشعار على الموبايل. كل واحد مرة واحدة.`,
    `ابعته بعد ما تشوف ${RELEASE.version} على جوجل بلاي.`,
    `— على تليجرام:\n${news.telegram}`,
    `— على الموبايل:\n${news.title}\n${news.push}`,
  ].join("\n\n");
}

export function releaseDone(r: ReleaseResult): string {
  const parts = [
    r.telegram ? `${r.telegram} على تليجرام` : "",
    r.phone ? `${r.phone} على الموبايل` : "",
    r.already ? `${r.already} وصلهم قبل كده` : "",
    r.failed ? `${r.failed} ماوصلهمش، دوس /update تاني` : "",
  ].filter(Boolean);
  return parts.length ? `${parts.join("، ")}.` : "مااتبعتش لحد.";
}
