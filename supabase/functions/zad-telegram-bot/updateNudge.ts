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
  version: "1.4.5",
  ar: {
    title: "زاد نزل له تحديث جديد",
    news: [
      "وزّع شغل البيت من الشات. جرّب تكتب: «بابا يجيب العيش واللبن، وسارة تودّي ماما الدكتور بكرة ٥». زاد يبلّغ كل واحد ويتابع معاه.",
      "وبعدها اسأله: «إيه اللي فاضل ومين عليه إيه؟» ولو نازل تشتري، دوس «خطة الشرا» في الرئيسية: تشتري إيه ومنين.",
      "نغمة المنبّه بقت في صفحة حسابك: اختارها وجرّبها. المنبّهات القديمة اعملها من جديد عشان تاخد النغمة.",
      "من حسابك كمان: تختار التطبيقات اللي زاد يقرا إشعاراتها، زي أبشر والصيدلية، وأماكنك عشان يفكّرك وإنت جنب المحل.",
      "«مواعيد التقويم» ماكانتش بتتفعّل، واتصلّحت: فعّلها وزاد يفكّرك بمواعيد موبايلك.",
      "الرقم الكبير في الرئيسية بقى الفلوس اللي معاك فعلاً، والمحجوز للفواتير سطر لوحده. ولما ينزلّك مبلغ كبير زاد يسألك: ده المرتب؟ أبدأ الشهر؟",
    ],
    howTo: "افتح جوجل بلاي ودوس «تحديث». مفيش زرار تحديث؟ امسح زاد ونزّله من هناك، وحسابك محفوظ.",
    closing: "بنطوّر زاد كل يوم عشان تجربتك تبقى أحسن.",
    button: "حدّث زاد",
  },
  en: {
    title: "A new version of Zad is here",
    news: [
      "Share out the housework from the chat. Try typing: «Dad gets the bread and milk, and Sara takes Mum to the doctor tomorrow at 5». Zad tells each person and follows up.",
      "Then ask: «What is left, and who has it?» Going shopping? Tap «Shopping plan» on Home: what to buy and where.",
      "The alarm tone is now on your account page: pick it and try it. Set your old alarms again so they use the new tone.",
      "Also there: choose which apps' notifications Zad may read, such as a pharmacy or a delivery app, and add your places so it reminds you near the shop.",
      "The «Calendar events» switch did not work, and now it does: turn it on and Zad reminds you of your phone's events.",
      "The big figure on Home is now the money you really have, with what is held for bills on its own line. When a large amount comes in, Zad asks whether it is your salary and starts the month.",
    ],
    howTo: "Open Google Play and tap «Update». No update button? Remove Zad and install it from there. Your account is safe.",
    closing: "We improve Zad every day to make it better for you.",
    button: "Update Zad",
  },
  tr: {
    title: "Zad'ın yeni sürümü geldi",
    news: [
      "Ev işlerini sohbetten paylaştır. Şunu yazmayı dene: «Babam ekmek ve süt alsın, Sara yarın 5'te annemi doktora götürsün». Zad herkese haber verir ve takip eder.",
      "Sonra sor: «Ne kaldı, kimde ne var?» Alışverişe mi çıkıyorsun? Ana sayfada «Alışveriş planı»na dokun: ne alacağını ve nereden alacağını söyler.",
      "Alarm sesi artık hesap sayfanda: seç ve dene. Yeni sesi kullanmaları için eski alarmlarını yeniden kur.",
      "Yine hesabında: Zad'ın hangi uygulamaların bildirimlerini okuyacağını seç, örneğin eczane veya kargo; yerlerini ekle, markete yaklaşınca hatırlatsın.",
      "«Takvim etkinlikleri» düğmesi çalışmıyordu, düzeldi: aç, Zad telefonundaki etkinlikleri hatırlatsın.",
      "Ana sayfadaki büyük rakam artık gerçekten elindeki para; faturalara ayrılan ayrı satırda. Büyük bir tutar gelince Zad maaşın mı diye sorar ve ayı başlatır.",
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
