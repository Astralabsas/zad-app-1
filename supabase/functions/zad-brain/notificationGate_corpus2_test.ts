// مجموعة ثانية من رسايل الإشعارات على البوابة (notificationGate.ts): مصر، السعودية، الإمارات، تركيا،
// كندا (إنجليزي وفرنسي). كل رسالة مُصطنعة ومابتحتويش بيانات حقيقية. كل عينة بتتشغّل على نفس السلسلة اللي
// المجموعة الأولى بتستخدمها: البري-فلتر، القواعد الثابتة، ثم قرار البوابة من تصنيف الموديل (متوقّع).
import { assertEquals } from "jsr:@std/assert@1";
import { decideGate, knownFinancialSender, looksLikeMoneyMoved, parseGateVerdict, prefilterNotification, ruleGate, type GateKind } from "./notificationGate.ts";

const NOW = new Date("2026-12-02T09:00:00Z");
const SMS = "com.google.android.apps.messaging";
const CLOCK = "com.google.android.deskclock";

type Decision = "money" | "reminder" | "life_event" | "ignore";

interface Sample {
  id: string;
  market: string;
  pkg: string;
  title: string;
  text: string;
  kind: GateKind;
  decision: Decision;
  amount?: number;
  currency?: string;
}

// الموديل مايتقاسش هنا: التصنيف المتوقّع بيتحط كرد موديل بثقة ٠.٩، وبعدين البوابة بتقرر.
// لو البري-فلتر أو القواعد الثابتة حسمت الرسالة، الـkind بيتعرف من البري-فلتر (أو المتوقّع للقواعد).
function gateOutcome(s: Sample): { kind: GateKind; decision: Decision; via: string } {
  const pre = prefilterNotification({ packageName: s.pkg, title: s.title, text: s.text }, NOW);
  if (pre) return { kind: pre.verdict.kind, decision: pre.decision, via: `prefilter:${pre.reason}` };
  if (ruleGate(s.text) !== null) return { kind: s.kind, decision: "ignore", via: "rule" };
  const verdict = parseGateVerdict(
    JSON.stringify({ kind: s.kind, amount: s.amount ?? null, currency: s.currency ?? null, counterparty: null, card_last_digits: null, confidence: 0.9 }),
    s.text,
  );
  const decision = decideGate(verdict, knownFinancialSender(s.pkg, s.title), looksLikeMoneyMoved(`${s.title} ${s.text}`));
  return { kind: verdict?.kind ?? s.kind, decision: decision as Decision, via: "model" };
}

