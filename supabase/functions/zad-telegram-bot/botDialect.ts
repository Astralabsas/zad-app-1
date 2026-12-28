// رسايل البوت الثابتة بلهجة العميل (٢٠٢٦-٠٩-١٤).
//
// ردود العقل بقت بلهجة العميل (`_shared/dialect.ts`)، بس البوت نفسه عنده ~٤٠ رسالة ثابتة
// («اختار من تحت»، «تمام، ملغيته»...) كلها مصري — فالسعودي بياخد رد العقل سعودي والزرار بعده
// مصري. هنا ترجمة **مطابقة كاملة** للرسايل دي بس (مش استبدال كلمات جوه أي نص): رد العقل أو نص
// فيه اسم صنف بيعدّي زي ما هو، فمفيش خطر إن كلمة من كلام العميل تتغير.

import { arabicCurrencyWord, daysText, localizeArabicCurrencies } from "../_shared/arabicText.ts";
import { type DialectCode, normalizeLockedLanguage, resolveDialect } from "../_shared/dialect.ts";
import { inDialect } from "../_shared/gulfWording.ts";
import { wordNotice } from "../_shared/notifyWording.ts";
import { isolate, sanitizeName } from "./context.ts";
import { detectTextLanguage } from "./turnPayload.ts";

export type BotDialect = "EG" | "GULF" | "LEVANT" | "MAGHREB" | "EN" | "TR";

export function botDialectFor(code: DialectCode): BotDialect {
  switch (code) {
    case "SA": case "GULF": case "YE": case "IQ": return "GULF";
    case "LEVANT": return "LEVANT";
    case "MA": case "TN": case "DZ": case "LY": return "MAGHREB";
    case "EN": return "EN";
    case "TR": return "TR";
    default: return "EG";
  }
}

/**
 * لهجة شات العميل: ملفه ← كلامه ← بلد السوق/العملة، وآخر حاجة لغة واجهة تليجرام.
 *
 * لغة الواجهة كانت بتتحط كأنها «كلام العميل» فكانت بتسبق البلد: عميل مصري موبايله
 * إنجليزي كان بياخد «Sorry, I couldn't save your answer» (٢٠٢٦-٠٩-٢٩). دلوقتي بتتحسب بس
 * لو مفيش أي حاجة تانية تقول لهجته.
 */
export function chatBotDialect(input: {
  uiLanguage?: unknown;
  preferred?: unknown;
  text?: string | null;
  country?: unknown;
  currency?: unknown;
  uiEnglish?: boolean;
}): BotDialect {
  const textLang = input.text ? detectTextLanguage(input.text) : null;
  const uiLang = normalizeLockedLanguage(input.uiLanguage);
  const lockedLanguage = textLang ?? uiLang;
  const knowsOtherwise = [lockedLanguage, input.preferred, input.text, input.country, input.currency]
    .some((v) => String(v ?? "").trim() !== "");
  if (!knowsOtherwise && input.uiEnglish) return "EN";
  return botDialectFor(resolveDialect({
    lockedLanguage,
    preferred: input.preferred,
    text: input.text,
    country: input.country,
    currency: input.currency,
  }));
}

/** The customer's newest saved words that say a language; «[…]» rows are buttons and photos, not words. Pure. */
export function lastWordsOf(rows: ReadonlyArray<{ text?: string | null }> | null | undefined): string | null {
  return rows?.map((r) => String(r.text ?? "").trim()).find((t) => !t.startsWith("[") && detectTextLanguage(t) !== null) ?? null;
}

/** [مصري (الأصل في index.ts), خليجي, شامي, مغاربي, إنجليزي, تركي] */
const PHRASES: Array<[string, string, string, string, string, string]> = [
  // مكان أو ملف أو صورة اتبعتوا على تليجرام (incomingFile.ts).
  ["ملف الـPDF بقراه من التطبيق: لو كشف حساب، افتح «كشف الحساب» واضغط «اختيار الكشف». وهنا ابعته صورة وأنا أقراه.", "ملف الـPDF أقراه من التطبيق: إذا كان كشف حساب، افتح «كشف الحساب» واضغط «اختيار الكشف». وهنا أرسله صورة وأقراه لك.", "ملف الـPDF بقراه من التطبيق: إذا كشف حساب، افتح «كشف الحساب» واضغط «اختيار الكشف». وهون ابعته صورة وبقراه.", "ملف الـPDF كنقراه من التطبيق: إلا كان كشف حساب، حل «كشف الحساب» وضغط على «اختيار الكشف». وهنا صيفطو صورة ونقراه.", "I read PDF files in the app: for a bank statement, open «Statement» and tap «Choose statement». Here, send it as a photo and I'll read it.", "PDF dosyalarını uygulamada okuyorum: hesap özeti ise «Ekstre» bölümünü açıp «Ekstre seç» seçeneğine dokunun. Buraya fotoğraf olarak gönderirseniz okurum."],
  ["الصورة دي مابعرفش أفتحها كملف. ابعتها كصورة عادية وأنا أقراها.", "الصورة هذي ما أقدر أفتحها كملف. أرسلها كصورة عادية وأقراها لك.", "هالصورة ما بقدر إفتحها كملف. ابعتها كصورة عادية وبقراها.", "هاد الصورة ما نقدرش نحلها كملف. صيفطها كصورة عادية ونقراها.", "I can't open this picture as a file. Send it as a normal photo and I'll read it.", "Bu resmi dosya olarak açamıyorum. Normal fotoğraf olarak gönderin, okuyayım."],
  ["النوع ده لسه مابعرفش أفتحه هنا. اكتبهولي، أو ابعته فويس أو صورة.", "النوع هذا للحين ما أقدر أفتحه هنا. اكتبه لي، أو أرسله فويس أو صورة.", "هالنوع لسا ما بقدر إفتحه هون. اكتبلي ياه، أو ابعته فويس أو صورة.", "هاد النوع مازال ما نقدرش نحلو هنا. كتبو ليا، ولا صيفطو فويس ولا صورة.", "I can't open this kind here yet. Write it to me, or send a voice note or a photo.", "Bu türü burada henüz açamıyorum. Yazın ya da sesli mesaj veya fotoğraf gönderin."],
  ["عرفت مكانك التقريبي. اسألني: «أشتري إيه ومنين وإيه الأرخص؟»، أو قولّي أدوّرلك على إيه قريب منك.", "عرفت مكانك التقريبي. اسألني: «وش أشتري ومن وين وأيش الأرخص؟»، أو قول لي وش أدوّر لك قريب منك.", "عرفت مكانك التقريبي. اسألني: «شو أشتري ومن وين وشو الأرخص؟»، أو قلّي شو دوّرلك قريب منك.", "عرفت بلاصتك التقريبية. سولني: «شنو نشري ومنين وشنو الأرخص؟»، ولا قول ليا شنو نقلب ليك قريب منك.", "I know roughly where you are. Ask me «What should I buy, where, and what's cheapest?», or tell me what to look for nearby.", "Yaklaşık nerede olduğunuzu biliyorum. Bana «Ne alayım, nereden, en ucuzu hangisi?» diye sorun ya da yakında ne arayacağımı söyleyin."],
  ["مكانك مابيتحفظش لأن حسابك حساب طفل.", "مكانك ما ينحفظ لأن حسابك حساب طفل.", "مكانك ما بينحفظ لأن حسابك حساب طفل.", "بلاصتك ما كتسجلش حيت حسابك ديال طفل.", "Your location isn't saved because yours is a child account.", "Hesabınız çocuk hesabı olduğu için konumunuz kaydedilmiyor."],
  ["معلش، مقدرتش أحفظ مكانك. ابعته تاني كمان شوية.", "معليش، ما قدرت أحفظ مكانك. أرسله مرة ثانية بعد شوي.", "معليش، ما قدرت إحفظ مكانك. ابعته مرة تانية بعد شوي.", "سمحلي، ما قدرتش نحفظ بلاصتك. عاود صيفطها من بعد شوية.", "Sorry, I couldn't save your location. Send it again in a bit.", "Üzgünüm, konumunuzu kaydedemedim. Biraz sonra tekrar gönderin."],
  // حدود الصور (entitlement.ts).
  ["خلصت صورك المجانية (٢ كل ساعتين) — بترجع لوحدها. تقدر تكتب الفاتورة هنا، أو تشاهد إعلان في التطبيق وتاخد صورة زيادة.", "خلصت صورك المجانية (٢ كل ساعتين) — ترجع لحالها. تقدر تكتب الفاتورة هنا، أو تشوف إعلان في التطبيق وتاخذ صورة زيادة.", "خلصت صورك المجانية (٢ كل ساعتين) — بترجع لحالها. فيك تكتب الفاتورة هون، أو تشوف إعلان بالتطبيق وتاخد صورة زيادة.", "سالاو التصاور المجانيين ديالك (٢ كل ساعتين) — كيرجعو بوحدهم. تقدر تكتب الفاتورة هنا، ولا تشوف إعلان فالتطبيق وتاخد صورة زيادة.", "You've used your free photos (2 every 2 hours) — they come back on their own. You can type the receipt here, or watch an ad in the app for one more photo.", "Ücretsiz fotoğraf hakkınız bitti (2 saatte 2) — kendiliğinden yenilenir. Fişi buraya yazabilir ya da uygulamada reklam izleyip bir fotoğraf daha alabilirsiniz."],
  ["خلصت صور النهارده المجانية (٣ في اليوم) — بترجع بكرة. تقدر تكتب الفاتورة هنا، أو تشاهد إعلان في التطبيق وتاخد صورة زيادة.", "خلصت صور اليوم المجانية (٣ في اليوم) — ترجع بكرة. تقدر تكتب الفاتورة هنا، أو تشوف إعلان في التطبيق وتاخذ صورة زيادة.", "خلصت صور اليوم المجانية (٣ باليوم) — بترجع بكرا. فيك تكتب الفاتورة هون، أو تشوف إعلان بالتطبيق وتاخد صورة زيادة.", "سالاو التصاور المجانيين ديال اليوم (٣ فالنهار) — كيرجعو غدا. تقدر تكتب الفاتورة هنا، ولا تشوف إعلان فالتطبيق وتاخد صورة زيادة.", "You've used today's free photos (3 a day) — they come back tomorrow. You can type the receipt here, or watch an ad in the app for one more photo.", "Bugünkü ücretsiz fotoğraf hakkınız bitti (günde 3) — yarın yenilenir. Fişi buraya yazabilir ya da uygulamada reklam izleyip bir fotoğraf daha alabilirsiniz."],
  ["خلصت صورك المجانية (٢ كل ساعتين) — بترجع لوحدها. تقدر تكتب الفاتورة هنا لحد ما ترجع.", "خلصت صورك المجانية (٢ كل ساعتين) — ترجع لحالها. تقدر تكتب الفاتورة هنا لين ترجع.", "خلصت صورك المجانية (٢ كل ساعتين) — بترجع لحالها. فيك تكتب الفاتورة هون لحد ما ترجع.", "سالاو التصاور المجانيين ديالك (٢ كل ساعتين) — كيرجعو بوحدهم. تقدر تكتب الفاتورة هنا حتى يرجعو.", "You've used your free photos (2 every 2 hours) — they come back on their own. You can type the receipt here until then.", "Ücretsiz fotoğraf hakkınız bitti (2 saatte 2) — kendiliğinden yenilenir. O zamana kadar fişi buraya yazabilirsiniz."],
  ["خلصت صور النهارده المجانية (٣ في اليوم) — بترجع بكرة. تقدر تكتب الفاتورة هنا لحد ما ترجع.", "خلصت صور اليوم المجانية (٣ في اليوم) — ترجع بكرة. تقدر تكتب الفاتورة هنا لين ترجع.", "خلصت صور اليوم المجانية (٣ باليوم) — بترجع بكرا. فيك تكتب الفاتورة هون لحد ما ترجع.", "سالاو التصاور المجانيين ديال اليوم (٣ فالنهار) — كيرجعو غدا. تقدر تكتب الفاتورة هنا حتى يرجعو.", "You've used today's free photos (3 a day) — they come back tomorrow. You can type the receipt here until then.", "Bugünkü ücretsiz fotoğraf hakkınız bitti (günde 3) — yarın yenilenir. O zamana kadar fişi buraya yazabilirsiniz."],
  // «تمام» / «قولّي أكتر» تحت مبادرة (بلاغ المالك ١١/١١).
  ["تمام، معاك", "تمام، معك", "تمام، معك", "واخا، معاك", "OK, got it", "Tamam, anlaşıldı"],
  ["معلش، مش قادر أشرح دلوقتي — ابعتلي سؤالك وهرد عليك أول ما أقدر", "معليش، ما أقدر أشرح الحين — أرسل لي سؤالك وبرد عليك أول ما أقدر", "معليش، ما بقدر إشرح هلق — بعتلي سؤالك وبرد عليك أول ما إقدر", "سمحلي، ما نجمش نشرح توا — ابعثلي سؤالك ونرد عليك كيف نقدر", "Sorry, I can't explain right now — send me your question and I'll answer as soon as I can", "Üzgünüm, şu an açıklayamıyorum — sorunuzu gönderin, en kısa sürede yanıtlayayım"],
  ["اختار من تحت:", "اختر من تحت:", "اختار من تحت:", "ختار من تحت:", "Pick from below:", "Aşağıdan seçin:"],
  ["أهلاً! لو عندك كود ربط من تطبيق زاد ابعته كده: /start الكود", "هلا! إذا عندك كود ربط من تطبيق زاد أرسله كذا: /start الكود", "أهلين! إذا عندك كود ربط من تطبيق زاد ابعته هيك: /start الكود", "مرحبا! إلا عندك كود الربط من تطبيق زاد صيفطو هكا: /start الكود", "Hi! If you have a link code from the Zad app, send it like this: /start CODE", "Merhaba! Zad uygulamasından bir bağlantı kodunuz varsa şöyle gönderin: /start KOD"],
  ["الكود ده غلط أو منتهي — افتح تطبيق زاد واعمل كود ربط جديد.", "الكود هذا غلط أو منتهي — افتح تطبيق زاد وسوّ كود ربط جديد.", "هالكود غلط أو منتهي — افتح تطبيق زاد واعمل كود ربط جديد.", "هاد الكود غالط ولا سالا — حل تطبيق زاد ودير كود ربط جديد.", "That code is wrong or expired — open the Zad app and create a new link code.", "Bu kod hatalı veya süresi dolmuş — Zad uygulamasını açıp yeni bir bağlantı kodu oluşturun."],
  ["فشل الربط — الحساب ده ممكن يكون مربوط بيوزر تاني بالفعل.", "ما زبط الربط — يمكن الحساب هذا مربوط بمستخدم ثاني.", "ما زبط الربط — يمكن هالحساب مربوط بمستخدم تاني.", "الربط ما دازش — يمكن هاد الحساب مربوط بشي واحد آخر.", "Linking failed — this account may already be linked to another user.", "Bağlantı başarısız — bu hesap zaten başka bir kullanıcıya bağlı olabilir."],
  ["تم الربط. اختار من تحت:", "تم الربط. اختر من تحت:", "تم الربط. اختار من تحت:", "تربط. ختار من تحت:", "Linked. Pick from below:", "Bağlandı. Aşağıdan seçin:"],
  ["اختار من تحت، أو اسألني أي حاجة بالكلام العادي:", "اختر من تحت، أو اسألني أي شي بكلامك العادي:", "اختار من تحت، أو اسألني أي شي بالحكي العادي:", "ختار من تحت، ولا سولني على أي حاجة بالهضرة العادية:", "Pick from below, or just ask me anything:", "Aşağıdan seçin veya bana istediğiniz şeyi sorun:"],
  ["الحساب ده مش مربوط — افتح تطبيق زاد واعمل كود ربط.", "الحساب هذا مو مربوط — افتح تطبيق زاد وسوّ كود ربط.", "هالحساب مش مربوط — افتح تطبيق زاد واعمل كود ربط.", "هاد الحساب ماشي مربوط — حل تطبيق زاد ودير كود ربط.", "This account isn't linked — open the Zad app and create a link code.", "Bu hesap bağlı değil — Zad uygulamasını açıp bir bağlantı kodu oluşturun."],
  ["تمام، ملغيته", "تمام، ألغيته", "تمام، لغيتها", "واخا، لغيتها", "OK, cancelled", "Tamam, iptal edildi"],
  ["الطلب ده انتهت صلاحيته — ابعت الفاتورة تاني.", "الطلب هذا انتهى — أرسل الفاتورة مرة ثانية.", "هالطلب انتهت صلاحيته — ابعت الفاتورة مرة تانية.", "هاد الطلب سالا — صيفط الفاتورة عاوتاني.", "That request expired — send the receipt again.", "Bu isteğin süresi doldu — fişi tekrar gönderin."],
  ["معلش، ملقتش أصناف واضحة في الصورة دي.", "معليش، ما لقيت أصناف واضحة في الصورة هذي.", "معلش، ما لقيت أصناف واضحة بهالصورة.", "سمح ليا، ما لقيتش سلعة واضحة فهاد التصويرة.", "Sorry, I couldn't find clear items in this photo.", "Üzgünüm, bu fotoğrafta net ürünler bulamadım."],
  ["معلش، ملقتش أصناف ولا مبلغ واضح في الصورة دي.", "معليش، ما لقيت أصناف ولا مبلغ واضح في الصورة هذي.", "معلش، ما لقيت أصناف ولا مبلغ واضح بهالصورة.", "سمح ليا، ما لقيتش سلعة ولا مبلغ واضح فهاد التصويرة.", "Sorry, I couldn't find clear items or an amount in this photo.", "Üzgünüm, bu fotoğrafta net bir ürün veya tutar bulamadım."],
  ["الطلب ده انتهت صلاحيته — ابعت المصروف تاني.", "الطلب هذا انتهى — أرسل المصروف مرة ثانية.", "هالطلب انتهت صلاحيته — ابعت المصروف مرة تانية.", "هاد الطلب سالا — صيفط المصروف عاوتاني.", "That request expired — send the expense again.", "Bu isteğin süresi doldu — harcamayı tekrar gönderin."],
  ["حصلت مشكلة، جرب تاني.", "صارت مشكلة، جرب مرة ثانية.", "صارت مشكلة، جرب كمان مرة.", "وقع مشكل، عاود جرب.", "Something went wrong, try again.", "Bir sorun oluştu, tekrar deneyin."],
  ["معلش، التسجيل فشل — جرب تاني.", "معليش، ما انسجل — جرب مرة ثانية.", "معلش، ما انسجل — جرب كمان مرة.", "سمح ليا، ما تسجلش — عاود جرب.", "Sorry, saving failed — try again.", "Üzgünüm, kaydedilemedi — tekrar deneyin."],
  ["الطلب ده عدى عليه وقت طويل — ابعته تاني لو لسه عايزه.", "الطلب هذا صار له وقت طويل — أرسله مرة ثانية إذا لسا تبيه.", "هالطلب صارله وقت طويل — ابعته كمان مرة إذا لسا بدك ياه.", "هاد الطلب فات عليه بزاف — صيفطو عاوتاني إلا باقي بغيتيه.", "That request is too old — send it again if you still want it.", "Bu istek çok eski — hala istiyorsanız tekrar gönderin."],
  ["معلش، حصلت مشكلة — جرب تاني.", "معليش، صارت مشكلة — جرب مرة ثانية.", "معلش، صارت مشكلة — جرب كمان مرة.", "سمح ليا، وقع مشكل — عاود جرب.", "Sorry, something went wrong — try again.", "Üzgünüm, bir sorun oluştu — tekrar deneyin."],
  ["معلش، التنفيذ فشل — جرب تاني.", "معليش، ما تنفذ — جرب مرة ثانية.", "معلش، ما تنفذ — جرب كمان مرة.", "سمح ليا، ما تداراتش — عاود جرب.", "Sorry, that didn't go through — try again.", "Üzgünüm, işlem tamamlanamadı — tekrar deneyin."],
  ["معلش، مقدرتش أنزّل الرسالة الصوتية — جرب تاني.", "معليش، ما قدرت أنزّل الرسالة الصوتية — جرب مرة ثانية.", "معلش، ما قدرت نزّل الرسالة الصوتية — جرب كمان مرة.", "سمح ليا، ما قدرتش نحمّل الميساج الصوتي — عاود جرب.", "Sorry, I couldn't download the voice message — try again.", "Üzgünüm, sesli mesaj indirilemedi — tekrar deneyin."],
  ["معلش، مسمعتش كلام واضح في الرسالة الصوتية — جرب تاني.", "معليش، ما سمعت كلام واضح في الرسالة الصوتية — جرب مرة ثانية.", "معلش، ما سمعت حكي واضح بالرسالة الصوتية — جرب كمان مرة.", "سمح ليا، ما سمعتش كلام واضح فالميساج الصوتي — عاود جرب.", "Sorry, I couldn't hear anything clear in that voice message — try again.", "Üzgünüm, bu sesli mesajda net bir şey duyamadım — tekrar deneyin."],
  ["معلش، مقدرتش أنزّل الصورة — جرب تاني.", "معليش، ما قدرت أنزّل الصورة — جرب مرة ثانية.", "معلش، ما قدرت نزّل الصورة — جرب كمان مرة.", "سمح ليا، ما قدرتش نحمّل التصويرة — عاود جرب.", "Sorry, I couldn't download the photo — try again.", "Üzgünüm, fotoğraf indirilemedi — tekrar deneyin."],
  ["معلش، مقدرتش أقرا حاجة واضحة في الصورة دي — جرب صورة أوضح.", "معليش، ما قدرت أقرأ شي واضح في الصورة — جرب صورة أوضح.", "معلش، ما قدرت اقرا شي واضح بالصورة — جرب صورة أوضح.", "سمح ليا، ما قدرتش نقرا شي حاجة واضحة فالتصويرة — جرب وحدة واضحة كثر.", "Sorry, I couldn't read anything clear in that photo — try a clearer one.", "Üzgünüm, bu fotoğrafta net bir şey okuyamadım — daha net bir fotoğraf deneyin."],
  ["تمام، الإشعار ده هيتتجاهل ومش هيتسجل.", "تمام، الإشعار هذا بينتجاهل وما بينسجل.", "تمام، هالإشعار رح ينتجاهل وما رح ينسجل.", "واخا، هاد الإشعار غادي يتجاهل وما غاديش يتسجل.", "OK, that notification will be ignored and not recorded.", "Tamam, bu bildirim yok sayılacak ve kaydedilmeyecek."],
  ["الإشعار ده مش موجود أو اتقفل — جرّب ابعتلي المبلغ بنفسك.", "الإشعار هذا مو موجود أو انقفل — جرّب أرسل لي المبلغ بنفسك.", "هالإشعار مش موجود أو تسكّر — جرّب ابعتلي المبلغ بنفسك.", "هاد الإشعار ما كاينش ولا تسد — جرب صيفط ليا المبلغ براسك.", "That notification is gone or closed — try sending me the amount yourself.", "Bu bildirim artık yok veya kapatılmış — tutarı kendiniz göndermeyi deneyin."],
  ["استلمت ردك — هسألك تفاصيل لو احتجت أرقام أدق.", "وصلني ردك — بسألك تفاصيل إذا احتجت أرقام أدق.", "وصلني ردك — رح اسألك تفاصيل إذا احتجت أرقام أدق.", "وصلني الرد ديالك — غادي نسولك على تفاصيل إلا احتجت أرقام مضبوطة كثر.", "Got your reply — I'll ask for details if I need more exact numbers.", "Yanıtınızı aldım — daha kesin rakamlara ihtiyacım olursa ayrıntıları soracağım."],
  ["معلش، مقدرتش أنفذ القرار دلوقتي. جرب تاني.", "معليش، ما قدرت أنفذ القرار الحين. جرب مرة ثانية.", "معلش، ما قدرت نفّذ القرار هلق. جرب كمان مرة.", "سمح ليا، ما قدرتش ندير القرار دابا. عاود جرب.", "Sorry, I couldn't apply that decision right now. Try again.", "Üzgünüm, bu kararı şu an uygulayamadım. Tekrar deneyin."],
  ["فيه عملية متسجلة بنفس المبلغ في نفس الوقت تقريبًا. افتح التطبيق وقولي دي نفس المعاملة ولا لأ.", "فيه عملية مسجلة بنفس المبلغ في نفس الوقت تقريباً. افتح التطبيق وقل لي هي نفس العملية ولا لا.", "في عملية مسجلة بنفس المبلغ بنفس الوقت تقريباً. افتح التطبيق وقلي هي نفس المعاملة ولا لأ.", "كاينة عملية مسجلة بنفس المبلغ فنفس الوقت تقريباً. حل التطبيق وقول ليا واش هي نفس المعاملة ولا لا.", "There's a transaction with the same amount at about the same time. Open the app and tell me if it's the same one.", "Yaklaşık aynı saatte aynı tutarda bir işlem daha var. Uygulamayı açıp aynı işlem olup olmadığını söyleyin."],
  ["الطلب ده انتهت صلاحيته.", "الطلب هذا انتهى.", "هالطلب انتهت صلاحيته.", "هاد الطلب سالا.", "That request expired.", "Bu isteğin süresi doldu."],
  ["القرار موصلش لحالة نهائية. افتح التطبيق وراجع العملية.", "القرار ما وصل لحالة نهائية. افتح التطبيق وراجع العملية.", "القرار ما وصل لحالة نهائية. افتح التطبيق وراجع العملية.", "القرار ما وصلش لحالة نهائية. حل التطبيق وراجع العملية.", "That decision didn't reach a final state. Open the app and check the transaction.", "Bu karar kesin bir sonuca ulaşmadı. Uygulamayı açıp işlemi kontrol edin."],
  ["الطلب ده مش موجود.", "الطلب هذا مو موجود.", "هالطلب مش موجود.", "هاد الطلب ما كاينش.", "That request doesn't exist.", "Bu istek mevcut değil."],
  ["معرفتش أوصله دلوقتي — افتح زاد واهتم بيه من هناك", "ما قدرت أوصل له الحين — افتح زاد واهتم فيه من هناك", "ما قدرت وصلّه هلق — افتح زاد واهتم فيه من هونيك", "ما قدرتش نوصل ليه دابا — حل زاد وتهلا فيه من تما", "I couldn't reach them right now — open Zad and look after them there", "Şu an ulaşamadım — Zad'ı açıp oradan ilgilenin"],
  ["الطلب ده اتصرف فيه خلاص.", "الطلب هذا انتهينا منه.", "هالطلب خلصنا منه.", "هاد الطلب تسالا.", "That request is already handled.", "Bu istek zaten işlendi."],
  ["تمام، ملغي.", "تمام، ألغيته.", "تمام، لغيته.", "واخا، تلغى.", "OK, cancelled.", "Tamam, iptal edildi."],
  ["معلش، مقدرتش أنفذها — جرب تاني كمان شوية.", "معليش، ما قدرت أنفذها — جرب بعد شوي.", "معلش، ما قدرت نفّذها — جرب بعد شوي.", "سمح ليا، ما قدرتش نديرها — عاود جرب من بعد شوية.", "Sorry, I couldn't do it — try again in a bit.", "Üzgünüm, yapamadım — biraz sonra tekrar deneyin."],
  ["مقدرتش أحسب الرصيد دلوقتي — جرب تاني بعد شوية.", "ما قدرت أحسب الرصيد الحين — جرب بعد شوي.", "ما قدرت احسب الرصيد هلق — جرب بعد شوي.", "ما قدرتش نحسب الرصيد دابا — عاود جرب من بعد شوية.", "I couldn't work out the balance right now — try again in a bit.", "Şu an bakiyeyi hesaplayamadım — biraz sonra tekrar deneyin."],
  ["مفيش تنبيهات معلقة دلوقتي", "ما فيه تنبيهات معلقة الحين", "ما في تنبيهات معلقة هلق", "ما كاين حتى تنبيه معلق دابا", "No pending alerts right now", "Şu an bekleyen uyarı yok"],
  ["الطلب ده مش موجود أو مش بتاعك.", "الطلب هذا مو موجود أو مو حقك.", "هالطلب مش موجود أو مش إلك.", "هاد الطلب ما كاينش ولا ماشي ديالك.", "That request doesn't exist or isn't yours.", "Bu istek mevcut değil veya size ait değil."],
  ["مقدرتش أربط الفاتورة بإشعار البنك دلوقتي — رد على إشعار البنك الأول، أو ابعت الفاتورة تاني.", "ما قدرت أربط الفاتورة بإشعار البنك الحين — رد على إشعار البنك أول، أو أرسل الفاتورة مرة ثانية.", "ما قدرت اربط الفاتورة بإشعار البنك هلق — جاوب على إشعار البنك أول، أو ابعت الفاتورة تاني.", "ما قدرتش نربط الفاتورة بإشعار البنك دابا — جاوب على إشعار البنك الأول، ولا عاود صيفط الفاتورة.", "I couldn't link the receipt to the bank notification right now — answer the bank notification first, or send the receipt again.", "Fişi şu an banka bildirimiyle eşleştiremedim — önce banka bildirimini yanıtlayın veya fişi tekrar gönderin."],
  ["الطلب ده اتعامل معاه قبل كده.", "الطلب هذا تعاملنا معه من قبل.", "هالطلب تعاملنا معه قبل.", "هاد الطلب تدار من قبل.", "That request was already handled.", "Bu istek daha önce işlendi."],
  ["تمام، ملغي", "تمام، ألغيته", "تمام، لغيته", "واخا، تلغى", "OK, cancelled", "Tamam, iptal edildi"],
  ["الطلب ده انتهت صلاحيته — ابعت الصورة تاني.", "الطلب هذا انتهى — أرسل الصورة مرة ثانية.", "هالطلب انتهت صلاحيته — ابعت الصورة كمان مرة.", "هاد الطلب سالا — صيفط التصويرة عاوتاني.", "That request expired — send the photo again.", "Bu isteğin süresi doldu — fotoğrafı tekrar gönderin."],
  ["تقصد جرعة مين؟ دوس على زرار صاحبها.", "تقصد جرعة مين؟ اضغط زر صاحبها.", "قصدك جرعة مين؟ اكبس زر صاحبها.", "شكون صاحب الجرعة؟ بزّك على الزر ديالو.", "Whose dose do you mean? Press that person's button.", "Kimin dozunu kastediyorsunuz? O kişinin düğmesine basın."],
  ["ماسجلتش حاجة. ابعت الصورة تاني واكتب في التعليق «دوا» وبعدها اسمه، زي «دوا تيتا».", "ما سجلت شي. أرسل الصورة مرة ثانية واكتب في التعليق «دوا» وبعدها الاسم، مثل «دوا تيتا».", "ما سجلت شي. ابعت الصورة كمان مرة واكتب بالتعليق «دوا» وبعدها الاسم، متل «دوا تيتا».", "ما سجلت والو. صيفط التصويرة عاوتاني وكتب فالتعليق «دوا» ومن بعد السمية، بحال «دوا تيتا».", "Nothing was saved. Send the photo again with the caption «دوا» followed by the name, e.g. «دوا تيتا».", "Hiçbir şey kaydedilmedi. Fotoğrafı tekrar gönderip açıklamaya «دوا» ve ardından adı yazın, örn. «دوا تيتا»."],
  ["مقدرتش أعرف ده مين دلوقتي. ابعت الصورة تاني.", "ما قدرت أعرف مين هذا الحين. أرسل الصورة مرة ثانية.", "ما قدرت أعرف مين هاد هلق. ابعت الصورة كمان مرة.", "ما قدرتش نعرف شكون هادا دابا. صيفط التصويرة عاوتاني.", "I couldn't tell who that is right now. Send the photo again.", "Şu an bunun kim olduğunu anlayamadım. Fotoğrafı tekrar gönderin."],
  ["مقدرتش أعرف ده مين دلوقتي. قولّي اسمه في رسالة.", "ما قدرت أعرف مين هذا الحين. قل لي الاسم في رسالة.", "ما قدرت أعرف مين هاد هلق. قلّي اسمه برسالة.", "ما قدرتش نعرف شكون هادا دابا. قول ليا السمية فرسالة.", "I couldn't tell who that is right now. Tell me the name in a message.", "Şu an bunun kim olduğunu anlayamadım. Adını mesajla yazın."],
  ["الطلب ده انتهت صلاحيته — ابعت تفاصيل الدواء تاني.", "الطلب هذا انتهى — أرسل تفاصيل الدواء مرة ثانية.", "هالطلب انتهت صلاحيته — ابعت تفاصيل الدوا كمان مرة.", "هاد الطلب سالا — صيفط تفاصيل الدوا عاوتاني.", "That request expired — send the medicine details again.", "Bu isteğin süresi doldu — ilaç ayrıntılarını tekrar gönderin."],
  ["السؤال ده مش موجود أو مش بتاعك.", "السؤال هذا مو موجود أو مو حقك.", "هالسؤال مش موجود أو مش إلك.", "هاد السؤال ما كاينش ولا ماشي ديالك.", "That question doesn't exist or isn't yours.", "Bu soru mevcut değil veya size ait değil."],
  ["رديت على السؤال ده قبل كده.", "رديت على السؤال هذا من قبل.", "رديت على هالسؤال قبل.", "جاوبتي على هاد السؤال من قبل.", "You already answered that question.", "Bu soruyu zaten yanıtladınız."],
  ["السؤال ده قديم — هسأل تاني في المرة الجاية.", "السؤال هذا قديم — بسأل مرة ثانية المرة الجاية.", "هالسؤال قديم — رح اسأل كمان مرة المرة الجاية.", "هاد السؤال قديم — غادي نعاود نسول المرة الجاية.", "That question is old — I'll ask again next time.", "Bu soru eski — bir dahaki sefere tekrar soracağım."],
  ["معلش، مقدرتش أحفظ ده دلوقتي — جرّب تاني.", "معليش، ما قدرت أحفظ هذا الحين — جرّب مرة ثانية.", "معلش، ما قدرت احفظ هالشي هلق — جرّب كمان مرة.", "سمح ليا، ما قدرتش نحفظ هادشي دابا — عاود جرب.", "Sorry, I couldn't save that right now — try again.", "Üzgünüm, bunu şu an kaydedemedim — tekrar deneyin."],
  ["خلاص، مش هسألك عن المخزون بالليل تاني. لو حبيت أرجع أسأل، قولّي.", "خلاص، ما راح أسألك عن المخزون بالليل مرة ثانية. إذا تبيني أرجع أسأل، قول لي.", "خلص، ما رح اسألك عن المونة بالليل بعد هيك. إذا بدك ارجع اسأل، قلّي.", "صافي، ما غاديش نسولك على الخزين فالليل عاوتاني. إلا بغيتي نرجع نسول، قولها ليا.", "OK, I won't ask about your stock at night anymore. If you want me to ask again, just tell me.", "Tamam, artık geceleri stok durumunuzu sormayacağım. Tekrar sormamı isterseniz söylemeniz yeterli."],
  ["معلش، مقدرتش أحفظ إجابتك — جرّب تاني.", "معليش، ما قدرت أحفظ إجابتك — جرّب مرة ثانية.", "معلش، ما قدرت احفظ جوابك — جرّب كمان مرة.", "سمح ليا، ما قدرتش نحفظ الجواب ديالك — عاود جرب.", "Sorry, I couldn't save your answer — try again.", "Üzgünüm, yanıtınızı kaydedemedim — tekrar deneyin."],
  ["تم", "تم", "تم", "تم", "Done", "Tamam"],
  ["العملية دي اتقفلت من قبل من غير تسجيل. لو لسه عايز تسجلها، ابعتلي المبلغ والمكان.", "العملية هذي انقفلت من قبل بدون تسجيل. إذا لسه تبي تسجلها، أرسل لي المبلغ والمكان.", "هالعملية تسكرت من قبل بلا تسجيل. إذا بعدك بدك تسجلها، ابعتلي المبلغ والمحل.", "هاد العملية تسدات من قبل بلا ما تتسجل. إلا باقي بغيتي تسجلها، صيفط ليا المبلغ والبلاصة.", "That transaction was already closed without being recorded. If you still want it recorded, send me the amount and place.", "Bu işlem daha önce kaydedilmeden kapatılmıştı. Hâlâ kaydetmek istiyorsanız tutarı ve yeri gönderin."],
  ["تمام، العملية اترفضت ومش هتتحسب.", "تمام، رفضت العملية وما بتنحسب.", "تمام، رفضت العملية وما رح تنحسب.", "واخا، العملية ترفضات وما غاديش تتحسب.", "OK, the transaction was rejected and won't count.", "Tamam, işlem reddedildi ve hesaba katılmayacak."],
  ["العملية كانت متسجلة بالفعل، وماتكررتش.", "العملية مسجلة من قبل، وما تكررت.", "العملية كانت مسجلة من قبل، وما تكررت.", "العملية كانت مسجلة من قبل، وما تعاودتش.", "That transaction was already recorded, and it wasn't duplicated.", "Bu işlem zaten kaydedilmişti ve tekrarlanmadı."],
  ["تمام، اتأكدت واتسجلت مرة واحدة.", "تمام، تأكدت وانسجلت مرة وحدة.", "تمام، تأكدت وانسجلت مرة وحدة.", "واخا، تأكدات وتسجلات مرة وحدة.", "OK, confirmed and recorded once.", "Tamam, onaylandı ve bir kez kaydedildi."],
  ["اتحسبت مرة واحدة بالفعل.", "انحسبت مرة وحدة من قبل.", "انحسبت مرة وحدة من قبل.", "تحسبات مرة وحدة من قبل.", "It was already counted once.", "Zaten bir kez sayılmıştı."],
  ["تمام، اعتبرتهم معاملة واحدة ومش هتتحسب مرتين.", "تمام، اعتبرتهم عملية وحدة وما بتنحسب مرتين.", "تمام، اعتبرتهم معاملة وحدة وما رح تنحسب مرتين.", "واخا، حسبتهم معاملة وحدة وما غاديش تتحسب جوج مرات.", "OK, I treated them as one transaction — it won't count twice.", "Tamam, bunları tek bir işlem olarak saydım — iki kez hesaplanmayacak."],
];