const samples: Sample[] = [
  // ---------- مصر ----------
  { id: "eg-nbe-debit", market: "EG", pkg: SMS, title: "NBE", text: "تم خصم 450.00 جنيه من حسابك المنتهي بـ 1234 لصالح CARREFOUR MAADI. الرصيد المتاح 3,210.50 جنيه", kind: "debit", decision: "money", amount: 450, currency: "EGP" },
  { id: "eg-cib-credit", market: "EG", pkg: SMS, title: "CIB", text: "تم إيداع 12,000.00 جنيه في حسابك المنتهي بـ 5678. الرصيد المتاح 15,420.00 جنيه", kind: "credit", decision: "money", amount: 12000, currency: "EGP" },
  { id: "eg-valu-bnpl", market: "EG", pkg: SMS, title: "valU", text: "تذكير: القسط الشهري 1,250 جنيه مستحق يوم 15/12/2026 على تمويلك valU", kind: "installment_due", decision: "reminder", amount: 1250, currency: "EGP" },
  { id: "eg-water-bill", market: "EG", pkg: SMS, title: "مياه الإسكندرية", text: "فاتورة المياه رقم 88 بقيمة 145 جنيه، آخر موعد للسداد 18/12/2026", kind: "bill_reminder", decision: "reminder", amount: 145, currency: "EGP" },
  { id: "eg-talabat-delivery", market: "EG", pkg: SMS, title: "Talabat", text: "طلبك في الطريق! المندوب هيوصلك خلال 10 دقايق. رقم الطلب #88421", kind: "order_or_delivery_status", decision: "ignore" },
  { id: "eg-otp", market: "EG", pkg: SMS, title: "Verify", text: "كود التحقق الخاص بك 482913. ماتشاركهوش مع أي حد", kind: "otp_or_security", decision: "ignore" },

  // ---------- السعودية ----------
  { id: "sa-rajhi-debit", market: "SA", pkg: SMS, title: "Al Rajhi", text: "شراء بمبلغ 312.75 ريال من بطاقة مدى المنتهية بـ 4321 لدى Panda. الرصيد 5,410.20 ريال", kind: "debit", decision: "money", amount: 312.75, currency: "SAR" },
  { id: "sa-tabby-bnpl", market: "SA", pkg: SMS, title: "Tabby", text: "تذكير: القسط الثالث من 4 بقيمة 180 ريال مستحق يوم 14/12/2026", kind: "installment_due", decision: "reminder", amount: 180, currency: "SAR" },
  { id: "sa-stc-internet", market: "SA", pkg: SMS, title: "stc", text: "فاتورة الإنترنت المنزلي لشهر ديسمبر بقيمة 199 ريال، موعد السداد 16/12/2026", kind: "bill_reminder", decision: "reminder", amount: 199, currency: "SAR" },
  { id: "sa-jahez-delivery", market: "SA", pkg: SMS, title: "Jahez", text: "الكابتن في الطريق لاستلام طلبك من المطعم. يوصلك خلال 15 دقيقة", kind: "order_or_delivery_status", decision: "ignore" },
  { id: "sa-absher-otp", market: "SA", pkg: SMS, title: "Absher", text: "رمز التحقق لتسجيل الدخول 730145. لا تشاركه مع أحد", kind: "otp_or_security", decision: "ignore" },
  { id: "sa-clinic-appointment", market: "SA", pkg: SMS, title: "عيادة الدكتور أحمد", text: "تذكير بموعدك في العيادة يوم 09/12/2026 الساعة 9:30 ص. يرجى الحضور قبل الموعد بربع ساعة", kind: "appointment", decision: "life_event" },

  // ---------- الإمارات ----------
  { id: "ae-enbd-debit", market: "AE", pkg: SMS, title: "Emirates NBD", text: "Debit alert: AED 230.00 spent at Carrefour Dubai on card ending 7710. Available balance AED 4,120.35", kind: "debit", decision: "money", amount: 230, currency: "AED" },
  { id: "ae-tamara-bnpl", market: "AE", pkg: SMS, title: "Tamara", text: "Reminder: your next Tamara installment of AED 175.00 is due on 12/12/2026", kind: "installment_due", decision: "reminder", amount: 175, currency: "AED" },
  { id: "ae-dewa-bill", market: "AE", pkg: SMS, title: "DEWA", text: "Your DEWA bill of AED 312.40 is due on 19/12/2026. Pay before the due date to avoid late fees.", kind: "bill_reminder", decision: "reminder", amount: 312.4, currency: "AED" },
  { id: "ae-noon-delivery", market: "AE", pkg: SMS, title: "noon", text: "Your order has been shipped and will arrive on Thursday. Track it in the app.", kind: "order_or_delivery_status", decision: "ignore" },
  { id: "ae-adcb-otp", market: "AE", pkg: SMS, title: "ADCB", text: "ADCB: Your one-time password is 558210. Do not share it with anyone.", kind: "otp_or_security", decision: "ignore" },
  { id: "ae-noon-promo", market: "AE", pkg: SMS, title: "noon", text: "Flash sale: up to 60% off electronics, ends tonight! Shop now.", kind: "promo_or_ad", decision: "ignore" },

  // ---------- تركيا (تركي) ----------
  { id: "tr-garanti-debit", market: "TR", pkg: SMS, title: "Garanti BBVA", text: "Kartınızla MIGROS'ta 245,90 TL harcama yapılmıştır. Kalan limit 8.400 TL", kind: "debit", decision: "money", amount: 245.9, currency: "TRY" },
  { id: "tr-ziraat-credit", market: "TR", pkg: SMS, title: "Ziraat", text: "Hesabınıza 1.500,00 TL havale geldi. Bakiyeniz 2.340,15 TL", kind: "credit", decision: "money", amount: 1500, currency: "TRY" },
  { id: "tr-akbank-taksit", market: "TR", pkg: SMS, title: "Akbank", text: "Taksit hatırlatma: 1.250 TL tutarındaki taksitinizin ödeme tarihi 15.12.2026.", kind: "installment_due", decision: "reminder", amount: 1250, currency: "TRY" },
  { id: "tr-enerjisa-bill", market: "TR", pkg: SMS, title: "Enerjisa", text: "Elektrik faturanız 640 TL, son ödeme tarihi 16.12.2026. Fatura borcunuz vardır, vade yaklaşıyor.", kind: "bill_reminder", decision: "reminder", amount: 640, currency: "TRY" },
  { id: "tr-yemeksepeti-delivery", market: "TR", pkg: SMS, title: "Yemeksepeti", text: "Siparişiniz yolda! Kurye 10 dakika içinde kapınızda olacak.", kind: "order_or_delivery_status", decision: "ignore" },
  { id: "tr-otp", market: "TR", pkg: SMS, title: "MOBIL", text: "Doğrulama kodunuz 482913. Kimseyle paylaşmayın.", kind: "otp_or_security", decision: "ignore" },

  // ---------- كندا (إنجليزي) ----------
  { id: "ca-rbc-debit", market: "CA-en", pkg: SMS, title: "RBC", text: "RBC Alert: Purchase of $82.15 CAD at LOBLAWS on your Visa ending 1188.", kind: "debit", decision: "money", amount: 82.15, currency: "CAD" },
  { id: "ca-interac-credit", market: "CA-en", pkg: SMS, title: "Interac e-Transfer", text: "You received $200.00 from a contact via Interac e-Transfer. The funds were deposited to your account ending 2041.", kind: "credit", decision: "money", amount: 200, currency: "CAD" },
  { id: "ca-tangerine-installment", market: "CA-en", pkg: SMS, title: "Tangerine", text: "Reminder: your payment plan installment of $75.00 CAD is due on 2026-12-10.", kind: "installment_due", decision: "reminder", amount: 75, currency: "CAD" },
  { id: "ca-hydro-bill", market: "CA-en", pkg: SMS, title: "Hydro One", text: "Your electricity bill of $142.30 is due on 2026-12-20. Pay by the due date to avoid fees.", kind: "bill_reminder", decision: "reminder", amount: 142.3, currency: "CAD" },
  { id: "ca-canadapost-delivery", market: "CA-en", pkg: SMS, title: "Canada Post", text: "Your parcel is out for delivery today. Expect it between 1 and 5 p.m.", kind: "order_or_delivery_status", decision: "ignore" },
  { id: "ca-scotia-otp", market: "CA-en", pkg: SMS, title: "Scotiabank", text: "Your verification code is 739201. Never share this code with anyone.", kind: "otp_or_security", decision: "ignore" },

  // ---------- كندا (فرنسي) ----------
  { id: "fr-desjardins-debit", market: "CA-fr", pkg: SMS, title: "Desjardins", text: "Achat de 23,15 $ chez PHARMAPRIX sur votre carte se terminant par 2210.", kind: "debit", decision: "money", amount: 23.15, currency: "CAD" },
  { id: "fr-interac-credit", market: "CA-fr", pkg: SMS, title: "Interac", text: "Virement reçu : 350,00 $ de votre contact via Interac. Le montant a été déposé dans votre compte se terminant par 2041.", kind: "credit", decision: "money", amount: 350, currency: "CAD" },
  { id: "fr-bell-bill", market: "CA-fr", pkg: SMS, title: "Bell", text: "Votre facture Bell Internet de 89,95 $ est à payer avant le 15/12/2026 (échéance).", kind: "bill_reminder", decision: "reminder", amount: 89.95, currency: "CAD" },
  { id: "fr-postes-delivery", market: "CA-fr", pkg: SMS, title: "Postes Canada", text: "Votre colis est en route et sera livré aujourd'hui entre 9 h et 17 h.", kind: "order_or_delivery_status", decision: "ignore" },
  { id: "fr-desjardins-otp", market: "CA-fr", pkg: SMS, title: "Desjardins", text: "Votre code de vérification est 482913. Ne le partagez avec personne.", kind: "otp_or_security", decision: "ignore" },
  { id: "fr-clinic-appointment", market: "CA-fr", pkg: SMS, title: "Clinique médicale", text: "Rappel : rendez-vous avec le Dr Tremblay le 10/12/2026 à 14 h 30. Veuillez arriver 10 minutes avant.", kind: "appointment", decision: "life_event" },

  // ---------- منبه أندرويد (من كل الأسواق) ----------
  { id: "alarm-deskclock-en", market: "alarm", pkg: CLOCK, title: "Alarm", text: "07:30 Wake up", kind: "other_non_financial", decision: "ignore" },
  { id: "alarm-samsung-ar", market: "alarm", pkg: "com.sec.android.app.clockpackage", title: "منبه", text: "المنبه 5:50 ص - تأجيل", kind: "other_non_financial", decision: "ignore" },
  { id: "alarm-deskclock-tr", market: "alarm", pkg: CLOCK, title: "Alarm", text: "Alarm 07:15 - Erteleme", kind: "other_non_financial", decision: "ignore" },
  { id: "alarm-deskclock-fr", market: "alarm", pkg: CLOCK, title: "Réveil", text: "Réveil 06:40 - Répéter", kind: "other_non_financial", decision: "ignore" },
];

for (const s of samples) {
  Deno.test(`${s.market} ${s.id}: ${s.kind} -> ${s.decision}`, () => {
    const out = gateOutcome(s);
    assertEquals(out.kind, s.kind, `${s.id} kind (via ${out.via})`);
    assertEquals(out.decision, s.decision, `${s.id} decision (via ${out.via})`);
  });
}