/** بدايات رسايل فيها متغيرات (اسم صنف/مبلغ) — بتتبدل البداية بس والباقي زي ما هو. */
const PREFIXES: Array<[string, string, string, string, string, string]> = [
  ["اتسجل: ", "انسجل: ", "انسجل: ", "تسجل: ", "Logged: ", "Kaydedildi: "],
  ["تنفذ: ", "تنفذ: ", "تنفّذ: ", "تدار: ", "Done: ", "Tamamlandı: "],
  // أزرار تذكير الجرعة (٢٠٢٦-٠٩-١٩) — «أخدت الجرعة» / «فكّرني بعدين».
  ["تمام، هسكت 15 دقيقة وأفكّرك تاني.", "تمام، بسكت 15 دقيقة وأذكّرك مرة ثانية.", "تمام، رح اسكت 15 دقيقة وذكّرك كمان مرة.", "واخا، غادي نسكت 15 دقيقة ونفكّرك عاوتاني.", "OK, I'll hold off for 15 minutes and remind you again.", "Tamam, 15 dakika bekleyip tekrar hatırlatacağım."],
  ["التذكير ده مش موجود عندي — افتح صفحة الصيدلية في التطبيق وسجّل الجرعة من هناك.", "التذكير هذا مو موجود عندي — افتح صفحة الصيدلية في التطبيق وسجّل الجرعة من هناك.", "هالتذكير مش موجود عندي — افتح صفحة الصيدلية بالتطبيق وسجّل الجرعة من هناك.", "هاد التذكير ما كاينش عندي — حل صفحة الصيدلية فالتطبيق وسجّل الجرعة من تما.", "I don't have that reminder — open the pharmacy screen in the app and log the dose there.", "Bu hatırlatıcı bende yok — uygulamadaki eczane ekranını açıp dozu oradan kaydedin."],
  ["التذكير ده قديم ومش مربوط بدوا محدد — سجّل الجرعة من صفحة الصيدلية في التطبيق.", "التذكير هذا قديم ومو مرتبط بدواء محدد — سجّل الجرعة من صفحة الصيدلية في التطبيق.", "هالتذكير قديم ومش مربوط بدوا محدد — سجّل الجرعة من صفحة الصيدلية بالتطبيق.", "هاد التذكير قديم وماشي مربوط بشي دوا معين — سجّل الجرعة من صفحة الصيدلية فالتطبيق.", "That reminder is old and isn't tied to a specific medicine — log the dose from the pharmacy screen in the app.", "Bu hatırlatıcı eski ve belirli bir ilaca bağlı değil — dozu uygulamadaki eczane ekranından kaydedin."],
  ["معلش، مقدرتش أأجّل التذكير — هفضل أفكّرك زي ما هو.", "معليش، ما قدرت أأجّل التذكير — بأفضل أذكّرك مثل ما هو.", "معلش، ما قدرت أجّل التذكير — رح ضل ذكّرك متل ما هو.", "سمح ليا، ما قدرتش نأجّل التذكير — غادي نبقى نفكّرك بحالو.", "Sorry, I couldn't snooze that reminder — I'll keep reminding you as scheduled.", "Üzgünüm, bu hatırlatıcıyı erteleyemedim — planlandığı gibi hatırlatmaya devam edeceğim."],
  ["معلش، مقدرتش أسجّل الجرعة دلوقتي — ماتسجلتش، جرّب من صفحة الصيدلية في التطبيق.", "معليش، ما قدرت أسجّل الجرعة الحين — ما انسجلت، جرّب من صفحة الصيدلية في التطبيق.", "معلش، ما قدرت سجّل الجرعة هلق — ما انسجلت، جرّب من صفحة الصيدلية بالتطبيق.", "سمح ليا، ما قدرتش نسجّل الجرعة دابا — ما تسجلاتش، جرب من صفحة الصيدلية فالتطبيق.", "Sorry, I couldn't log the dose right now — it was NOT saved. Try the pharmacy screen in the app.", "Üzgünüm, dozu şu an kaydedemedim — KAYDEDİLMEDİ. Uygulamadaki eczane ekranından deneyin."],
  // «✏️ المبلغ غلط» على اقتراح الإشعار البنكي (٢٠٢٦-٠٩-٢٥).
  ["تمام، شلت الرقم الغلط ومش هيتحسب. ابعتلي المبلغ الصح كده: «صرفت ١٥٠ جنيه في المكان» وأنا أسجلها بعد ما تأكد.", "تمام، شلت الرقم الغلط وما راح ينحسب. أرسل لي المبلغ الصحيح كذا: «صرفت ١٥٠ ريال في المكان» وأسجّله بعد ما تأكد.", "تمام، شلت الرقم الغلط وما رح ينحسب. بعتلي المبلغ الصح هيك: «صرفت ١٥٠ بالمحل» وبسجّلها بعد ما تأكد.", "واخا، حيدت الرقم الغالط وما غاديش يتحسب. صيفط ليا المبلغ الصحيح هكا: «خلصت 150 فالمحل» ونسجلها من بعد ما تأكد.", "Done — the wrong amount is removed and won't count. Send me the right one like «spent 150 at the shop» and I'll log it after you confirm.", "Tamam, hatalı tutar silindi ve hesaba katılmayacak. Doğru tutarı şöyle gönderin: «markette 150 harcadım», onayınızdan sonra kaydedeyim."],
  ["العملية دي كانت اتسجلت بالفعل — عدّل المبلغ من صفحة المعاملات في التطبيق.", "العملية هذي انسجلت من قبل — عدّل المبلغ من صفحة المعاملات في التطبيق.", "هالعملية كانت انسجلت من قبل — عدّل المبلغ من صفحة المعاملات بالتطبيق.", "هاد العملية تسجلات من قبل — بدّل المبلغ من صفحة المعاملات فالتطبيق.", "That one was already logged — fix the amount from the transactions screen in the app.", "Bu işlem zaten kaydedilmişti — tutarı uygulamadaki işlemler ekranından düzeltin."],
  ["معلش، مقدرتش أقفل الاقتراح ده دلوقتي — جرب تاني.", "معليش، ما قدرت أقفل الاقتراح هذا الحين — جرّب مرة ثانية.", "معلش، ما قدرت سكّر هالاقتراح هلق — جرّب كمان مرة.", "سمح ليا، ما قدرتش نسد هاد الاقتراح دابا — عاود جرب.", "Sorry, I couldn't close that proposal right now — try again.", "Üzgünüm, bu öneriyi şu an kapatamadım — tekrar deneyin."],
];

const TAIL_REMINDER: [string, string, string, string, string, string] = [
  "\nهتلاقي التذكير شغال في التطبيق بعد أول فتح.",
  "\nبتلقى التذكير شغال في التطبيق بعد أول فتح.",
  "\nرح تلاقي التذكير شغال بالتطبيق بعد أول فتح.",
  "\nغادي تلقى التذكير خدام فالتطبيق من بعد أول فتحة.",
  "\nYou'll find the reminder running in the app after you next open it.",
  "\nUygulamayı bir sonraki açışınızda hatırlatıcıyı çalışır durumda bulacaksınız.",
];

const INDEX: Record<BotDialect, number> = { EG: 0, GULF: 1, LEVANT: 2, MAGHREB: 3, EN: 4, TR: 5 };

export function localizeBotText(text: string, dialect: BotDialect): string {
  const arabic = dialect !== "EN" && dialect !== "TR";
  if (dialect === "EG") return localizeArabicCurrencies(text);
  const i = INDEX[dialect];
  const exact = PHRASES.find((p) => p[0] === text);
  if (exact) return exact[i];
  let out = text;
  for (const p of PREFIXES) {
    if (out.startsWith(p[0])) { out = p[i] + out.slice(p[0].length); break; }
  }
  if (out.endsWith(TAIL_REMINDER[0])) out = out.slice(0, -TAIL_REMINDER[0].length) + TAIL_REMINDER[i];
  if (dialect === "EN") out = out.replace(" — المواعيد: ", " — times: ");
  else if (dialect === "TR") out = out.replace(" — المواعيد: ", " — saatler: ");
  return arabic ? localizeArabicCurrencies(out) : out;
}

const TXN_LINE_RE = /^(?:مصروف|دخل|تحويل|سحب كاش[^:]*):\s+(.+?)\s+—\s+/gm;

/** Extracts user-authored transaction titles from SQL realtime_push lines so dialect wording never mutates them. */
function protectedRealtimeTitles(text: string): string[] {
  const titles: string[] = [];
  for (const m of text.matchAll(TXN_LINE_RE)) {
    const title = m[1]?.trim();
    if (title) titles.push(title);
  }
  return titles;
}

/**
 * Formats realtime_push text for the recipient's dialect and Arabic currency words.
 * - With explicit `typed` (TS senders): routes through `wordNotice` (which also localizes Arabic ISO currency codes).
 * - Without `typed` (SQL triggers): turns ISO currency codes into Arabic words for Arabic accounts, and rewords
 *   Gulf/Saudi wording only on transaction lines (protecting user titles). Every other untyped payload keeps its wording
 *   verbatim so a person's own message is never rewritten.
 */
export function localizeRealtimePush(text: string, dialect: DialectCode, typed?: readonly string[]): string {
  if (typed) return wordNotice(text, dialect, typed);
  if (dialect === "EN" || dialect === "TR") return text;
  const localized = localizeArabicCurrencies(text);
  const titles = protectedRealtimeTitles(localized);
  if ((dialect === "SA" || dialect === "GULF") && titles.length > 0) {
    const kept = [...new Set(titles)].sort((a, b) => b.length - a.length);
    const held = kept.reduce((s, t, i) => s.replaceAll(t, `\uE000${i}\uE001`), localized);
    const worded = inDialect(held, dialect).replace(/(?<![\p{L}\p{M}])للمرتب(?![\p{L}\p{M}])/gu, "للراتب");
    return worded.replace(/\uE000(\d+)\uE001/g, (_, i) => kept[Number(i)]);
  }
  return localized;
}

/** Subscription / obligation renewal reminder in the account's dialect with Arabic currency words for Arabic accounts. */
export function formatRenewalAlert(
  kind: "subscription" | "obligation",
  title: string,
  amount: number,
  currency: string | null,
  daysLeft: number,
  dialect: DialectCode,
): string {
  const name = isolate(sanitizeName(title));
  const rounded = Math.round(amount * 100) / 100;
  if (dialect === "EN") {
    const cur = currency && currency !== "غير معروف" ? ` ${currency}` : "";
    const when = daysLeft === 0 ? "today" : daysLeft === 1 ? "tomorrow" : `in ${daysLeft} days`;
    const verb = kind === "subscription" ? "renews" : "is due";
    return `${name} ${verb} ${when} (${rounded}${cur})`;
  }
  if (dialect === "TR") {
    const cur = currency && currency !== "غير معروف" ? ` ${currency}` : "";
    const when = daysLeft === 0 ? "bugün" : daysLeft === 1 ? "yarın" : `${daysLeft} gün içinde`;
    const verb = kind === "subscription" ? "yenileniyor" : "ödenmeli";
    return `${name} ${when} ${verb} (${rounded}${cur})`;
  }
  const curWord = arabicCurrencyWord(currency);
  const amountText = isolate(`${rounded}${curWord ? ` ${curWord}` : ""}`);
  const gulf = dialect === "SA" || dialect === "GULF";
  const when = daysLeft === 0
    ? (gulf ? "اليوم" : "النهارده")
    : daysLeft === 1
    ? "بكرة"
    : `بعد ${daysText(daysLeft)}`;
  const verb = kind === "subscription"
    ? (gulf ? "يتجدد" : "بيتجدد")
    : (gulf ? "موعده" : "ميعاده");
  return `${name} ${verb} ${when} (${amountText})`;
}
