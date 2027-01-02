// zad-telegram-bot — Phase B4 (PRODUCT_PLAN.md), built on grammY per explicit user
// instruction (2026-07-30). Telegram is the brain's mouth (plan M1.9): free text runs the same
// zad-brain turn as the app, writes go through the same confirm buttons (confirmWrites), and
// errand buttons call the same database functions. Brain-side differences per channel are listed
// in zad-brain/channelParity_test.ts.
//
// v2 (conversational): free text goes to Zad itself — the same zad-brain agent turn the
// app uses (agentTurn). There is no second model path here any more: the read-only
// fallback that answered through zad-core-intelligence's `ai_text` with its own persona
// was removed on 2026-10-02 (تشخيص زاد ١.٢), and so was `ai_text`.
//
// Identity: EPIC_1_4.md's own warning — "a chat_id is never an identity". A user
// generates a one-time binding code in the app (telegram_bindings row, user_id set,
// chat_id null); this function only trusts a chat_id once it's bound to that exact
// code via /start <code>. Every subsequent request is authorized by chat_id → user_id
// through that table, never by anything the client claims about itself.
import { loadOpenQuestion, questionBlock } from "../_shared/openQuestion.ts";
import { decideLifeEvent } from "../_shared/lifeEventDecide.ts";
import {
  ERRAND_WORDS,
  errandKeyboard,
  errandPaidFromKeyboard,
  type ErrandRole,
  isErrandCancelReply,
  isErrandFailure,
  parseErrandAlt,
  parseErrandAmount,
  pickErrandPending,
  parseErrandCallback,
} from "../_shared/errandTelegram.ts";
import { answerErrandCallback, execErrandDone, execErrandUnavailable, supabaseRequestAnswerPort } from "../zad-brain/execMemberHandoff.ts";
import { secretMatches } from "../_shared/cronSecret.ts";
import { attentionMeta, attentionTake } from "../_shared/attentionCap.ts";
import { type DealLogRow, decideSearchAlert, type RestRow } from "../_shared/searchHealthAlert.ts";
import { decideFlyerAlert, type FlyerReadRow } from "../_shared/flyerHealthAlert.ts";
import { decideOpsAlert, type AlertLogRow, type BudgetStatus, type CronJobRow, type HttpCalls } from "../_shared/opsAlert.ts";
import { logServerLoad } from "../_shared/serverLoad.ts";
import { tokenlessFetch } from "../_shared/tokenlessFetch.ts";
import { type CoverageReport, decideForecastReport } from "../_shared/forecastReport.ts";
import { latestOutboundMs, recentOutbound } from "../_shared/outbound.ts";
import { type ForecastInput, lastAskedDaysAgo, weeklyGateClosed, weeklyPick } from "./weeklyCheckin.ts";
import { proactiveTurn, recordConversation, trimProactive } from "../_shared/conversationLog.ts";
import { claimBill, dueBills, formatRenewalAlert } from "../_shared/dueBills.ts";
import { billKeyboard, payloadBills, pressBill, rowsAfterBillPress } from "./billPaid.ts";
import { Bot, type Context, InlineKeyboard, webhookCallback } from "npm:grammy@1";
import { createClient, SupabaseClient } from "jsr:@supabase/supabase-js@2";
import { mediaGate } from "./entitlement.ts";
import { VISION_UNAVAILABLE_MESSAGE } from "../zad-core-intelligence/meter.ts";
import { decideNotificationPush, HELD_PUSH_MAX_AGE_MS, HELD_PUSH_REASONS, isPlanWelcome, notificationText, PUSH_GAP_MS, validNotificationId } from "./notificationPush.ts";
import { routePhoto } from "./photoRoute.ts";
import {
  ackCallback, claimPendingRow, downloadTelegramFile, type IncomingPicture, pictureOf, PLACE_FAILED, PLACE_OF_CHILD,
  PLACE_SAVED, repliedTextOf, unsupportedKindReply,
} from "./incomingFile.ts";
import {
  type BankMatch, linkKeyboard, linkQuestion, parseBankCandidates, parseLinkCallback, parseSeparateCallback, pickLinkCandidate,
} from "./receiptBankMatch.ts";
import { alertEmotion, alertSpeechText, geminiKeysFromEnv, pcmToMp3, synthesizeAlertPcm, wantsVoice, speechLimitForMoment } from "./voiceAlert.ts";
import { synthesizeVoiceWithFallback } from "./voiceFallback.ts";
import { pgVoiceChainStore } from "../_shared/voiceChain.ts";
import { aiDataTier, groqKeys } from "../_shared/keyPool.ts";
import { estimateTtsCostUsd, loadUserAdGate, pgBudgetStore } from "../_shared/budgetGuard.ts";
import { azureSpeechConfig } from "../_shared/azureVoice.ts";
import { detectDialectFromText } from "../_shared/dialect.ts";
import {
  type BotDialect, chatBotDialect, lastWordsOf, localizeBotText, localizeRealtimePush,
} from "./botDialect.ts";
import { countryKeyboard, COUNTRY_QUESTION, countrySavedReply, parseCountryCallback, shouldAskCountry } from "./countryAsk.ts";
import { COMMUNITY_MARKETS, type CheapestRow, formatCommunityPricesPost } from "./communityPrices.ts";
import { CHAT_VOICE_REPLIES_PER_DAY, CHAT_VOICE_REPLY_MOMENT, TELEGRAM_WELCOME_MOMENT, type VoiceEmotion } from "../_shared/zadVoice.ts";
import { voiceReplyEmotion } from "./voiceReply.ts";
import { loadVoiceAccount } from "../_shared/voiceAccount.ts";
import { agentTurnPayload, detectTextLanguage, resolveTurnLanguageFromState, type TurnLanguage } from "./turnPayload.ts";
import { stripRawMarkdown } from "./cleanOutput.ts";
import {
  parsePurchaseCallback, purchaseDoneLine, purchaseFromPending, purchaseKeyboard, purchaseLinesFromPhoto,
  purchasePreview, receiptItemsText, type PendingPurchase, type PurchaseLine, type PurchaseMode,
} from "./purchasePhoto.ts";
import {
  batchDoneMessage, batchMedicineKeyboard, batchMedicineMessage, captionPerson, parseBatchCallback, parseWhoCallback,
  routedMemberName, splitPhotoMedicines, whoKeyboard, whoTarget,
} from "./pharmacyPhoto.ts";
import { COURSE_TOOL, courseButton, type CourseDeps, courseText, parseCourseCallback, startCourse } from "./medicineCourse.ts";
import { ambiguousPerson, familyMedicineCandidates, medicineWhoOptions } from "../_shared/familyMembers.ts";
import { medicinesOfPerson, normalizeForPerson } from "../zad-brain/shared.ts";
import { amazonPicks, amazonPicksReply } from "./amazonPicks.ts";
import { amazonDays } from "../_shared/amazonNeeds.ts";
import { householdFamilyId, householdFilter } from "../_shared/household.ts";
import { amazonDelivers, marketFor } from "../_shared/amazonMarket.ts";
import { checkInPriority, checkInScore } from "../_shared/consumptionRate.ts";
import { runoutById } from "../_shared/pantryRunout.ts";
import { PURCHASE_SOURCES, purchaseDaysByItem, restockKey, restockVerdict } from "../_shared/restockCycle.ts";
import { factCycleMap, type FactCycleRow } from "../zad-brain/factCycles.ts";
import { cashLeftNote } from "../zad-brain/cashLeft.ts";
import { answerAsk, moneySnap } from "../zad-brain/systemAnswers.ts";
import { factInferenceEnabled } from "../zad-brain/factCheckIn.ts";
import { extendCallback, formatExtend, formatLookup, parseExtendCallback, parseSupportCommand, adminRoute, type AdminUpdate, replyPrompt, SUPPORT_TEXT, SUPPORT_USAGE } from "./supportDesk.ts";
import { decideReleaseNews, liveVersion, type Person, PLAY_PAGE, RELEASE_KEY, releaseDone, releaseNews, releaseQuestion, type ReleaseResult, sendRelease, UPDATE_TEXT, whoToTell } from "./updateNudge.ts";
import { loadAffinity, AFFINITY_SCOPE } from "../_shared/dealRelevance.ts";
import {
  adCreditKeyboard,
  InlineKeyboardButton, mainMenuKeyboard, dismissKeyboard,
  proactiveDismissKeyboard, parseProactiveDismissCallback, proactiveDismissReply,
  parseProactiveReplyCallback, PROACTIVE_MORE_PROMPT, PROACTIVE_OK_TURN,
  reasonForCode, parseDismissCallback, appLinkRedirect, appCommandButtons, type AppCommandInput, bankFixRow, petCallKeyboard, parsePetCareCallback, petCareReply, normalizeBindingCode, bindingReply, isFamilyInviteCode, looksLikeLinkCode, FAMILY_CODE_REPLY, adminChatId, mapButtonRow, amazonButtonRows, amazonLinkButtons, sheinLinkButtons, amazonOpenUrl, amazonAppRedirect, sheinOpenUrl, sheinAppRedirect, type BindingStatus, unlinkReply, memoryNoteForDismissal,
  formatTransactionsMessage, formatInsightTitle,
  confirmSpendKeyboard, parseSpendCallback, pendingQuestionAnswered, pendingSpendInput, refusedSpendReply, spendCardExtras,
  transactionProposalKeyboard, parseTransactionProposalCallback,
  duplicateProposalKeyboard, duplicateProposalMessage,
  notificationReviewMessage,
  notificationReviewKeyboard,
  parseNotificationReviewCallback,
  confirmMedicationKeyboard, parseMedicationCallback,
  checkInKeyboard, parseCheckInCallback, parseCheckinTextReply, checkInPromptMessage, checkInBundleMessage, checkInBundleKeyboard, type CheckinWhy, FOOD_PROFILE_QUESTION, foodProfileQuestionDue, deferForRecentOutbound, ignoredCheckinStreak, checkinPlan, CHECKIN_OFF_CALLBACK,
  confirmToolKeyboard, parseToolCallback, pendingConfirmsBlock, planConfirmations, repliedToBlock,
  isAdminUpdate, isHumanUpdate, isPrivateUpdate, type UpdateEnvelope,
  appointmentCheckKeyboard, parseAppointmentCheckCallback, sosAckKeyboard, parseSosAckCallback, sosAckReply, doseKeyboard, parseDoseCallback, DOSE_MOMENTS, type DoseAction,
  closeDayKeyboard, closeDayReply, parseCloseDayCallback, salaryKeyboard, parseSalaryCallback, salaryReply, nightMessage,
  dealKeyboard, dealPhotoUrl, dealSourceRow, parseDealCallback, dealReply, lifeEventKeyboard, lifeEventClashAsk, lifeEventReply, parseLifeEventCallback,
  type DigestCard, type DigestCode, digestButtons, digestCaption, digestCodesMessage, digestHeader, digestPhoto,
  welcomeSpeech, isFlyerPhoto, parseFlyerCaption, pickFlyerStore, flyerDealPayload, flyerReply, FLYER_HOW_TO, FLYER_SAVE_FAILED, type FlyerStoreRow,
  learningKeyboard, parseLearningCallback, learningReply,
  memoryCheckBlock, parseMemoryCheckCallback, memoryCheckReply, type MemoryCheck,
  habitTrialBlock, parseHabitTrialCallback, habitTrialReply, type HabitTrial,
  parseAmountWrongCallback, parseDoseReply, parseYesNoReply, replyIntentHint, parsePaydayCorrectionDay, type TransactionProposalDecision, doseSlots,
  undoReply,
  undoRows,
  commerceSummary,
  commerceTurn,
  backupNoteText,
  coarsePoint,
} from "./telegram.ts";
import { cancelThenPlanCorrection, PENDING_CANCELLED_NOTE, withCancelNote } from "./negatedPayday.ts";
import { parseUndoCallback } from "../_shared/or/undoPolicy.ts";
import {
  clampForTelegram, stripEmoji,
  confirmSpendMessage, deriveWebhookSecret, money, receiptWallet,
  isolate, sanitizeName,
} from "./context.ts";
import { listBoundChats, resolveChatId } from "./boundChats.ts";
import type { RunPart } from "../zad-brain/dailyBrain.ts";
import { claimSend, markPartsReady } from "../_shared/jobSends.ts";
import { isCustomerChatId } from "../_shared/telegramChat.ts";
import {
  closeByAdmin, deliverSupportReply, END_KEYBOARD, endByCustomer, LIVE_TEXT, liveCustomerMessage, openFromTelegram,
  relaySupportMessage, sendTicketToAdmin, whoIsTicket,
} from "./supportReply.ts";
import { pushToDevice } from "../zad-brain/push.ts";
import { URGENT_PUSH_MOMENTS } from "../zad-brain/quietPush.ts";
import { accountDialect } from "../_shared/notifyWording.ts";

const SUPABASE_URL = Deno.env.get("SUPABASE_URL")!;
const SERVICE_ROLE_KEY = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!;
// NOT `!`-asserted, deliberately. A missing token blew up at module load — new Bot("")
// throws — which the platform surfaces as an opaque WORKER_ERROR/500 on every request
// with nothing useful in the logs, so the function couldn't tell you what was wrong.
// It now boots regardless and the GET probe reports which config is actually present.
const BOT_TOKEN = Deno.env.get("TELEGRAM_BOT_TOKEN") ?? "";
const BOT_CONFIGURED = BOT_TOKEN.length > 0;
/** Telegram's address carries the token, and a failed fetch prints its address: in the logs, and to anyone on the open GET probe. */
const telegramFetch = tokenlessFetch(BOT_TOKEN);
// Telegram's setWebhook secret_token, verified by grammY itself when passed to
// webhookCallback below. If unset we derive one from the bot token rather than leaving
// verification off entirely — see deriveWebhookSecret in context.ts.
const WEBHOOK_SECRET_ENV = Deno.env.get("TELEGRAM_WEBHOOK_SECRET") ?? undefined;

// Gates the daily check-in cron trigger (?job=daily_checkins) below. This endpoint has to
// live on zad-telegram-bot because Telegram's own webhook needs verify_jwt=false on this
// function, so the platform-level JWT check that gates every other function doesn't apply
// here — without this, anyone on the internet could POST ?job=daily_checkins and spam
// every bound user.
//
// ── 2026-09-05: moved from plain literals to project secrets (بند BE-03) ────────
// The original comment defended the literals with "there is no tool available in this
// environment to provision a new Supabase project secret remotely". That stopped being
// true, and the defence was thin anyway: a value in git is permanently valid to anyone
// who can read the history, and rotating it required a code deploy.
//
// Both halves of the rotation are now done, so there is no fallback left. The callers
// (three cron jobs and four SECURITY DEFINER trigger functions) read their value from
// Supabase Vault via public.zad_cron_secret() — see migration 20260905150000. The old
// literals no longer authenticate anywhere, which is the point: the values still sitting
// in git history are now inert.
//
// A missing secret is a hard 401 plus an error log. That is deliberate. During the
// changeover this function accepted the pre-rotation literal as well, because a hard
// switch there would have been a silent 401 across every check-in, subscription alert,
// Telegram push and the weekly parent digest — the same failure that left
// zad_parent_digests empty for two months (config.toml, بند 34.3). That window is closed
// and the dual-accept is gone; keeping it would mean the git-history values still worked.

/**
 * Compares a received header against the secret configured for this project.
 *
 * Returns false for a missing header rather than throwing, so an unauthenticated caller
 * gets the same 401 as a wrong one and learns nothing from the difference. An unset
 * secret is logged as an error and rejects, rather than failing open.
 */

function toGrammyKeyboard(rows: InlineKeyboardButton[][]): InlineKeyboard {
  const kb = new InlineKeyboard();
  for (const row of rows) {
    row.forEach((btn, i) => {
      // زر رابط مقابل زر callback. من غير الفرع ده، btn.url بيتجاهَل و
      // kb.text بتتنادى بـcallback_data = undefined فالزر بيطلع ميت.
      if (btn.url) kb.url(stripEmoji(btn.text), btn.url);
      else kb.text(stripEmoji(btn.text), btn.callback_data ?? "");
      if (i < row.length - 1) kb.row();
    });
    kb.row();
  }
  return kb;
}

async function resolveUserId(sb: SupabaseClient, chatId: number): Promise<string | null> {
  const { data } = await sb.from("telegram_bindings")
    .select("user_id")
    .eq("chat_id", chatId)
    .not("bound_at", "is", null)
    .maybeSingle();
  return (data as { user_id: string } | null)?.user_id ?? null;
}

/** إشعار الجهاز لرسالة دعم، في الخلفية. */
function supportPush(sb: SupabaseClient): (userId: string, title: string, body: string) => void {
  return (userId, title, body) => runInBackground(pushToDevice(sb, userId, title, body.slice(0, 200), { route: "support" }, false, false));
}

/** «انت في أنهي بلد؟» — مرة واحدة لحساب من غير بلد (countryAsk.ts). مابيوقفش الرسالة:
 * السؤال بيتبعت والرد على كلام العميل بيكمل عادي. أي فشل هنا بيتسجل ومابيكسرش الرد. */
async function maybeAskCountry(sb: SupabaseClient, chatId: number, userId: string): Promise<void> {
  try {
    const [{ data: user }, { data: binding }] = await Promise.all([
      sb.from("zad_users").select("country").eq("id", userId).maybeSingle(),
      sb.from("telegram_bindings").select("id,country_asked_at").eq("chat_id", chatId).not("bound_at", "is", null).maybeSingle(),
    ]);
    const b = binding as { id: string; country_asked_at: string | null } | null;
    if (!b || !shouldAskCountry((user as { country?: string | null } | null)?.country, b.country_asked_at)) return;
    // العلامة الأول: رسالتين ورا بعض مايسألوش مرتين.
    const { data: claimed } = await sb.from("telegram_bindings")
      .update({ country_asked_at: new Date().toISOString() })
      .eq("id", b.id).is("country_asked_at", null).select("id");
    if (!claimed?.length) return;
    await sendTelegramMessage(chatId, COUNTRY_QUESTION, countryKeyboard());
  } catch (e) {
    console.error("country ask failed:", e);
  }
}

/** «اتعلمت إن» اللي اتقال في مهمة [taskId] ولسه مااتجاوبش ⇐ «صح / مش صح». أي فشل = من غير أزرار. */
async function learningRowsForTask(sb: SupabaseClient, userId: string, taskId: string): Promise<InlineKeyboardButton[][]> {
  const { data, error } = await sb.from("zad_house_learnings")
    .select("id").eq("user_id", userId).eq("task_id", taskId).is("answer", null).maybeSingle();
  if (error) console.error("[house_learning] lookup failed:", error.message);
  const id = (data as { id: string } | null)?.id;
  return id ? learningKeyboard(id) : [];
}

/** مراجعة الذاكرة (٥.٣) اللي اتسألت في مهمة [taskId] ولسه فيها سؤال مااتجاوبش. أي فشل = من غيرها. */
async function memoryChecksForTask(sb: SupabaseClient, userId: string, taskId: string): Promise<MemoryCheck[]> {
  const { data, error } = await sb.from("zad_memory_checks")
    .select("id,note,position").eq("user_id", userId).eq("task_id", taskId).is("answer", null);
  if (error) console.error("[memory_check] lookup failed:", error.message);
  return ((data ?? []) as MemoryCheck[]);
}

/** تجربة الأسبوعين (٥.٤) اللي اتقترحت أو اتقاست في مهمة [taskId] ولسه مستنية رد. أي فشل = من غيرها. */
async function habitTrialForTask(sb: SupabaseClient, userId: string, taskId: string): Promise<HabitTrial | null> {
  const { data, error } = await sb.from("zad_habit_trials")
    .select("id,kind,category,currency,status,baseline_weekly,result_weekly")
    .eq("user_id", userId)
    .or(`and(proposal_task_id.eq.${taskId},status.eq.proposed),and(result_task_id.eq.${taskId},status.eq.measured)`)
    .maybeSingle();
  if (error) console.error("[habit_trial] lookup failed:", error.message);
  return (data as HabitTrial | null) ?? null;
}

/** Direct Telegram API call, not a grammY ctx.reply — this fires OUTSIDE any inbound
 * webhook update (the cron job below has no ctx to reply through). */
/**
 * بيبعت سؤال "هل دي نفس المعاملة؟" لو الاقتراح متعلّم مكرر ولسه العميل ماردش عليه.
 * بيرجع false لو الاقتراح مش متعلّم (أو اتحسم، أو ماتقريش) — والنادي بيكمل بالرسالة
 * العادية. التوأم ممكن يكون اقتراح تاني (إشعار من تطبيق تاني) أو معاملة اتسجلت من الشات.
 */
async function sendDuplicateProposalQuestion(
  sb: SupabaseClient, chatId: number, userId: string, proposalId: string,
): Promise<boolean> {
  const { data, error } = await sb.from("zad_transaction_proposals")
    .select("id,status,amount,title,currency,duplicate_of_proposal_id,duplicate_of_transaction_id,duplicate_cleared_at")
    .eq("id", proposalId)
    .eq("user_id", userId)
    .maybeSingle();
  const row = data as {
    id: string; status: string; amount: number; title: string; currency: string | null;
    duplicate_of_proposal_id: string | null; duplicate_of_transaction_id: string | null;
    duplicate_cleared_at: string | null;
  } | null;
  if (error || !row) {
    if (error) console.error("duplicate proposal fetch failed:", error.message);
    return false;
  }
  if (row.status !== "needs_classification" && row.status !== "awaiting_confirmation") return false;
  if (row.duplicate_cleared_at || (!row.duplicate_of_proposal_id && !row.duplicate_of_transaction_id)) return false;

  let twinTitle: string | null = null;
  if (row.duplicate_of_proposal_id) {
    const { data: twin } = await sb.from("zad_transaction_proposals")
      .select("title").eq("id", row.duplicate_of_proposal_id).eq("user_id", userId).maybeSingle();
    twinTitle = (twin as { title?: string } | null)?.title ?? null;
  } else if (row.duplicate_of_transaction_id) {
    const { data: twin } = await sb.from("zad_transactions")
      .select("title").eq("id", row.duplicate_of_transaction_id).eq("user_id", userId).maybeSingle();
    twinTitle = (twin as { title?: string } | null)?.title ?? null;
  }

  const { data: u } = await sb.from("zad_users").select("currency").eq("id", userId).maybeSingle();
  const cur = row.currency || (u as { currency?: string } | null)?.currency || "غير معروف";
  const text = duplicateProposalMessage({
    amountText: isolate(money(row.amount, cur)),
    title: isolate(sanitizeName(row.title)),
    twinTitle: twinTitle ? isolate(sanitizeName(twinTitle)) : null,
    twinSource: row.duplicate_of_proposal_id ? "notification" : "transaction",
  });
  const dialect = await accountDialect(sb, userId);
  await sendTelegramMessage(chatId, clampForTelegram(localizeRealtimePush(text, dialect)), duplicateProposalKeyboard(row.id));
  return true;
}

/** A picture with its caption and buttons — one card of the season's deals message. */
async function sendTelegramPhotoCard(chatId: number, photo: string, caption: string, keyboard: InlineKeyboardButton[][]): Promise<void> {
  const response = await telegramFetch(`https://api.telegram.org/bot${BOT_TOKEN}/sendPhoto`, {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify({
      chat_id: chatId, photo, caption: caption.slice(0, 1000),
      ...(keyboard.length ? { reply_markup: { inline_keyboard: keyboard } } : {}),
    }),
  });
  const result = await response.json().catch(() => null) as { ok?: boolean } | null;
  if (!response.ok || result?.ok !== true) throw new Error(`Telegram sendPhoto failed (${response.status})`);
}

/** A picture by its public URL, ahead of the message it belongs to (ZAD_PLAN 4.20). */
async function sendTelegramPhoto(chatId: number, photo: string, caption: string): Promise<void> {
  const response = await telegramFetch(`https://api.telegram.org/bot${BOT_TOKEN}/sendPhoto`, {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify({ chat_id: chatId, photo, caption: caption.slice(0, 1000) }),
  });
  const result = await response.json().catch(() => null) as { ok?: boolean } | null;
  if (!response.ok || result?.ok !== true) throw new Error(`Telegram sendPhoto failed (${response.status})`);
}

async function sendTelegramMessage(chatId: number, text: string, keyboard?: InlineKeyboardButton[][]): Promise<void> {
  const response = await telegramFetch(`https://api.telegram.org/bot${BOT_TOKEN}/sendMessage`, {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify({
      chat_id: chatId,
      text: stripRawMarkdown(stripEmoji(text)),
      ...(keyboard ? { reply_markup: { inline_keyboard: keyboard.map((r) => r.map((b) => ({ ...b, text: stripEmoji(b.text) }))) } } : {}),
    }),
  });
  const result = await response.json().catch(() => null) as { ok?: boolean } | null;
  if (!response.ok || result?.ok !== true) {
    throw new Error(`Telegram sendMessage failed (${response.status})`);
  }
}

/** فويس نوت (MP3) — تليجرام بيعرضه كرسالة صوتية مش ملف. */
async function sendTelegramVoice(chatId: number, mp3: Uint8Array<ArrayBuffer>): Promise<void> {
  const form = new FormData();
  form.append("chat_id", String(chatId));
  form.append("voice", new Blob([mp3], { type: "audio/mpeg" }), "zad-alert.mp3");
  const response = await telegramFetch(`https://api.telegram.org/bot${BOT_TOKEN}/sendVoice`, { method: "POST", body: form });
  const result = await response.json().catch(() => null) as { ok?: boolean; description?: string } | null;
  if (!response.ok || result?.ok !== true) {
    throw new Error(`Telegram sendVoice failed (${response.status}): ${result?.description ?? ""}`);
  }
}

/** شغل بعد الرد: realtime_push بيتنادى من pg_net بمهلة ١٥ ثانية، والصوت (TTS + تحويل)
 *  ممكن ياخد أكتر. `EdgeRuntime.waitUntil` بيكمّل الشغل بعد ما الرد يتبعت؛ لو مش متاح
 *  (تست محلي) الشغل بيكمّل عادي من غير ما حد يستناه. */
declare const EdgeRuntime: { waitUntil(p: Promise<unknown>): void } | undefined;
function runInBackground(task: Promise<unknown>): void {
  const guarded = task.catch((e) => console.error("[background] task failed:", e));
  if (typeof EdgeRuntime !== "undefined" && EdgeRuntime?.waitUntil) EdgeRuntime.waitUntil(guarded);
}

/**
 * رد الشات بصوت زاد (الشريحة ١٣). النص اتبعت خلاص؛ ده زيادة ومايوقعش حاجة. شروطه: الرد يستاهل
 * (voiceReplyEmotion)، والعميل مشترك في وسائط تليجرام لو الرد على نص (الفويس الوارد اتحاسب في
 * mediaGate)، و٤ في آخر ٢٤ ساعة بالكتير. الصف بيتسجل قبل التوليد — العدّ مايتخطاش لو التوليد وقع.
 */
async function maybeVoiceReply(sb: SupabaseClient, userId: string, chatId: number, text: string, inboundVoice: boolean): Promise<void> {
  const emotion = voiceReplyEmotion({ text, inboundVoice, transactional: false });
  if (!emotion) return;
  if (!inboundVoice) {
    const { data: status, error } = await sb.rpc("zad_entitlement_status", { p_user: userId });
    if (error || (status as { telegram_media?: unknown } | null)?.telegram_media !== true) return;
  }
  const { count, error: countErr } = await sb.from("zad_voice_moments")
    .select("id", { count: "exact", head: true })
    .eq("user_id", userId).eq("moment", CHAT_VOICE_REPLY_MOMENT)
    .gte("created_at", new Date(Date.now() - 86_400_000).toISOString());
  if (countErr || (count ?? 0) >= CHAT_VOICE_REPLIES_PER_DAY) return;
  const { error: claimErr } = await sb.from("zad_voice_moments").insert({
    user_id: userId, moment: CHAT_VOICE_REPLY_MOMENT, facts: { emotion, inbound_voice: inboundVoice },
    dedupe_key: `voice_reply:${crypto.randomUUID()}`, status: "sent", sent_at: new Date().toISOString(),
  });
  if (claimErr) {
    console.error("[voiceReply] claim failed:", claimErr.message);
    return;
  }
  await deliverVoiceAlert(sb, userId, chatId, "", text, emotion);
}

/**
 * الترحيب الصوتي أول ربط (طلب المالك ٣/١١): مرة واحدة للحساب طول العمر. الصف بيتحجز قبل التوليد بمفتاح
 * `telegram_welcome` (فريد مع user_id)، فـ/start مرتين أو ربط تاني بعد فك الربط مابيرحّبش تاني. ببلاش — مش جوه
 * وسائط تليجرام المدفوعة: ده أول انطباع، مرة واحدة.
 */
async function sendLinkWelcome(sb: SupabaseClient, userId: string, chatId: number): Promise<void> {
  const [{ data: user }, { data: profile }] = await Promise.all([
    sb.from("zad_users").select("name,country,currency").eq("id", userId).maybeSingle(),
    sb.from("zad_customer_profile").select("preferred_name,dialect").eq("user_id", userId).maybeSingle(),
  ]);
  const u = user as { name?: string | null; country?: string | null; currency?: string | null } | null;
  const p = profile as { preferred_name?: string | null; dialect?: string | null } | null;
  const dialect = chatBotDialect({ preferred: p?.dialect, country: u?.country, currency: u?.currency });
  const speech = welcomeSpeech(p?.preferred_name || u?.name || null, dialect);
  const { error: claimErr } = await sb.from("zad_voice_moments").insert({
    user_id: userId, moment: TELEGRAM_WELCOME_MOMENT, facts: { dialect },
    dedupe_key: TELEGRAM_WELCOME_MOMENT, status: "sent", sent_at: new Date().toISOString(),
  });
  if (claimErr) {
    // 23505 = اترحّب بيه قبل كده. غير كده: من غير صف مافيش ترحيب، بدل ما يتكرر.
    if (claimErr.code !== "23505") console.error("[welcome] claim failed:", claimErr.message);
    return;
  }
  await deliverVoiceAlert(sb, userId, chatId, "", speech, "cheerful", speech, TELEGRAM_WELCOME_MOMENT);
}

async function deliverVoiceAlert(
  sb: SupabaseClient,
  userId: string,
  chatId: number,
  title: string,
  body: string,
  emotion: VoiceEmotion,
  speech?: string,
  moment?: unknown,
): Promise<void> {
  // لهجة الحساب وصوت «ملفي» — نفس مصدر المكالمة الحية والتطبيق، وبيتقروا مع بعض.
  const { country, voice } = await loadVoiceAccount(sb, userId);
  const text = speech?.trim() ? alertSpeechText("", speech, speechLimitForMoment(moment)) : alertSpeechText(title, body);
  const ttsBudget = aiDataTier((n) => Deno.env.get(n)) === "paid"
    ? {
      store: pgBudgetStore(sb),
      adGate: await loadUserAdGate(sb, userId, { feature: typeof moment === "string" ? moment : undefined, text }, "google_tts_paid"),
      costUsd: estimateTtsCostUsd(text.length),
    }
    : null;
  const { pcm, via, why } = await synthesizeVoiceWithFallback(text, geminiKeysFromEnv(), azureSpeechConfig((n) => Deno.env.get(n)), fetch, { emotion, country, voice }, pgVoiceChainStore(sb), groqKeys((n) => Deno.env.get(n)), ttsBudget);
  if (via === "azure" || via === "none" || via === "free_down") {
    // عطل صوت: صف واحد يقراه ?job=ops_alert (kind='voice_fallback')، وماينكسرش الفويس بسببه.
    sb.from("zad_admin_alert_log").upsert({ kind: "voice_fallback", last_sent: new Date().toISOString(), state: JSON.stringify({ via, why }) })
      .then(({ error }) => { if (error) console.error("[voiceAlert] fallback log failed:", error.message); });
  }
  if (!pcm) return; // السبب اتسجّل جوه synthesizeAlertPcm — النص وصل خلاص.
  await sendTelegramVoice(chatId, pcmToMp3(pcm));
  console.log(`[voiceAlert] delivered ${pcm.byteLength} bytes PCM as voice note`);
}

/** Server-side low-stock detection against zad_inventory + zad_consumption (Task 18's
 * learning loop) — deliberately NOT a port of ConsumptionLearner's on-device
 * SharedPreferences model, which never leaves the Android client. "Needs a check-in" here
 * means (checkInPriority, 2026-11-11): the app's days-left (zad_pantry_runout_for,
 * 20261231910000) is 2 or less; without a number there, its purchase
 * cycle in this home (_shared/restockCycle.ts, the same the behaviour profile and the nightly
 * shopping list use) has mostly passed since it was last bought. The old no-rate rule, quantity <= threshold, asked about a single jar of halva
 * every night and never about milk. The most pressing come first under the daily cap. The
 * live SQL trigger (_inventory_needs_checkin) still uses the threshold. Items with an
 * already-pending prompt are excluded (the unique index on telegram_checkin_prompts is the
 * hard guarantee; this filter just avoids the wasted query/round-trip).
 */
async function findCheckInCandidates(sb: SupabaseClient, userId: string): Promise<Array<{ item_name: string; quantity: number; unit: string | null; why: CheckinWhy; essential: boolean; daysLeft: number | null }>> {
  const [{ data: inv }, { data: runoutRows, error: runoutErr }, { data: pending }, { data: occasional, error: occErr }, { data: seen }, { data: priors, error: priorErr }] = await Promise.all([
    sb.from("zad_inventory").select("id,item_name,quantity,category,unit,created_at,restock_mode,restock_cycle_days,opened_at").eq("user_id", userId),
    // «فاضل كام يوم» = نفس رقم التطبيق.
    sb.rpc("zad_pantry_runout_for", { p_user: userId }),
    sb.from("telegram_checkin_prompts").select("item_name").eq("user_id", userId).eq("status", "pending"),
    // حاجات على فترات مابتتسألش «لسه عندك؟» (ZAD_PLAN ٣.١٠).
    sb.rpc("zad_occasional_items", { p_user: userId }),
    // أيام شرا كل صنف: منها دورته في البيت ده (restockCycle.ts)، زي الملف السلوكي والحلم بالظبط.
    sb.from("zad_inventory_observations").select("item_name,observed_at").eq("user_id", userId)
      .in("source", [...PURCHASE_SOURCES])
      .gte("observed_at", new Date(Date.now() - 180 * 86_400_000).toISOString())
      .order("observed_at", { ascending: false }).limit(2000),
    // [held] بس: «لسه» من أقل من ٣ أيام على صنف بالمعدل المبدئي (الأيام نفسها من runout).
    sb.rpc("zad_pantry_prior_days_for", { p_user: userId }),
  ]);
  if (occErr) console.error("checkin: occasional items failed:", occErr.message);
  if (priorErr) console.error("checkin: household priors failed:", priorErr.message);
  // من غير أيام مفيش سؤال الليلة دي، بدل ما نسأل على تخمين تاني غير رقم التطبيق.
  if (runoutErr) {
    console.error("checkin: zad_pantry_runout_for failed:", runoutErr.message);
    return [];
  }
  const runout = runoutById(runoutRows);
  const heldItems = new Set(
    (Array.isArray(priors) ? priors as Array<{ item_name: string; held: boolean }> : [])
      .filter((p) => p.held === true).map((p) => p.item_name),
  );
  const occasionalItems = new Set((Array.isArray(occasional) ? occasional as string[] : []).map((n) => n.trim()));

  const pendingItems = new Set(((pending ?? []) as Array<{ item_name: string }>).map((p) => p.item_name));

  const boughtOn = purchaseDaysByItem((seen ?? []) as Array<{ item_name: string; observed_at: string }>);

  // P3.5: حقائق دورة الشرا المؤكدة (said) خلف ZAD_FACT_INFERENCE. مقفول = صفر قراية والسلوك القديم بالظبط.
  let factCycles = new Map<string, number>();
  if (factInferenceEnabled()) {
    try {
      const { data, error } = await sb.from("zad_member_facts").select("key,value,confidence,source,denied_at,expires_at")
        .eq("user_id", userId).is("expires_at", null).like("key", "restock_cycle:%").limit(500);
      if (error) console.error("checkin: facts read failed:", error.message);
      else factCycles = factCycleMap((data ?? []) as FactCycleRow[]);
    } catch (e) {
      console.error("checkin: facts read threw:", (e as Error)?.message ?? e);
    }
  }

  // الأقرب يخلص الأول (checkInPriority): قبل كده الترتيب كان ترتيب الداتابيز، فسقف الاتنين في اليوم كان
  // بيروح لنفس الحلاوة ومسحوق الغسيل كل ليلة واللبن مابيجيش دوره.
  return ((inv ?? []) as Array<{
    id: string; item_name: string; quantity: number; category: string | null; unit: string | null; created_at: string | null;
    restock_mode: string | null; restock_cycle_days: number | null;
    opened_at: string | null;
  }>)
    .filter((item) => !pendingItems.has(item.item_name) && !occasionalItems.has(item.item_name.trim()))
    .map((item) => {
      const known = runout.get(item.id);
      const held = heldItems.has(item.item_name);
      const bought = boughtOn.get(restockKey(item.item_name)) ?? (item.created_at ? [item.created_at] : []);
      // الحقيقة بتحل محل الدورة المبدئية بس (زي restockVerdict.factCycleDays): الدورة النهائية بتتحسب هنا
      // وتتبعت كـ cycleOverride (checkInPriority مش بتاخد حقائق)؛ من غير حقيقة = نفس القيمة القديمة.
      const factCycle = factCycles.get(restockKey(item.item_name)) ?? null;
      const cycleOverride = item.restock_cycle_days == null && factCycle != null
        ? restockVerdict({
          name: item.item_name, quantity: item.quantity, category: item.category, restockMode: item.restock_mode,
          purchaseDays: bought, factCycleDays: factCycle,
        }).cycleDays
        : item.restock_cycle_days;
      // برقم: يومين أو أقل = ١ فأكتر. من غير رقم: دورة الشرا (checkInPriority). «لسه» بتسكّت الاتنين.
      const priority = !(item.quantity > 0) || held
        ? null
        : known
        ? 2 / Math.max(known.daysLeft, 0.1)
        : checkInPriority(
          {
            name: item.item_name, quantity: item.quantity, category: item.category,
            restockMode: item.restock_mode, cycleOverride,
          },
          null,
          // صنف اتضاف بإيده من غير شرا متسجل: يوم إضافته هو أول شرا.
          bought,
          Date.now(),
        );
      const basis = known?.confidence ?? "cycle";
      // الأساسي: العميل قال، أو اتشرى ٣ أيام مختلفة أو أكتر (نفس isEssential من غير الدورة).
      const essential = item.restock_mode === "staple" || new Set(bought.map((d) => d.slice(0, 10))).size >= 3;
      const why: CheckinWhy = basis === "opened"
        ? { kind: "opened", days: item.opened_at ? (Date.now() - Date.parse(item.opened_at)) / 86_400_000 : 0 }
        : { kind: basis === "known" || basis === "approximate" ? "rate" : basis };
      return { item, priority, score: priority == null ? 0 : checkInScore(priority, basis, essential), why, essential, daysLeft: known?.daysLeft ?? null };
    })
    .filter((x): x is typeof x & { priority: number } => x.priority != null && x.priority >= 1)
    // سؤال واحد بس في الليلة (خطة المخزن ٤): للي إجابته بتفرق أكتر، مش للأقرب يخلص وبس.
    .sort((a, b) => b.score - a.score)
    .map(({ item, why, essential, daysLeft }) => ({ item_name: item.item_name, quantity: item.quantity, unit: item.unit, why, essential, daysLeft }));
}

/** The daily cron entry point. Capped at 2 prompts/user/day — this is a check-in nudge,
 * not a notification flood; a household with many low-stock items still only hears about
 * its two most pressing ones today (candidates aren't ranked beyond DB order — good enough
 * for a cap this small, not worth a scoring pass). Same cap applies to the real-time
 * job below (?job=live_checkin) — one shared daily budget, not two separate allowances. */
// خطة المخزن الواعي ٤ (المالك ١٤/١١): سؤال واحد بسببه، مش اتنين «تذكير سريع» — المالك ساب ٧ ورا بعض.
const MAX_CHECKINS_PER_USER_PER_DAY = 1;

/** كام prompt اتبعت النهاردة (UTC) للمستخدم ده، بغض النظر عن حالته دلوقتي (pending/
 *  answered/expired) — العدّاد هو "كام مرة إتقلق النهاردة"، مش "كام لسه مستني رد". */
async function checkinsSentToday(sb: SupabaseClient, userId: string): Promise<number> {
  const todayStart = new Date();
  todayStart.setUTCHours(0, 0, 0, 0);
  // The column is `sent_at`, not `created_at` — this table never had a created_at.
  // PostgREST answered 400 on every call (seen live 2026-08-16), the `count` came back
  // undefined, and `?? 0` turned the failure into "nobody has been asked today", so the
  // daily cap this function exists to enforce was never actually enforced.
  const { count, error } = await sb.from("telegram_checkin_prompts")
    .select("id", { count: "exact", head: true })
    .eq("user_id", userId)
    .gte("sent_at", todayStart.toISOString());
  if (error) {
    // Fail closed: an unreadable counter must not read as "zero sent today" and let the
    // bot spam a user it has already asked.
    console.error("checkinsSentToday failed:", error.message);
    return Number.MAX_SAFE_INTEGER;
  }
  return count ?? 0;
}

/** بيبعت prompt واحد فعلياً — مشترك بين الكرون اليومي والمسار الفوري (live_checkin)
 *  عشان الاتنين يحترموا نفس السقف اليومي، مش نسختين بمنطق مختلف شوية. بيرجع false
 *  لو الكتابة فشلت — الكولر بيقرر يعمل إيه بالفشل. */
async function sendCheckInPrompt(
  sb: SupabaseClient, userId: string, chatId: number, itemName: string, quantity: number, unit: string | null,
  why?: CheckinWhy | null,
): Promise<boolean> {
  const { data: prompt, error } = await sb.from("telegram_checkin_prompts")
    .insert({ user_id: userId, item_name: itemName, quantity_at_prompt: quantity })
    .select("id")
    .single();
  if (error || !prompt) {
    console.error("checkin prompt insert failed:", error?.message);
    return false;
  }
  await sendTelegramMessage(chatId, checkInPromptMessage(isolate(sanitizeName(itemName)), unit ? sanitizeName(unit) : null, why), checkInKeyboard((prompt as { id: string }).id));
  return true;
}

/** أكتر من صنف = رسالة واحدة (checkInBundleMessage). بيرجع عدد الأسئلة اللي اتسجلت واتبعتت. */
async function sendCheckInBundle(
  sb: SupabaseClient, userId: string, chatId: number, items: Array<{ item_name: string; quantity: number; unit: string | null }>,
  ignoredNote = false,
): Promise<number> {
  const prompts = await insertCheckinPrompts(sb, userId, items);
  if (prompts.length === 0) return 0;
  await sendTelegramMessage(
    chatId,
    checkInBundleMessage(prompts.map((p) => isolate(p.label)), ignoredNote),
    checkInBundleKeyboard(prompts, ignoredNote),
  );
  return prompts.length;
}

/** أقل مسافة بين آخر رسالة وصلت للعميل وسؤال المخزون. */
const CHECKIN_GAP_MS = 20 * 60 * 1000;

/**
 * أسئلة المخزون بتاعة الليلة للعميل ده بعد كل الحراس: سؤال واحد في اليوم، «بطّل» (الكتم)، السكوت بعد
 * التجاهل (checkinPlan)، والسقف. null = مفيش سؤال الليلة. مشتركة بين القفلة (اللي بتشيل الأسئلة)
 * والسؤال الاحتياطي، عشان الحراس يبقوا نفسهم في الطريقين.
 */
async function nightCheckin(
  sb: SupabaseClient, userId: string,
): Promise<{ candidates: Array<{ item_name: string; quantity: number; unit: string | null; why: CheckinWhy }>; plan: "ask" | "ask_with_note" } | null> {
  const alreadySentToday = await checkinsSentToday(sb, userId);
  if (alreadySentToday > 0) return null;
  const budget = MAX_CHECKINS_PER_USER_PER_DAY - alreadySentToday;
  if (budget <= 0) return null;
  // زاد بيلاحظ اللي اتساب (checkinPlan في telegram.ts): قال «بطّل» ⇒ ساكت لحد آخر الكتم؛ سابه
  // مرتين ⇒ بيقول إنه واخد باله ويعرض يبطّل؛ ٤ ⇒ ساكت أسبوعين من نفسه.
  const { data: mute } = await sb.from("zad_memory").select("id")
    .eq("user_id", userId).eq("subject_kind", "checkin").gt("suppress_until", new Date().toISOString())
    .limit(1).maybeSingle();
  if (mute) return null;
  const { data: recentPrompts } = await sb.from("telegram_checkin_prompts").select("status,sent_at")
    .eq("user_id", userId).order("sent_at", { ascending: false }).limit(8);
  const history = (recentPrompts ?? []) as Array<{ status: string; sent_at: string | null }>;
  const plan = checkinPlan(
    ignoredCheckinStreak(history.map((r) => r.status)),
    history[0]?.sent_at ? Date.parse(history[0].sent_at) : null,
    Date.now(),
  );
  if (plan === "rest") return null;
  // م٣.٣: سؤال واحد في الأسبوع بالكتير، ولحد ٣ أصناف متجمعين بقيمة المعلومة (weeklyCheckin.ts). الأسبوع من آخر سؤال
  // بأي حالة. فشل قراية التنبؤ = مفيش سؤال الليلة دي (مش رجوع لسؤال كل ليلة).
  const lastAsked = lastAskedDaysAgo(history[0]?.sent_at, Date.now());
  if (weeklyGateClosed(lastAsked)) return null;
  const { data: inputs, error: inputsErr } = await sb.rpc("zad_pantry_forecast_inputs", { p_user: userId });
  if (inputsErr) {
    console.error("checkin: zad_pantry_forecast_inputs failed:", inputsErr.message);
    return null;
  }
  const candidates = weeklyPick(await findCheckInCandidates(sb, userId), Array.isArray(inputs) ? inputs as ForecastInput[] : [], lastAsked, Date.now());
  // فاضية = الحراس عدّوا ومفيش صنف عليه الدور: الليلة دي ممكن تبقى لسؤال ملف الأكل (askFoodProfile).
  return { candidates, plan };
}

/** آخر مرة اتسأل فيها عن ملف الأكل — حدث في zad_product_events. */
const FOOD_PROFILE_EVENT = "bot.food_profile_asked";

/**
 * خطة المخزن الواعي ٥ (المالك ١٤/١١): الليلة اللي مفيهاش سؤال مخزون، وملف الأكل فاضي (مفيش ولا «مش باكل» ولا
 * «بحب» متسجلة)، زاد بيسأل مرة في الشهر بالكتير. الرد بيروح للعقل زي أي رسالة، وstatedPreference بيحفظه.
 */
async function askFoodProfile(sb: SupabaseClient, userId: string, chatId: number): Promise<boolean> {
  const [{ count: known, error: knownErr }, { data: last, error: lastErr }] = await Promise.all([
    sb.from("zad_memory").select("id", { count: "exact", head: true })
      .eq("user_id", userId).eq("scope", AFFINITY_SCOPE).is("superseded_by", null),
    sb.from("zad_product_events").select("at").eq("user_id", userId).eq("name", FOOD_PROFILE_EVENT)
      .order("at", { ascending: false }).limit(1).maybeSingle(),
  ]);
  if (knownErr || lastErr) {
    console.error("food profile check failed:", knownErr?.message ?? lastErr?.message);
    return false;
  }
  if (!foodProfileQuestionDue(known ?? 0, (last as { at?: string } | null)?.at ?? null, Date.now())) return false;
  const { error } = await sb.from("zad_product_events").insert({ user_id: userId, name: FOOD_PROFILE_EVENT });
  if (error) {
    console.error("food profile event failed:", error.message);
    return false;
  }
  await sendTelegramMessage(chatId, FOOD_PROFILE_QUESTION);
  return true;
}

/** بيسجّل الأسئلة ويرجّع id كل واحد باسمه — الأزرار بتشيل الـid. اللي فشل تسجيله بيتشال. */
async function insertCheckinPrompts(
  sb: SupabaseClient, userId: string, items: Array<{ item_name: string; quantity: number }>,
): Promise<Array<{ id: string; label: string; item_name: string }>> {
  const prompts: Array<{ id: string; label: string; item_name: string }> = [];
  for (const item of items) {
    const { data: prompt, error } = await sb.from("telegram_checkin_prompts")
      .insert({ user_id: userId, item_name: item.item_name, quantity_at_prompt: item.quantity })
      .select("id")
      .single();
    if (error || !prompt) {
      console.error("checkin prompt insert failed:", error?.message);
      continue;
    }
    prompts.push({ id: (prompt as { id: string }).id, label: sanitizeName(item.item_name), item_name: item.item_name });
  }
  return prompts;
}

/** أسئلة المخزون المفتوحة آخر ٢٤ ساعة ⇒ الرد المكتوب بيتسجل زي الزرار. true = اترد عليه هنا. */
async function answerCheckinsByText(ctx: Context, sb: SupabaseClient, userId: string, text: string): Promise<boolean> {
  const { data: rows, error } = await sb.from("telegram_checkin_prompts")
    .select("id,item_name,quantity_at_prompt")
    .eq("user_id", userId).eq("status", "pending")
    .gt("expires_at", new Date().toISOString())
    .gte("sent_at", new Date(Date.now() - 24 * 3_600_000).toISOString())
    .limit(6);
  if (error || !rows?.length) return false;
  const prompts = rows as Array<{ id: string; item_name: string; quantity_at_prompt: number }>;
  const answers = parseCheckinTextReply(text, prompts);
  if (!answers?.length) return false;
  const lines: string[] = [];
  for (const a of answers) {
    const prompt = prompts.find((p) => p.id === a.promptId)!;
    const amount = a.level.fraction === null
      ? { new_qty: prompt.quantity_at_prompt }
      : a.level.fraction === 0 ? { new_qty: 0 } : { fraction_left: a.level.fraction };
    const observed = await agentExecute(userId, "update_inventory_qty", {
      item_name: prompt.item_name, ...amount, reason: "رد العميل بالكلام على سؤال متابعة المخزون",
    });
    const label = isolate(sanitizeName(prompt.item_name));
    if (!observed.ok) {
      console.error("checkin text: update_inventory_qty refused", prompt.item_name, observed.summary ?? "(no summary)");
      lines.push(`معلش، مقدرتش أحفظ ${label} — جرّب تاني.`);
      continue;
    }
    await sb.from("telegram_checkin_prompts")
      // answer_fraction: the trigger judges the bet in zad_pantry_bets by it («قليل» = it was running out).
      .update({
        status: a.level.fraction === 0 ? "answered_no" : "answered_yes",
        answered_at: new Date().toISOString(),
        answer_fraction: a.level.fraction,
      })
      .eq("id", prompt.id).eq("status", "pending");
    lines.push(a.level.fraction === 0 ? `سجلتها خلصت: ${label}` : `تمام، ${label}: ${a.level.label}`);
  }
  await ctx.reply(lines.join("\n"));
  return true;
}

async function recordCheckinTurn(sb: SupabaseClient, userId: string, items: string[]): Promise<void> {
  await recordConversation(sb, userId, [{
    role: "assistant",
    text: proactiveTurn("سؤال المخزون", `سألتك فاضل قد إيه من ${items.join(" و")}`),
  }]);
}

async function runDailyCheckins(sb: SupabaseClient, run: RunPart = {}): Promise<{ usersChecked: number; promptsSent: number }> {
  // Pending prompts nobody ever answered would otherwise block that item forever.
  await sb.from("telegram_checkin_prompts")
    .update({ status: "expired" })
    .eq("status", "pending")
    .lt("expires_at", new Date().toISOString());

  const rows = await listBoundChats(sb, run);
  let promptsSent = 0;

  for (const b of rows) {
    // رسالة الليل الواحدة (ZAD_PLAN ١.٥، 20261024213500): الأسئلة بتركب على «اقفل يومك» في ساعة ليل
    // العميل. اللفة دي احتياطي للي ماوصلتلوش القفلة، بعد ساعته بـ٤٠ دقيقة. فشل القراية = مايسألش.
    const { data: due, error: dueErr } = await sb.rpc("zad_checkin_night_due", { p_user: b.user_id });
    if (dueErr) console.error("zad_checkin_night_due failed:", dueErr.message);
    if (due !== true) continue;
    // وصله حاجة في آخر ٢٠ دقيقة (جرعة، تحية، مهمة من العقل): يستنى لفة جاية بدل ما تيجي
    // الرسالتين ورا بعض. لفات :٥٠ بتسأل عادي — التأجيل مرة واحدة بس.
    if (deferForRecentOutbound(new Date()) && (await recentOutbound(sb, b.user_id, new Date(Date.now() - CHECKIN_GAP_MS).toISOString(), ["chat_voice_reply"])).length > 0) {
      continue;
    }
    const night = await nightCheckin(sb, b.user_id);
    if (!night) continue;
    const { candidates, plan } = night;
    if (candidates.length === 0) {
      if (plan === "ask" && await askFoodProfile(sb, b.user_id, b.chat_id)) promptsSent++;
      continue;
    }
    let asked = 0;
    if (candidates.length === 1 && plan === "ask") {
      if (await sendCheckInPrompt(sb, b.user_id, b.chat_id, candidates[0].item_name, candidates[0].quantity, candidates[0].unit, candidates[0].why)) asked = 1;
    } else if (candidates.length > 0) {
      asked = await sendCheckInBundle(sb, b.user_id, b.chat_id, candidates, plan === "ask_with_note");
    }
    if (asked > 0) {
      promptsSent += asked;
      await recordCheckinTurn(sb, b.user_id, candidates.slice(0, asked).map((c) => c.item_name));
    }
  }

  return { usersChecked: rows.length, promptsSent };
}

/**
 * Daily cron: DMs any Telegram-bound user one message ahead of each bill (subscription or
 * obligation due within 3 days) and one on its day. The reader, the sentence and the claim are
 * shared with the bill_reminder agent task (_shared/dueBills.ts), so a bill is said once per stage
 * whichever path gets there first. Obligations use zad_obligation_next_due() (SQL) for the date.
 * Same net.http_post + secret-header pattern as runDailyCheckins.
 */
async function runDailySubscriptionAlerts(sb: SupabaseClient, run: RunPart = {}): Promise<{ usersChecked: number; alertsSent: number }> {
  const rows = await listBoundChats(sb, run);
  let alertsSent = 0;
  const todayStr = new Date().toISOString().slice(0, 10);

  for (const b of rows) {
    // One customer's failed read must not stop the others.
    try {
      const bills = await dueBills(sb, b.user_id, todayStr);
      if (!bills.length) continue;
      const { data: userRow } = await sb.from("zad_users").select("currency").eq("id", b.user_id).maybeSingle();
      const currency = (userRow as { currency: string | null } | null)?.currency ?? null;
      const dialect = await accountDialect(sb, b.user_id);
      for (const bill of bills) {
        if (!await claimBill(sb, b.user_id, bill)) continue;
        const alertText = formatRenewalAlert(bill.kind, bill.title, bill.amount, currency, bill.daysLeft, dialect);
        await sendTelegramMessage(b.chat_id, alertText, billKeyboard([bill], dialect));
        await recordConversation(sb, b.user_id, [{ role: "assistant", text: proactiveTurn("", alertText) }]);
        alertsSent++;
      }
    } catch (e) {
      console.error("runDailySubscriptionAlerts: customer skipped", b.user_id, e);
    }
  }

  return { usersChecked: rows.length, alertsSent };
}



/** أداة اتنفذت فعلاً سيرفر-سايد، أو اقتراح مالي مستني تأكيد — نفس شكل رد agent_turn. */
interface AgentExecuted { tool: string; summary: string; undo_id?: string }
interface AgentProposal { tool: string; summary: string; input: Record<string, unknown> }
interface AgentTurnResult {
  ok: boolean;
  reply: string;
  executed: AgentExecuted[];
  proposals: AgentProposal[];
  /** العقل رفض اللفة لنفاد رصيد الإعلانات — الرد بياخد زر شحن بدل نص وبس. */
  needs_ad_credit?: boolean;
  /** لينكات SHEIN اللي العقل جابها من القاعدة في اللفة دي: دي بس تبقى زرار. */
  shein_links?: string[];
  /** أوامر فتح شاشات التطبيق (بتتحوّل لأزرار في تليجرام للشاشات المدعومة في AppLinkTarget). */
  app_commands?: AppCommandInput[];
  /** The backup model wrote the reply (zad-brain backupReply.ts). */
  backup?: boolean;
}

/**
 * المرحلة ٢-د — لفة محادثة عبر zad-brain باستدعاء أدوات حقيقي.
 *
 * بتحل محل برومبتات تصنيف النية المنفصلة (spendIntentPrompt/medicationIntentPrompt) اللي
 * كانت بتشوف الرسالة تلات مرات بتلات أسئلة ضيقة. دلوقتي الموديل شايف الرسالة مرة واحدة
 * ومعاه كل الأدوات، فرسالة زي "صرفت ٥٠ بقالة وضيف لبن للمخزون" بتتعامل كاملة بدل ما
 * تتقسم على مسارين مايعرفوش بعض.
 *
 * `user_id` في الجسم مقبول هنا لأن النداء بمفتاح service-role — راجع resolveAuthedUserId
 * في zad-brain. الهوية نفسها جاية من telegram_bindings، مش من أي حاجة العميل بيدّعيها.
 */
/**
 * Turns an internal failure string into something a customer should actually read.
 *
 * The reason strings themselves are diagnostics — "zad-brain rejected the turn (ok:false)",
 * "gemini 503: {...}", raw HTTP bodies. Those were being pasted straight into the chat, so
 * on 2026-08-15 the customer's Telegram window was a wall of English stack-talk instead of
 * an answer. Telling them the write didn't happen is right and stays; naming our internal
 * component and quoting the upstream JSON at them is not, and it also leaks how the
 * backend is wired to anyone who talks to the bot.
 *
 * The full `reason` still goes to console.error at every call site, so nothing is lost for
 * debugging — it just stops being the customer's problem.
 */
function userFacingFailure(reason: string): string {
  const r = reason.toLowerCase();
  if (r.includes("429") || r.includes("quota") || r.includes("exhausted")) {
    return "عقلي وصل حد الاستخدام دلوقتي — رجّعني تاني بعد شوية وهنفذ الطلب فوراً";
  }
  if (r.includes("503") || r.includes("unavailable") || r.includes("high demand") || r.includes("overload")) {
    return "مفكر بالحاجة دي، بس الخدمة زحمة لحظة — ابعت الطلب تاني وأنا منفذهولك";
  }
  if (r.includes("timeout") || r.includes("timed out") || r.includes("abort")) {
    return "الطلب أخد وقت أطول من اللازم — ابعت تاني وأنا أنفذه على طول";
  }
  return "حصلت مشكلة لحظية عندى — ابعت الطلب تاني وهنجهزه";
}

/**
 * سجل صريح لكل مرة لفة الوكيل بتقع على الرد القرائي.
 *
 * من غيره مفيش أي أثر للفشل ده: `agent_actions` بيتكتب وقت النجاح بس، فقناة كاملة
 * ممكن تفضل واقعة أيام والجدول يقول إنها "مش مستخدمة" مش "بتفشل". `agent_logs` هو
 * نفس الجدول اللي zad-core-intelligence بيكتب فيه ودشبورد الرصد بيقراه لايف.
 * status لازم يكون واحد من success/warning/error (agent_logs_status_check).
 * fire-and-forget زي المصدر التاني بالظبط — فشل السجل ماينفعش يكسر الرد نفسه.
 */
function logAgentFallback(
  sb: SupabaseClient,
  userId: string | null,
  channel: string,
  reason: string,
): void {
  sb.from("agent_logs").insert({
    user_id: userId,
    agent_name: "zad-telegram-bot",
    tool_used: "agent_turn",
    payload: { channel, reason, fell_back_to: "read-only prose reply" },
    status: "warning",
  }).then(({ error }: { error: { message: string } | null }) => {
    if (error) console.error("[telegram] agent_logs insert failed:", error.message);
  });
}

/** errorReason is set only when the agent path failed and the caller fell back to the
 * read-only prose reply — it's what tells the Telegram user (and the logs) why their
 * "عدّل"/"ذكرني" request silently became a plain answer instead of an executed action.
 * It is an internal string: pass it through [userFacingFailure] before it reaches a chat. */
/**
 * آخر لفات المحادثة من zad_chat_turns، بترتيب زمني تصاعدي زي ما زاد-برين متوقع.
 *
 * ثمانية عشان ده بالظبط اللي handleAgentTurn بياخده (`.slice(-8)`) — سحب أكتر
 * بيتقص هناك ويتحمّل شبكة بلا فايدة. تطبيق أندرويد بيبعت نفس الشكل من Room،
 * فالقناتين بيدّوا العقل نفس العقد.
 */
const CHAT_HISTORY_TURNS = 8;

/**
 * صفوف zad_chat_turns → الشكل اللي zad-brain متوقعه.
 *
 * مصدَّرة عشان تتختبر: الاستعلام بينزل **تنازلي** (عشان `limit` يمسك الأحدث مش
 * الأقدم) والعقل عايزهم **تصاعدي**، فالعكس هنا مش تجميل — من غيره المحادثة
 * بتوصل مقلوبة والعقل يقرا الرد قبل السؤال.
 *
 * أي دور مش "assistant" بيتحوّل لـ"user": handleAgentTurn بيرمي أي دور تالت
 * بصمت، فالتحويل هنا بيمنع لفة تختفي من غير ما حد ياخد باله.
 */
export function toBrainHistory(
  rows: Array<{ role: string; text: string }>,
): Array<{ role: "user" | "assistant"; text: string }> {
  return [...rows].reverse().map((r) => ({
    role: r.role === "assistant" ? "assistant" as const : "user" as const,
    text: r.text,
  }));
}

async function loadChatHistory(
  sb: SupabaseClient,
  userId: string,
): Promise<Array<{ role: "user" | "assistant"; text: string }>> {
  try {
    const { data, error } = await sb
      .from("zad_chat_turns")
      .select("role,text")
      .eq("user_id", userId)
      .order("created_at", { ascending: false })
      .limit(CHAT_HISTORY_TURNS * 2);
    if (error) {
      console.error("loadChatHistory failed:", error);
      return [];
    }
    // نفس قص العقل: آخر ٣ مبادرات بس (_shared/conversationLog.ts).
    return trimProactive(toBrainHistory(data ?? [])).slice(-CHAT_HISTORY_TURNS);
  } catch (e) {
    // فشل قراءة السياق يخلي اللفة بلا ذاكرة — مش يكسرها. ده السلوك اللي كان
    // موجود قبل الجدول ده أصلاً، فالرجوع ليه آمن.
    console.error("loadChatHistory threw:", e);
    return [];
  }
}

/** تسجيل لفة. الفشل بيتسجل ومابيوقفش الرد — الذاكرة مش أهم من الرد نفسه. */
async function recordChatTurn(
  sb: SupabaseClient,
  userId: string,
  role: "user" | "assistant",
  text: string,
): Promise<void> {
  const trimmed = text.trim();
  if (!trimmed) return;
  try {
    const { error } = await sb.from("zad_chat_turns").insert({
      user_id: userId,
      role,
      // نفس سقف العمود في المايجريشن — القص هنا يمنع رفض الكتابة كلها.
      text: trimmed.slice(0, 4000),
    });
    if (error) console.error("recordChatTurn failed:", error);
  } catch (e) {
    console.error("recordChatTurn threw:", e);
  }
}

/** F4: `userText` = كلام العميل من غير بلوكاتنا؛ `confirmWrites` = المصدر مش طلب صريح (إشعار، محوّلة، إعادة). */
type TurnOrigin = { userText?: string; confirmWrites?: boolean; voiceMode?: boolean; language?: TurnLanguage; requestId?: string };

async function resolveTurnLanguage(
  sb: SupabaseClient,
  userId: string,
  chatId: number,
  text?: string | null,
): Promise<TurnLanguage> {
  const fromText = text ? detectTextLanguage(text) : null;
  if (fromText) return fromText;
  let uiLanguage: unknown = null;
  let preferredDialect: unknown = null;
  try {
    const [{ data: u }, { data: p }] = await Promise.all([
      sb.from("zad_users").select("ui_language").eq("id", userId).maybeSingle(),
      sb.from("zad_customer_profile").select("dialect").eq("user_id", userId).maybeSingle(),
    ]);
    uiLanguage = (u as { ui_language?: string | null } | null)?.ui_language ?? null;
    preferredDialect = (p as { dialect?: string | null } | null)?.dialect ?? null;
  } catch (e) {
    console.warn("[turnLanguage] account lookup failed:", (e as Error)?.message);
  }
  const dialect = await chatDialect(chatId);
  return resolveTurnLanguageFromState({ text, uiLanguage, preferredDialect, botDialect: dialect });
}

async function agentTurn(
  userId: string,
  message: string,
  history: Array<{ role: "user" | "assistant"; text: string }> = [],
  origin: TurnOrigin = {},
): Promise<{ result: AgentTurnResult | null; errorReason?: string }> {
  try {
    const res = await fetch(`${SUPABASE_URL}/functions/v1/zad-brain`, {
      method: "POST",
      headers: { "Content-Type": "application/json", Authorization: `Bearer ${SERVICE_ROLE_KEY}` },
      // source: "telegram" — تصنيف عرضي بس لـ agent_actions (أي فعل يتنفّذ يتوسم إنه
      // جه من القناة دي)، مش أداة أمان: الهوية أصلاً محسومة بمفتاح service-role +
      // userId من telegram_bindings، مش من الحقل ده.
      // history — اللفات السابقة. من غيرها كل رسالة بتبدأ من الصفر: محادثة
      // حقيقية 2026-09-06 راح فيها مبلغ ("اخصم 50 جنيه" ← "مصروف" ← العقل سأل عن
      // المبلغ تاني) لأن الرسالة الأولى عمرها ما وصلت. العقل بيدعمها من زمان
      // (handleAgentTurn بيتحقق من الأدوار وبيقص على ٨) — تليجرام بس ماكانش بيبعت.
      // voice_mode: الرد هيتقال بصوت زاد (فويس نوت وارد) ⇒ نفس تعليمات الصوت والحرارة بتاعة التطبيق.
      body: JSON.stringify(agentTurnPayload({
        userId, message, history, userText: origin.userText,
        confirmWrites: origin.confirmWrites, voiceMode: origin.voiceMode,
        language: origin.language, requestId: origin.requestId,
      })),
    });
    if (!res.ok) {
      const bodyText = await res.text().catch(() => "");
      const reason = `zad-brain HTTP ${res.status}${bodyText ? `: ${bodyText.slice(0, 200)}` : ""}`;
      console.error("agentTurn: zad-brain returned", res.status, bodyText);
      return { result: null, errorReason: reason };
    }
    const json = await res.json() as AgentTurnResult;
    if (json?.ok === false) {
      console.error("agentTurn: zad-brain replied ok:false", json);
      return { result: null, errorReason: "zad-brain rejected the turn (ok:false)" };
    }
    return { result: json };
  } catch (e) {
    const reason = e instanceof Error ? e.message : String(e);
    console.error("agentTurn failed:", e);
    return { result: null, errorReason: reason };
  }
}

/**
 * Telegram never writes a confirmed financial operation itself.  The pending row is
 * only a UI hand-off for the Telegram button; the actual mutation must go back to
 * zad-brain so it gets the same validation, audit trail, and budget side effects as
 * an approval from the in-app chat.
 */
/** دمج مع صف البنك (zad-brain bankTwin.ts): سطر يقول إن مفيش صف تاني. */
function bankTwinNote(summary: string | undefined): string {
  const [first, ...more] = String(summary ?? "").split("\n");
  return (first.includes("نفس حركة البنك") ? "\nدي نفس حركة البنك اللي وصلت قبلها — سمّيتها بدل ما تتحسب مرتين." : "") +
    // اللي حصل غير الفلوس («كونكور» عند ماما بقى ٣٤ قرص)، زي ما العقل قاله.
    more.map((line) => `\n${line}`).join("");
}

async function agentConfirm(userId: string, tool: string, input: Record<string, unknown>, eventId?: string): Promise<{ ok: boolean; summary?: string }> {
  try {
    const res = await fetch(`${SUPABASE_URL}/functions/v1/zad-brain`, {
      method: "POST",
      headers: { "Content-Type": "application/json", Authorization: `Bearer ${SERVICE_ROLE_KEY}` },
      body: JSON.stringify({ action: "agent_confirm", user_id: userId, tool, input, source: "telegram", client_event_id: eventId }),
    });
    if (!res.ok) {
      console.error("agentConfirm: zad-brain returned", res.status, await res.text().catch(() => ""));
      return { ok: false };
    }
    const data = await res.json() as { ok?: boolean; summary?: string };
    return { ok: data.ok === true, summary: data.summary && commerceSummary(data.summary) };
  } catch (error) {
    console.error("agentConfirm failed:", error);
    return { ok: false };
  }
}

/** Runs a deterministic, non-financial household tool through the shared brain.
 * OCR/voice handlers only extract fields; they never mutate inventory or pharmacy
 * tables themselves, which keeps learning observations and the audit trail unified. */
async function agentExecute(userId: string, tool: string, input: Record<string, unknown>): Promise<{ ok: boolean; summary?: string }> {
  try {
    const res = await fetch(`${SUPABASE_URL}/functions/v1/zad-brain`, {
      method: "POST",
      headers: { "Content-Type": "application/json", Authorization: `Bearer ${SERVICE_ROLE_KEY}` },
      body: JSON.stringify({ action: "agent_execute", user_id: userId, tool, input, source: "telegram" }),
    });
    if (!res.ok) {
      console.error("agentExecute: zad-brain returned", res.status, await res.text().catch(() => ""));
      return { ok: false };
    }
    const data = await res.json() as { ok?: boolean; summary?: string };
    return { ok: data.ok === true, summary: data.summary && commerceSummary(data.summary) };
  } catch (error) {
    console.error("agentExecute failed:", error);
    return { ok: false };
  }
}

/** A fetch for any zad-core-intelligence action (voice_agent,
 * analyze_receipt, ...) that returns a structured JSON body rather than a plain string. */
async function callCoreIntelligence<T>(action: string, payload: Record<string, unknown>): Promise<T | null> {
  try {
    const res = await fetch(`${SUPABASE_URL}/functions/v1/zad-core-intelligence`, {
      method: "POST",
      headers: { "Content-Type": "application/json", Authorization: `Bearer ${SERVICE_ROLE_KEY}` },
      body: JSON.stringify({ action, payload }),
    });
    if (!res.ok) {
      console.error(`callCoreIntelligence: ${action} returned`, res.status);
      return null;
    }
    return await res.json() as T;
  } catch (e) {
    console.error(`callCoreIntelligence: ${action} failed:`, e);
    return null;
  }
}

/** Telegram file download is a two-step dance: resolve file_id → file_path via getFile,
 * then GET the actual bytes from the file/ CDN host. Both calls use the bot token, not the
 * webhook secret — this is Telegram's own API, unrelated to inbound webhook auth. */
async function downloadTelegramFileBytes(fileId: string): Promise<ArrayBuffer | null> {
  return await downloadTelegramFile(BOT_TOKEN, fileId, telegramFetch);
}

/** Chunked to avoid a call-stack overflow from String.fromCharCode(...bytes) on a large
 * array — voice notes/photos are small (KB, not MB) but no reason to rely on that. */
function arrayBufferToBase64(buffer: ArrayBuffer): string {
  const bytes = new Uint8Array(buffer);
  let binary = "";
  const chunkSize = 0x8000;
  for (let i = 0; i < bytes.length; i += chunkSize) {
    binary += String.fromCharCode(...bytes.subarray(i, i + chunkSize));
  }
  return btoa(binary);
}

interface VoiceAgentResult {
  action: "chat" | "add_expense" | "add_income" | "check_budget" | "add_inventory" | "log_pharmacy_dose" | "add_pharmacy";
  message: string;
  data: {
    amount?: number; title?: string; category?: string;
    dosage?: string; daily_dose_count?: number; dose_times?: string; unit?: string;
  } | null;
  transcript: string;
}

interface AnalyzeReceiptResult {
  total: number;
  category: string;
  storeName: string;
  // "pharmacy" | "grocery" | "general" — see zad-core-intelligence's analyze_receipt.
  receiptType: string;
  /** cash | card | wallet | "" (البون ماقالش) — الموجة ٢، 2b257ef5. */
  paymentMethod?: string;
  items: Array<{ name: string; product?: string; price: number; quantity: number; unit: string; category: string }>;
}

// Constructed with a syntactically-valid placeholder when the token is missing so the
// module still loads and the GET probe can explain the misconfiguration. No request is
// ever routed to this bot in that state — Deno.serve short-circuits below.
const bot = new Bot(BOT_CONFIGURED ? BOT_TOKEN : "0:placeholder");
// بدون إيموجي في أي رد (ctx.reply وغيره): نص الرسالة والكابشن بس.
bot.api.config.use((prev, method, payload, signal) => {
  const p = payload as Record<string, unknown>;
  if (p && typeof p.text === "string") p.text = stripEmoji(p.text);
  if (p && typeof p.caption === "string") p.caption = stripEmoji(p.caption);
  return prev(method, payload, signal);
});

// ── لهجة رسايل البوت الثابتة (botDialect.ts) ─────────────────────────────────
// كل رسالة طالعة من البوت (ctx.reply وغيره عبر grammY) بتعدّي على localizeBotText بلهجة الشات:
// ملف العميل ← كلامه في الرسالة دي ← بلد السوق/العملة. رد العقل مابيتطابقش مع الرسايل الثابتة
// فبيعدّي زي ما هو (هو أصلاً بلهجته). كاش ١٠ دقايق لكل شات عشان مانقراش الداتابيز مع كل رد.
const chatDialectCache = new Map<number, { dialect: BotDialect; at: number }>();
const chatTextHint = new Map<number, string>();
const chatUiEnglish = new Set<number>();

async function chatDialect(chatId: number): Promise<BotDialect> {
  const hit = chatDialectCache.get(chatId);
  if (hit && Date.now() - hit.at < 10 * 60_000) return hit.dialect;
  let dialect: BotDialect = "EG";
  try {
    const sb = createClient(SUPABASE_URL, SERVICE_ROLE_KEY);
    const userId = await resolveUserId(sb, chatId);
    const [userRow, profileRow] = userId
      ? await Promise.all([
        sb.from("zad_users").select("country,currency,ui_language").eq("id", userId).maybeSingle().then((r) => r.data as { country?: string; currency?: string; ui_language?: string | null } | null),
        sb.from("zad_customer_profile").select("dialect").eq("user_id", userId).maybeSingle().then((r) => r.data as { dialect?: string | null } | null),
      ])
      : [null, null];
    // The hint lives in this worker's memory only, and a photo, a voice note or a button carries no words: without the
    // last saved ones an Arabic writer in Turkey, or with an English phone and no country, was answered in that language.
    const hint = chatTextHint.get(chatId) ?? (userId ? lastWordsOf((await sb.from("zad_chat_turns").select("text")
      .eq("user_id", userId).eq("role", "user").order("created_at", { ascending: false }).limit(10)).data) : null);
    dialect = chatBotDialect({
      uiLanguage: userRow?.ui_language,
      preferred: profileRow?.dialect,
      text: hint,
      country: userRow?.country,
      currency: userRow?.currency,
      uiEnglish: chatUiEnglish.has(chatId),
    });
  } catch (e) {
    console.warn("[botDialect] lookup failed, using Egyptian:", (e as Error)?.message);
  }
  chatDialectCache.set(chatId, { dialect, at: Date.now() });
  return dialect;
}

// شات الأدمن: وظايف الأدمن بس (adminRoute). أول middleware عن قصد، فمفيش handler عميل بيشوفه — لا ربط
// ولا لفة وكيل ولا قراية بيانات حساب.
bot.use(async (ctx, next) => {
  const admin = adminChatId(Deno.env.get("ZAD_ADMIN_CHAT_ID"));
  if (admin === null || ctx.chat?.id !== admin) return await next();
  const route = adminRoute(ctx.update as AdminUpdate, ctx.me.id);
  if (route.kind === "desk") return await next(); // /support و/extend وsx: تحت، وبيتحققوا بـisAdminChat
  if (route.kind === "ignore") return;
  if (route.kind === "flyer") return await handleFlyerPhoto(ctx as Parameters<typeof handleFlyerPhoto>[0]);
  const sb = createClient(SUPABASE_URL, SERVICE_ROLE_KEY);
  if (ctx.callbackQuery) await ctx.answerCallbackQuery().catch(() => {});
  if (!(await isAdminChat(sb, admin))) return;
  if (route.kind === "button") {
    await ctx.reply(replyPrompt(route.ticketId), { reply_markup: { force_reply: true } });
    return;
  }
  if (route.kind === "help") {
    await ctx.reply(SUPPORT_TEXT.help);
    return;
  }
  if (route.kind === "who") {
    const who = await whoIsTicket(sb, route.ticketId, admin).catch((e) => {
      console.error("[support] who failed:", (e as Error)?.message);
      return SUPPORT_TEXT.lookupFailed;
    });
    await ctx.reply(clampForTelegram(who));
    return;
  }
  const said = route.kind === "close"
    ? await closeByAdmin(sb, route.ticketId)
    : route.text === null
    ? SUPPORT_TEXT.replyTextOnly
    : await deliverSupportReply(
      sb,
      { adminChat: admin, messageId: ctx.message!.message_id, ticketId: route.ticketId, text: route.text },
      sendTelegramMessage,
      supportPush(sb),
    );
  if (said) await ctx.reply(said);
});

// محادثة حية مع موظف دعم (من تليجرام): رسايل العميل بتروح للأدمن والمساعد ساكت. الأوامر (/end) والأزرار بتعدّي.
bot.use(async (ctx, next) => {
  const msg = ctx.message;
  if (!msg || ctx.chat?.type !== "private" || msg.text?.startsWith("/")) return await next();
  const sb = createClient(SUPABASE_URL, SERVICE_ROLE_KEY);
  const userId = await resolveUserId(sb, ctx.chat.id);
  if (!userId) return await next();
  const state = await liveCustomerMessage(sb, userId, { text: msg.text, messageId: msg.message_id });
  if (state === "pass") return await next();
  if (state !== "relayed") await ctx.reply(LIVE_TEXT[state]);
});

// كلام العميل نفسه تلميح للهجة (لو واضح) — قبل أي handler.
bot.use(async (ctx, next) => {
  const chatId = ctx.chat?.id;
  const text = ctx.message?.text ?? ctx.message?.caption;
  if (chatId && text && (detectDialectFromText(text) || detectTextLanguage(text))) {
    chatTextHint.set(chatId, text);
    chatDialectCache.delete(chatId);
  } else if (chatId && ctx.from?.language_code?.startsWith("en")) {
    // آخر تلميح، مش كلام العميل — شوف chatBotDialect.
    chatUiEnglish.add(chatId);
  }
  await next();
});

bot.api.config.use(async (prev, method, payload, signal) => {
  const p = payload as { chat_id?: number | string; text?: string; parse_mode?: unknown };
  const isAdmin = p.chat_id === adminChatId(Deno.env.get("ZAD_ADMIN_CHAT_ID"));
  if ((method === "sendMessage" || method === "editMessageText") && typeof p.text === "string" && typeof p.chat_id === "number" && !isAdmin) {
    const dialect = await chatDialect(p.chat_id);
    (payload as { text: string }).text = localizeBotText(p.text, dialect);
    if (!p.parse_mode) (payload as { text: string }).text = stripRawMarkdown((payload as { text: string }).text);
  }
  return prev(method, payload, signal);
});

bot.command("start", async (ctx) => {
  const sb = createClient(SUPABASE_URL, SERVICE_ROLE_KEY);
  const chatId = ctx.chat.id;
  if (isFamilyInviteCode(ctx.match as string | undefined)) {
    await ctx.reply(FAMILY_CODE_REPLY);
    return;
  }
  const code = normalizeBindingCode(ctx.match as string | undefined);

  if (!code) {
    const userId = await resolveUserId(sb, chatId);
    if (userId) {
      await ctx.reply("اختار من تحت:", { reply_markup: toGrammyKeyboard(mainMenuKeyboard()) });
    } else {
      await ctx.reply("أهلاً! لو عندك كود ربط من تطبيق زاد ابعته كده: /start الكود");
    }
    return;
  }
  await redeemLinkCode(ctx, sb, code);
});

/** كود جديد = إثبات ملكية الحساب اللي عمله، فالشات بيتنقل له حتى لو كان مربوط بحساب تاني — في
 * transaction واحدة جوه الداتابيز (20261010120000). من «/start الكود» أو الكود لوحده كرسالة. */
async function redeemLinkCode(ctx: Context, sb: SupabaseClient, code: string): Promise<void> {
  const chatId = ctx.chat!.id;
  if (!isCustomerChatId(chatId)) return; // جروب أو شات الأدمن مابيتربطوش
  const { data, error } = await sb.rpc("zad_redeem_telegram_code", { p_code: code, p_chat_id: chatId });
  if (error) console.error("[start] redeem failed:", error.message);
  const status = error ? null : ((data as { status?: BindingStatus } | null)?.status ?? null);
  if (status === "bound" || status === "moved" || status === "already_bound") {
    await ctx.reply(bindingReply(status), { reply_markup: toGrammyKeyboard(mainMenuKeyboard()) });
    const userId = (data as { user_id?: string }).user_id;
    // أول ربط للحساب ده (مش «مربوط بالفعل»): ترحيب بصوت زاد، في الخلفية — الرد النصي وصل خلاص.
    if (userId && status !== "already_bound") runInBackground(sendLinkWelcome(sb, userId, chatId));
    if (userId) await maybeAskCountry(sb, chatId, userId);
  } else {
    await ctx.reply(bindingReply(status));
  }
}

/** «كلّم موظف دعم» و«إنهاء» من العميل: /human و/end وأزرار se:. */
async function liveSupportFromCustomer(ctx: Context, action: "start" | "end"): Promise<void> {
  const sb = createClient(SUPABASE_URL, SERVICE_ROLE_KEY);
  const userId = await resolveUserId(sb, ctx.chat!.id);
  if (!userId) {
    await ctx.reply(LIVE_TEXT.needLink);
    return;
  }
  const said = action === "start" ? await openFromTelegram(sb, userId) : await endByCustomer(sb, userId);
  await ctx.reply(
    LIVE_TEXT[said],
    said === "opened" || said === "already" ? { reply_markup: toGrammyKeyboard(END_KEYBOARD) } : undefined,
  );
}

bot.command("human", (ctx) => liveSupportFromCustomer(ctx, "start"));
bot.command("end", (ctx) => liveSupportFromCustomer(ctx, "end"));
bot.callbackQuery(/^se:(start|end)$/, async (ctx) => {
  await ctx.answerCallbackQuery().catch(() => {});
  await liveSupportFromCustomer(ctx, ctx.callbackQuery.data === "se:start" ? "start" : "end");
});

bot.command("unlink", async (ctx) => {
  const sb = createClient(SUPABASE_URL, SERVICE_ROLE_KEY);
  const { data, error } = await sb.rpc("zad_unlink_telegram_chat", { p_chat_id: ctx.chat.id });
  if (error) console.error("[unlink] failed:", error.message);
  const status = error ? null : ((data as { status?: "unlinked" | "not_bound" } | null)?.status ?? null);
  await ctx.reply(unlinkReply(status));
});

bot.command("menu", async (ctx) => {
  const sb = createClient(SUPABASE_URL, SERVICE_ROLE_KEY);
  const userId = await resolveUserId(sb, ctx.chat.id);
  if (!userId) {
    await ctx.reply("أهلاً! لو عندك كود ربط من تطبيق زاد ابعته كده: /start الكود");
    return;
  }
  await ctx.reply("اختار من تحت، أو اسألني أي حاجة بالكلام العادي:", {
    reply_markup: toGrammyKeyboard(mainMenuKeyboard()),
  });
});

/** التحليل الكامل — نفس بيانات الشات، بس السؤال جاهز، عشان العميل ياخد قراءة شاملة
 * من غير ما يكتب سؤال. */
// ── مكتب الدعم (supportDesk.ts، 20261107123000) — شات الأدمن بس ─────────────────────────────────────────────
/** الشات ده هو شات الأدمن ومش شات عميل؟ نفس شرط admin_alert. */
async function isAdminChat(sb: SupabaseClient, chatId: number | undefined): Promise<boolean> {
  const admin = adminChatId(Deno.env.get("ZAD_ADMIN_CHAT_ID"));
  if (admin === null || chatId !== admin) return false;
  return !(await resolveUserId(sb, chatId));
}

bot.command("support", async (ctx) => {
  const sb = createClient(SUPABASE_URL, SERVICE_ROLE_KEY);
  if (!(await isAdminChat(sb, ctx.chat.id))) return; // صمت: الأمر مش موجود لأي حد تاني
  const cmd = parseSupportCommand("support", String(ctx.match ?? ""));
  if (cmd.kind !== "lookup") {
    await ctx.reply(SUPPORT_USAGE.support);
    return;
  }
  const { data, error } = await sb.rpc("zad_support_lookup", { p_admin_chat: ctx.chat.id, p_query: cmd.query });
  if (error) {
    console.error("[support] lookup failed:", error.message);
    await ctx.reply(SUPPORT_TEXT.lookupFailed);
    return;
  }
  await ctx.reply(formatLookup(data as Record<string, unknown> | null));
});

bot.command("extend", async (ctx) => {
  const sb = createClient(SUPABASE_URL, SERVICE_ROLE_KEY);
  if (!(await isAdminChat(sb, ctx.chat.id))) return;
  const cmd = parseSupportCommand("extend", String(ctx.match ?? ""));
  if (cmd.kind !== "extend") {
    await ctx.reply(SUPPORT_USAGE.extend);
    return;
  }
  await ctx.reply(`تجديد ${cmd.tier ?? "الباقة الحالية (أو pro)"} ${cmd.days} يوم للحساب ${cmd.userId}؟`, {
    reply_markup: {
      inline_keyboard: [[
        { text: "جدّد", callback_data: extendCallback(cmd.userId, cmd.days, cmd.tier) },
        { text: "إلغاء", callback_data: "sx:cancel" },
      ]],
    },
  });
});

// اللي ممكن الخبر يوصلهم: مربوطين بتليجرام، أو عندهم موبايل مسجّل. null = القراية فشلت.
async function releaseAudience(sb: SupabaseClient): Promise<Person[] | null> {
  const [linked, phones, children] = await Promise.all([
    listBoundChats(sb),
    sb.from("zad_fcm_tokens").select("user_id"),
    sb.from("family_members").select("user_id").eq("role", "child"),
  ]);
  const error = phones.error ?? children.error;
  // listBoundChats بترجّع فاضي لو القراية فشلت، والأدمن نفسه عنده عملاء مربوطين: فاضي = ماقريناش.
  if (error || !linked.length) {
    console.error("[update] audience failed:", error?.message ?? "no linked chats");
    return null;
  }
  return whoToTell(linked, phones.data ?? [], children.data ?? []);
}

async function broadcastRelease(sb: SupabaseClient): Promise<ReleaseResult | null> {
  const people = await releaseAudience(sb);
  if (!people) return null;
  const newsFor = async (userId: string) => releaseNews(await accountDialect(sb, userId));
  return await sendRelease(people, {
    claim: async (p) => {
      const news = await newsFor(p.userId);
      const { error } = await sb.from("app_notifications")
        .insert({ user_id: p.userId, title: news.title, message: news.push, dedupe_key: RELEASE_KEY });
      if (error && error.code !== "23505") throw new Error(error.message);
      return !error;
    },
    telegram: async (p) => {
      const news = await newsFor(p.userId);
      await sendTelegramMessage(p.chatId!, news.telegram, [[{ text: news.button, url: PLAY_PAGE }]]);
    },
    push: async (p) => {
      const news = await newsFor(p.userId);
      return await pushToDevice(sb, p.userId, news.title, news.push, { source_url: PLAY_PAGE }, false, false);
    },
    release: async (p) => {
      await sb.from("app_notifications").delete().eq("user_id", p.userId).eq("dedupe_key", RELEASE_KEY);
    },
  });
}

bot.command("update", async (ctx) => {
  const sb = createClient(SUPABASE_URL, SERVICE_ROLE_KEY);
  if (!(await isAdminChat(sb, ctx.chat.id))) return;
  const people = await releaseAudience(sb);
  if (!people?.length) {
    await ctx.reply(people ? releaseQuestion(people) : UPDATE_TEXT.readFailed);
    return;
  }
  await ctx.reply(releaseQuestion(people), {
    reply_markup: {
      inline_keyboard: [
        [{ text: "شوف الصفحة على جوجل بلاي", url: PLAY_PAGE }],
        [{ text: "ابعت", callback_data: "sx:update" }, { text: "إلغاء", callback_data: "sx:cancel" }],
      ],
    },
  });
});

bot.callbackQuery(/^sx:/, async (ctx) => {
  const sb = createClient(SUPABASE_URL, SERVICE_ROLE_KEY);
  await ctx.answerCallbackQuery().catch(() => {});
  if (!(await isAdminChat(sb, ctx.chat?.id))) return;
  const data = ctx.callbackQuery.data;
  if (data === "sx:cancel") {
    await ctx.editMessageText(SUPPORT_TEXT.cancelled).catch(() => {});
    return;
  }
  if (data === "sx:update") {
    await ctx.editMessageText(UPDATE_TEXT.sending).catch(() => {});
    const done = await broadcastRelease(sb);
    await ctx.editMessageText(done ? releaseDone(done) : UPDATE_TEXT.readFailed).catch(() => {});
    return;
  }
  const req = parseExtendCallback(data);
  if (!req) return;
  const { data: res, error } = await sb.rpc("zad_support_extend", {
    p_admin_chat: ctx.chat!.id, p_user: req.userId, p_days: req.days, p_tier: req.tier,
  });
  if (error) console.error("[support] extend failed:", error.message);
  await ctx.editMessageText(error ? SUPPORT_TEXT.extendFailed : formatExtend(res as Record<string, unknown> | null))
    .catch(() => {});
});

/**
 * ترشيحات أمازون (ZAD_PLAN ١٠.٤): أهم ٣ حاجات ناقصة في البيت، بزراير لمتجر أمازون بتاع بلده وتاجه.
 * من غير موديل — نفس الاحتياج والكتالوج بتوع شريط أمازون في الرئيسية. المخزن مخزن البيت (زي restock_link).
 */
async function replyAmazonPicks(sb: SupabaseClient, userId: string, reply: Context["reply"]): Promise<void> {
  // وضع الأطفال: مفيش ترشيح شرا (بند ٤٩). فشل القراءة = مفيش ترشيح.
  const role = await sb.from("family_members").select("role").eq("user_id", userId).eq("role", "child").limit(1);
  if (role.error || (role.data?.length ?? 0) > 0) {
    await reply("ترشيحات الشرا مش متاحة على الحساب ده — اطلبها من بابا أو ماما.");
    return;
  }
  const family = await householdFamilyId(sb, userId);
  const [inv, shop, catalog, user] = await Promise.all([
    sb.from("zad_inventory").select("item_name,quantity,low_stock_threshold,unit").or(householdFilter(userId, family)).limit(300),
    sb.from("zad_shopping_list").select("item_name,is_purchased").or(householdFilter(userId, family)).eq("is_purchased", false).limit(100),
    sb.from("affiliate_products").select("id,product_name_ar,product_name_search_keywords,asin,asin_verified,image_url,average_price_sar,is_active").eq("is_active", true).limit(200),
    sb.from("zad_users").select("country").eq("id", userId).maybeSingle(),
  ]);
  // «هيخلص» = رقم التطبيق؛ prior_days_for لـ«لسه» بس. فشل = الاحتياج من الكمية والقايمة.
  const [runout, prior] = await Promise.all([
    sb.rpc("zad_pantry_runout_for", { p_user: userId }),
    sb.rpc("zad_pantry_prior_days_for", { p_user: userId }),
  ]);
  if (runout.error) console.error("[amazon_picks] days left failed:", runout.error.message);
  if (prior.error) console.error("[amazon_picks] household prior failed:", prior.error.message);
  const failed = [inv, shop, catalog, user].find((r) => r.error);
  if (inv.error || shop.error) {
    console.error("[amazon_picks] read failed:", failed?.error?.message);
    await reply("مقدرتش أشوف المخزن دلوقتي — جرب تاني كمان شوية.");
    return;
  }
  if (failed) console.error("[amazon_picks] partial read:", failed.error?.message);
  const pickCountry = (user.data as { country?: string | null } | null)?.country;
  if (!amazonDelivers(pickCountry, (n) => Deno.env.get(n))) {
    await reply("ترشيحات أمازون مش متاحة في بلدك لسه.");
    return;
  }
  const market = marketFor(pickCountry, (n) => Deno.env.get(n));
  const picks = amazonPicks(
    inv.data ?? [], shop.data ?? [], catalog.data ?? [], market, 3, amazonDays(runout.data, prior.data), await loadAffinity(sb, userId),
  );
  const rows = amazonButtonRows(picks, (u) => amazonOpenUrl(SUPABASE_URL, u));
  await reply(amazonPicksReply(picks, market.domain), rows.length ? { reply_markup: toGrammyKeyboard(rows) } : undefined);
}

bot.command("amazon", async (ctx) => {
  const sb = createClient(SUPABASE_URL, SERVICE_ROLE_KEY);
  const userId = await resolveUserId(sb, ctx.chat.id);
  if (!userId) {
    await ctx.reply("الحساب ده مش مربوط — افتح تطبيق زاد واعمل كود ربط.");
    return;
  }
  await replyAmazonPicks(sb, userId, ctx.reply.bind(ctx));
});

bot.command("tahlil", async (ctx) => {
  const sb = createClient(SUPABASE_URL, SERVICE_ROLE_KEY);
  const userId = await resolveUserId(sb, ctx.chat.id);
  if (!userId) {
    await ctx.reply("الحساب ده مش مربوط — افتح تطبيق زاد واعمل كود ربط.");
    return;
  }
  await ctx.replyWithChatAction("typing").catch(() => {});
  // نفس لفة العقل اللي الرسالة النصية بتاخدها — عقل واحد.
  const analysisPrompt = "اعملي تحليل سريع لوضعي المالي وحالة البيت: أهم ٣ ملاحظات، وأهم حاجة أعملها دلوقتي.";
  const language = await resolveTurnLanguage(sb, userId, ctx.chat.id);
  const tahlilReqId = ctx.message?.message_id != null ? `telegram:${ctx.chat.id}:${ctx.message.message_id}` : undefined;
  const { result: turn, errorReason } = await agentTurn(userId, analysisPrompt, [], { confirmWrites: true, language, requestId: tahlilReqId });
  if (turn?.reply.trim()) {
    await ctx.reply(clampForTelegram(`${turn.reply.trim()}\n\nالتحليل العميق في التطبيق.`));
    return;
  }
  // من غير عقل احتياطي (تشخيص زاد ١.٢): كان بيرد بتحليل من موديل تاني بشخصية تانية لما العقل يقع.
  if (errorReason) console.error("tahlil: the brain did not answer:", errorReason);
  await ctx.reply(errorReason
    ? `${userFacingFailure(errorReason)} — ابعت /tahlil تاني كمان شوية.`
    : "معلش، التحليل مش متاح دلوقتي — جرب كمان شوية.");
});

// المحادثة الحقيقية — أي كلام عادي بيروح لزاد بنفس السياق والشخصية بتوع الشات
// اللي جوه التطبيق، مش رد ثابت بقائمة أزرار زي النسخة الأولى.
/**
 * لفة الوكيل + تجهيز الرد، من غير أي اعتماد على نوع الرسالة اللي جابت النص.
 * اتفصلت عن `bot.on("message:text")` عشان الصوت يقدر يستخدم **نفس** اللفة بالظبط:
 * كان الصوت بيعدي على `voice_agent` اللي بيعرف ٧ أفعال، والنص بياخد ٣٦ أداة — يعني
 * فويس نوت بتقول "اشترك نتفليكس ١٠٠ في الشهر" مكانش ليها أي طريق تتسجل كاشتراك.
 * القناة مالهاش لازمة تحدد قدرات الوكيل.
 *
 * بترجّع null بس لما اللفة نفسها تقع (نت/موديل/مهلة) — ساعتها المنادي بيقع على
 * الرد القرائي، وبيقول للعميل صراحةً إن التنفيذ ماحصلش.
 */
const TELEGRAM_RETRY_TRIGGER = "telegram_retry";
/** بعدها الرسالة بتتساب والعميل بيتقاله يبعتها تاني — رد بعد نص ساعة مابقاش رد. */
const RETRY_WINDOW_MS = 30 * 60 * 1000;
const RETRY_MAX_ATTEMPTS = 3;

/** سياق قرار إشعار البوت: توقيت العميل نفسه (zad_users.timezone وإلا سوقه)، وآخر رسالة من أي مسار. */
async function pushContext(sb: SupabaseClient, userId: string, alreadyClaimed: boolean, nowMs: number) {
  const [u, sent, out] = await Promise.all([
    sb.from("zad_users").select("country,timezone,sleep_bed,sleep_wake").eq("id", userId).maybeSingle(),
    sb.from("zad_bot_notification_push").select("notification_id", { count: "exact", head: true })
      .eq("user_id", userId).eq("status", "sent").gt("created_at", new Date(nowMs - 86_400_000).toISOString()),
    recentOutbound(sb, userId, new Date(nowMs - PUSH_GAP_MS).toISOString(), ["chat_voice_reply"]),
  ]);
  const row = u.data as { country?: string | null; timezone?: string | null; sleep_bed?: string | null; sleep_wake?: string | null } | null;
  let tz = row?.timezone ?? "";
  if (!tz) {
    const { data } = await sb.rpc("zad_market_timezone", { p_country: row?.country ?? null });
    tz = typeof data === "string" && data ? data : "UTC";
  }
  return {
    alreadyClaimed, tz, sleepBed: row?.sleep_bed ?? null, sleepWake: row?.sleep_wake ?? null,
    sentLast24h: sent.count ?? 0, lastOutboundMs: latestOutboundMs(out),
  };
}

/** إشعارات اتأجلت (ساعات نوم أو مسافة): تتبعت لما الوقت يسمح، وبعد ٦ ساعات بتفضل في التطبيق بس. بتتنده كل دقيقتين. */
async function drainHeldNotifications(sb: SupabaseClient, nowMs = Date.now()): Promise<{ sent: number; held: number }> {
  const out = { sent: 0, held: 0 };
  const { data: held } = await sb.from("zad_bot_notification_push").select("notification_id,user_id,created_at")
    .eq("status", "skipped").in("reason", [...HELD_PUSH_REASONS])
    .gte("created_at", new Date(nowMs - HELD_PUSH_MAX_AGE_MS).toISOString()).order("created_at").limit(25);
  const usersDone = new Set<string>();
  for (const h of (held ?? []) as Array<{ notification_id: string; user_id: string }>) {
    if (usersDone.has(h.user_id)) { out.held++; continue; }
    try {
      const { data: n } = await sb.from("app_notifications").select("title,message").eq("id", h.notification_id).maybeSingle();
      const note = n as { title?: string; message?: string } | null;
      if (!note?.title) { await sb.from("zad_bot_notification_push").update({ reason: "gone" }).eq("notification_id", h.notification_id); continue; }
      const chatId = await resolveChatId(sb, h.user_id);
      if (chatId === null) continue;
      const decision = decideNotificationPush(await pushContext(sb, h.user_id, false, nowMs), nowMs, note.title);
      if (!decision.send) {
        if (decision.reason === "daily_cap") await sb.from("zad_bot_notification_push").update({ reason: "daily_cap" }).eq("notification_id", h.notification_id);
        else out.held++;
        usersDone.add(h.user_id);
        continue;
      }
      if (!await attentionTake(sb, h.user_id, "telegram_notification", isPlanWelcome(note.title), { title: note.title })) {
        await sb.from("zad_bot_notification_push").update({ reason: "attention_cap" }).eq("notification_id", h.notification_id);
        continue;
      }
      // حجز قبل الإرسال: تشغيلة تانية متداخلة ماتبعتش نفس الإشعار.
      const { data: mine } = await sb.from("zad_bot_notification_push").update({ reason: "sending" })
        .eq("notification_id", h.notification_id).in("reason", [...HELD_PUSH_REASONS]).select("notification_id");
      if (!mine?.length) continue;
      await sendTelegramMessage(chatId, notificationText(note.title, note.message ?? ""));
      await sb.from("zad_bot_notification_push").update({ status: "sent", reason: null, sent_at: new Date().toISOString() }).eq("notification_id", h.notification_id);
      usersDone.add(h.user_id);
      out.sent++;
    } catch (e) {
      console.error("drainHeldNotifications failed:", e);
    }
  }
  return out;
}

/** يعيد رسايل تليجرام اللي العقل وقع عليها. كل صف بيتحجز بزيادة attempts قبل التنفيذ. */
async function retryFailedTurns(sb: SupabaseClient): Promise<{ answered: number; dropped: number; waiting: number }> {
  const { data: rows } = await sb.from("zad_brain_queue")
    .select("id,user_id,user_message,attempts,created_at")
    .eq("trigger", TELEGRAM_RETRY_TRIGGER)
    .order("created_at", { ascending: true })
    .limit(5);
  let answered = 0, dropped = 0, waiting = 0;
  for (const row of (rows ?? []) as Array<{ id: string; user_id: string; user_message: string; attempts: number; created_at: string }>) {
    let msg: { chat_id?: number; text?: string; replied_to?: string } = {};
    try { msg = JSON.parse(row.user_message ?? "{}"); } catch { /* صف بايظ: بيتشال تحت */ }
    // صف قديم من جروب أو شات الأدمن = من غير شات: بيتشال من غير لفة ولا رد.
    const chatId = isCustomerChatId(msg.chat_id) ? Number(msg.chat_id) : 0;
    const text = String(msg.text ?? "").trim();
    const expired = Date.now() - Date.parse(row.created_at) > RETRY_WINDOW_MS || row.attempts >= RETRY_MAX_ATTEMPTS;
    if (!chatId || !text || expired) {
      await sb.from("zad_brain_queue").delete().eq("id", row.id);
      if (chatId && text) {
        const giveUp = `معلش، ماقدرتش أرد على «${text.slice(0, 80)}» — ابعتها تاني لو لسه محتاجها`;
        await sendTelegramMessage(chatId, giveUp);
        await recordChatTurn(sb, row.user_id, "assistant", giveUp);
      }
      dropped++;
      continue;
    }
    // الحجز: لو نسخة تانية من الجوب حجزته قبلنا، attempts اتغيّر وده مابيرجعش صف.
    const { data: claimed } = await sb.from("zad_brain_queue")
      .update({ attempts: row.attempts + 1 }).eq("id", row.id).eq("attempts", row.attempts).select("id");
    if (!claimed?.length) continue;
    // إعادة محاولة: العميل مش مستني الرد، واللفة الأولى يمكن كتبت ⇒ الفلوس بكارت تأكيد.
    const turn = await agentTurnReply(sb, row.user_id, chatId, text, false, true, false, true, `telegram:retry:${row.id}`, msg.replied_to);
    if (turn.lines.length === 0) {
      waiting++;
      continue;
    }
    const body = clampForTelegram(`بخصوص «${text.slice(0, 60)}»:\n\n${turn.lines.join("\n\n")}`);
    const rows = turnKeyboard(turn);
    await sendTelegramMessage(chatId, body, rows.length ? rows : undefined);
    for (const f of turn.followUps ?? []) await sendTelegramMessage(chatId, f.text, f.keyboard);
    await sb.from("zad_brain_queue").delete().eq("id", row.id);
    answered++;
  }
  return { answered, dropped, waiting };
}

async function agentTurnReply(
  sb: SupabaseClient,
  userId: string,
  chatId: number,
  text: string,
  recordUser = true,
  confirmWrites = false,
  voiceMode = false,
  detectFromText = true,
  requestId?: string,
  repliedTo?: string | null,
): Promise<{ lines: string[]; pendingId?: string; toolPendingId?: string; followUps?: ConfirmFollowUp[]; errorReason?: string; needsAdCredit?: boolean; sheinLinks?: string[]; undo?: InlineKeyboardButton[][]; appCommands?: InlineKeyboardButton[][]; note?: string }> {
  // ── ربط الإجابة بالسؤال ──────────────────────────────────────────────────
  // زاد بيبعت أسئلة على تليجرام ("راتبك بيجي يوم ١٦ من كل شهر — أظبط الشهر عندك على
  // كده؟") والرد بييجي كرسالة عادية مالهاش أي علاقة بالسؤال. حصل فعلاً: السؤال كان عن
  // **يوم** بداية الدورة، العميل رد "لا بوم 30"، والوكيل قرا الرقم كـ**سقف شهري ٣٠
  // جنيه** واستنى تأكيد عليه. الرقم كان صح والوحدة غلط، ومحدش كان عارف إن فيه سؤال أصلاً.
  //
  // السؤال المعلّق بيتبعت كـ**سياق** مش كـwrapper. ده مقصود: لو لفّينا الرسالة في
  // ANSWER_PREFIX زي ما التطبيق بيعمل، بنبقى بنجزم إنها إجابة — والعميل ساعات بيبعت
  // طلب جديد تماماً والسؤال لسه معلّق ("سجل ٥٠ قهوة"). السياق بيدّي النموذج القدرة
  // يربط، والتعليمات بتقوله يتجاهل لو مفيش علاقة. الجزم بيغلط، الاختيار لأ.
  const q = await loadOpenQuestion(sb, userId);
  let outgoing = q ? questionBlock(q, text) : text;

  // تأكيدات مستنية زرار (ZAD_PLAN ١٠.٧): بعد بلوك السؤال (عدّاد PENDING_QUESTION_MAX_TURNS بيدوّر على أوله)، وقبل
  // الرسالة. آخر ساعتين بس — الأقدم العميل سابه، وانتهاء صلاحيته بيقفله.
  const { data: waiting } = await sb.from("telegram_pending_writes")
    .select("amount,title,txn_kind")
    .eq("user_id", userId).eq("status", "pending")
    .gt("expires_at", new Date().toISOString())
    .gte("created_at", new Date(Date.now() - 2 * 60 * 60 * 1000).toISOString())
    .order("created_at", { ascending: true }).limit(8);
  if (Array.isArray(waiting) && waiting.length > 0) {
    const cur = String((await sb.from("zad_users").select("currency").eq("id", userId).maybeSingle()).data?.currency ?? "");
    const block = pendingConfirmsBlock(waiting as Array<{ amount: number | null; title: string | null; txn_kind: string | null }>, cur);
    if (block) outgoing = outgoing === text ? block + text : outgoing.slice(0, outgoing.length - text.length) + block + text;
  }

  // قبل الرسالة نفسها مش قبل بلوك السؤال (عدّاد السؤال المعلّق بيدوّر على أول الرسالة).
  const intentHint = replyIntentHint(text, (waiting?.length ?? 0) > 0);
  if (intentHint) outgoing = outgoing.slice(0, outgoing.length - text.length) + intentHint + text;
  outgoing = outgoing.slice(0, outgoing.length - text.length) + repliedToBlock(repliedTo) + text;

  // السياق بيتقرا **قبل** ما رسالة اللفة دي تتسجل، عشان الرسالة الحالية تتبعت
  // مرة واحدة (في `message`) مش مرتين.
  const history = await loadChatHistory(sb, userId);
  const language = await resolveTurnLanguage(sb, userId, chatId, detectFromText ? text : null);
  const { result, errorReason } = await agentTurn(userId, outgoing, history, { userText: text, confirmWrites, voiceMode, language, requestId });
  // ملخصات الأدوات بتتعرض وبتتحفظ (telegram_pending_tools) بعد باب العمولة.
  const turn = result && commerceTurn(result);
  // بتتسجل حتى لو اللفة فشلت: العميل قالها فعلاً، والرسالة الجاية محتاجة تشوفها.
  // ده بالظبط سيناريو "اخصم 50 جنيه" ← "مصروف" — الأولى لازم تعيش عشان التانية تفهم.
  // كلام العميل بس: البلوكات اللي فوق للفة دي، ولما كانت بتتحفظ كان العقل يقراها بعدين كإنها كلامه.
  if (recordUser) await recordChatTurn(sb, userId, "user", text);
  if (!turn) return { lines: [], errorReason: errorReason ?? "agent turn unavailable" };

  // لفة رجعت 200 وهي فاضية تماماً — لا رد، ولا أداة اتنفذت، ولا اقتراح — كانت بتخرج
  // بـ lines فاضية و errorReason غير موجود، فالمعالج تحت كان بيفتكرها الـ fallback
  // القرائي العادي ويرد على العميل من غير أي تحذير. من ناحية العميل دي نفس حالة
  // "الوكيل مش متاح" بالظبط، فلازم تحمل نفس السبب الصريح.
  if (!turn.reply?.trim() && !turn.executed?.length && !turn.proposals?.length) {
    return { lines: [], errorReason: "zad-brain returned an empty turn (HTTP 200, no reply, no executed tool, no proposal)" };
  }

  // نفاد رصيد الإعلانات: الرد بياخد زر شحن. لو رجعنا بنص وبس، العميل واقف في
  // تليجرام ومش عارف يعمل إيه — والحل جوه التطبيق.
  if (turn.needs_ad_credit) {
    await recordChatTurn(sb, userId, "assistant", turn.reply);
    return { lines: [turn.reply.trim()], needsAdCredit: true };
  }

  // العقل صنّف المصروف في لفة شايلة السؤال ⇒ السؤال اتجاوب، مايتلزقش في الرسالة الجاية.
  if (q && pendingQuestionAnswered(turn.executed.map((e) => e.tool))) {
    await sb.from("zad_insights").update({ status: "acted" }).eq("id", q.id).eq("status", "pending");
  }

  const lines: string[] = [];
  if (turn.reply.trim()) lines.push(turn.reply.trim());
  for (const done of turn.executed) lines.push(`• ${isolate(sanitizeName(done.summary))}`);
  // رد العقل بيتسجل كمان — من غيره العميل يفتكر إن البوت سأله سؤال، والبوت
  // يشوف رسالة العميل بلا السؤال اللي ردّت عليه. بالإيصالات (✅) كمان: لفة ردها كله
  // إيصال كانت بتتسجل من غير رد خالص (٢٠٢٦-٠٩-٣٠ ٢٢:٣٤ «اصحي كمان دقيقة»)، فتاني يوم
  // سؤال «سعر حليب فيفا» قرا الطلب كأنه لسه مستني وسجّل ميعاد صحيان تاني.
  await recordChatTurn(sb, userId, "assistant", lines.join("\n"));

  // كل اقتراح بزرار (ZAD_PLAN ١٠.٧، planConfirmations): الأول بيركب على رسالة الرد، والباقي رسايل تحتها كل واحدة
  // بزرارها. الفلوس الأول — تأكيد معاملة أخطر من تأكيد أداة تانية. رسالة تليجرام الواحدة بتشيل كيبورد واحد.
  const { ordered, overflow } = planConfirmations(turn.proposals);
  let pendingId: string | undefined;
  let toolPendingId: string | undefined;
  const followUps: ConfirmFollowUp[] = [];
  const whoAsks: ConfirmFollowUp[] = [];
  let currency: string | null = null;
  for (const proposal of ordered) {
    if (isWhoAsk(proposal.tool, proposal.input)) {
      const { data: row, error } = await sb.from("telegram_pending_tools").insert({
        user_id: userId, chat_id: chatId, tool: proposal.tool, input: proposal.input, summary: proposal.summary,
      }).select("id").single();
      if (error || !row) {
        console.error("pending who insert failed:", error);
        lines.push(`${proposal.summary} — ردّ عليّ بالاسم.`);
        continue;
      }
      const options = await medicineWhoOptions(sb, userId).catch(() => []);
      whoAsks.push({ text: proposal.summary, keyboard: whoKeyboard((row as { id: string }).id, options) });
      continue;
    }
    let confirm: { text: string; keyboard: InlineKeyboardButton[][]; spendId?: string; toolId?: string } | null;
    if (proposal.tool === "log_transaction") {
      currency ??= String((await sb.from("zad_users").select("currency").eq("id", userId).maybeSingle()).data?.currency ?? "غير معروف");
      const cur: string = currency;
      const amount = Number(proposal.input.amount);
      const kind = proposal.input.txn_kind === "income" ? "income" : "expense";
      const title = String(proposal.input.title ?? "مصروف").slice(0, 80);
      const category = String(proposal.input.category ?? "أخرى").slice(0, 40);
      // «اشتريت لبن وعيش بـ٤٠»: الأصناف بتتحجز مع المصروف (٣.٦ د) وبتتسجل معاه في شرا واحد.
      const boughtLines = kind === "expense" && Array.isArray(proposal.input.lines) && proposal.input.lines.length > 0
        ? proposal.input.lines.slice(0, 30)
        : null;
      const { data: pending, error } = await sb.from("telegram_pending_writes").insert({
        user_id: userId,
        chat_id: chatId,
        txn_kind: kind,
        amount,
        title,
        category,
        confidence: null,
        purchase_lines: boughtLines,
        input: proposal.input,
      }).select("id").single();
      if (error || !pending) {
        console.error("pending write insert failed:", error);
        lines.push(`معلش، مقدرتش أجهّز تأكيد «${isolate(sanitizeName(title))}» — جرب تاني.`);
        continue;
      }
      const spendId = (pending as { id: string }).id;
      confirm = {
        text: confirmSpendMessage({ is_spend: true, kind, amount, title, category, confidence: 1 }, cur, null,
          spendCardExtras(proposal.input).map((line) => isolate(sanitizeName(line)))),
        keyboard: confirmSpendKeyboard(spendId),
        spendId,
      };
    } else {
      const { data: row, error } = await sb.from("telegram_pending_tools").insert({
        user_id: userId,
        chat_id: chatId,
        tool: proposal.tool,
        input: proposal.input,
        summary: proposal.summary,
      }).select("id").single();
      if (error || !row) {
        console.error("pending tool insert failed:", error);
        lines.push(`${proposal.summary} — معلش، مقدرتش أجهّز التأكيد. جرب تاني.`);
        continue;
      }
      const toolId = (row as { id: string }).id;
      confirm = { text: `${proposal.summary}\n\nأأكدها؟`, keyboard: confirmToolKeyboard(toolId), toolId };
    }
    if (!pendingId && !toolPendingId) {
      lines.push(confirm.text);
      pendingId = confirm.spendId;
      toolPendingId = confirm.toolId;
    } else {
      followUps.push({ text: confirm.text, keyboard: confirm.keyboard });
    }
  }
  for (const extra of overflow) {
    lines.push(`${extra.summary} — ابعتها في رسالة لوحدها عشان أقدر أحط ليها زر تأكيد.`);
  }
  // Plan 3.2: once a day per chat, under the reply only. Kept out of `lines`, which are stored and spoken.
  const note = turn.backup && await claimSend(sb, "backup_note", userId, String(chatId), new Date().toISOString().slice(0, 10))
    ? `\n\n${backupNoteText(language)}`
    : "";
  if (followUps.length > 0) lines.push(`وتحت ${followUps.length === 1 ? "تأكيد تاني" : `${followUps.length} تأكيدات كمان`} — كل عملية بزرارها.`);
  followUps.push(...whoAsks);
  if (lines.length === 0) lines.push("محتاج أعرف الأول لمين.");
  return {
    lines,
    note,
    pendingId,
    toolPendingId,
    followUps,
    sheinLinks: turn.shein_links,
    undo: undoRows(turn.executed ?? []),
    appCommands: appCommandButtons(turn.app_commands, SUPABASE_URL),
  };
}

/** اقتراح دوا من غير «لمين» (zad-brain agent_turn) = سؤال بأزرار، مش تأكيد. */
function isWhoAsk(tool: string, input: Record<string, unknown> | null | undefined): boolean {
  return tool === "add_pharmacy_item" && !input?.for_person && !input?.for_member_id;
}

/** كيبورد رسالة الرد: تأكيد (لو فيه) وبعده زراير «ارجع فيه» للي اتنفذ وأزرار فتح التطبيق. */
function turnKeyboard(
  turn: { pendingId?: string; toolPendingId?: string; undo?: InlineKeyboardButton[][]; appCommands?: InlineKeyboardButton[][] },
): InlineKeyboardButton[][] {
  const confirm = turn.pendingId ? confirmSpendKeyboard(turn.pendingId)
    : turn.toolPendingId ? confirmToolKeyboard(turn.toolPendingId) : [];
  return [...confirm, ...(turn.undo ?? []), ...(turn.appCommands ?? [])];
}

/** تأكيد زيادة في نفس اللفة: رسالة لوحدها بزرارها، بعد رسالة الرد. */
type ConfirmFollowUp = { text: string; keyboard: InlineKeyboardButton[][] };

/**
 * تأكيد/رفض مصروف معلّق **بالنص** ("أيوه"/"لا") بدل الضغط على الزر — نفس منطق
 * مسار callback بالظبط: إعادة تحقق مالك، claim بـ status=idempotent، تنفيذ عبر
 * agent_confirm سيرفر-سايد. بيرجع true لو فيه pending اتعالج (فمتتعتبرش الرسالة
 * سؤال جديد)، وfalse لو مفيش حاجة معلّقة.
 */
async function handleSpendCallbackText(
  ctx: { reply: (t: string, o?: { reply_markup: InlineKeyboard }) => Promise<unknown> },
  sb: SupabaseClient,
  userId: string,
  isAffirm: boolean
): Promise<boolean> {
  const { data: rows } = await sb.from("telegram_pending_writes")
    .select("id,txn_kind,amount,title,category,status,expires_at,wallet,merchant_name,source_type,purchase_lines,input")
    .eq("user_id", userId)
    .eq("status", "pending")
    .order("created_at", { ascending: false })
    .limit(1);
  const row = (rows as {
    id: string; txn_kind: string; amount: number; title: string;
    category: string | null; status: string; expires_at: string;
    wallet: string | null; merchant_name: string | null; source_type: string | null;
    purchase_lines: unknown; input: Record<string, unknown> | null;
  }[] | null)?.[0];
  if (!row) return false;

  if (!isAffirm) {
    await sb.from("telegram_pending_writes").update({ status: "cancelled" }).eq("id", row.id).eq("status", "pending");
    await ctx.reply("تمام، ملغيته");
    return true;
  }
  if (new Date(row.expires_at) < new Date()) {
    await sb.from("telegram_pending_writes").update({ status: "cancelled" }).eq("id", row.id);
    await ctx.reply("الطلب ده انتهت صلاحيته — ابعت المصروف تاني.");
    return true;
  }
  // صورة فاتورة محجوزة كشرا (٣.٦ ج): «أيوه» = «سجّل الكل»، ولو مفيش مبلغ اتقرا = الأصناف.
  // الأصناف من الشات («اشتريت لبن وعيش بـ٤٠») بتكمّل تحت مع log_transaction زي الزرار x:.
  if (row.amount == null || (row.purchase_lines != null && row.source_type === "receipt")) {
    await recordPendingPurchase(ctx, sb, userId, row as unknown as PendingPurchase & { status: string; expires_at: string },
      row.amount != null ? "all" : "lines");
    return true;
  }

  const claim = await claimPendingRow(sb, "telegram_pending_writes", row.id);
  if (claim === "already") return true;
  if (claim === "error") {
    await ctx.reply("حصلت مشكلة، جرب تاني.");
    return true;
  }

  // «أيوه» بالكتابة زي زرار التأكيد بالظبط.
  const confirmed = await agentConfirm(userId, "log_transaction", pendingSpendInput(row));
  if (!confirmed.ok) {
    console.error("telegram text confirmation via zad-brain refused:", String(confirmed.summary ?? "").slice(0, 200));
    await sb.from("telegram_pending_writes").update({ status: "pending" }).eq("id", row.id);
    const refused = refusedSpendReply(confirmed.summary, row.id);
    await ctx.reply(refused.text, refused.keyboard ? { reply_markup: toGrammyKeyboard(refused.keyboard) } : undefined);
    return true;
  }
  const { data: u } = await sb.from("zad_users").select("currency").eq("id", userId).maybeSingle();
  const cur = (u as { currency?: string } | null)?.currency ?? "غير معروف";
  await ctx.reply(`اتسجل: ${isolate(sanitizeName(row.title))} — ${isolate(money(row.amount, cur))}` + bankTwinNote(confirmed.summary));
  return true;
}

/**
 * تأكيد/رفض أداة غير مالية معلّقة **بالنص** — نفس بروتوكول مسار tx:/tc:: claim
 * مشروط بـ status ثم تنفيذ عبر zad-brain (agent_confirm). بترجع true لو اتعالجت.
 */
async function handleToolCallbackText(
  ctx: { reply: (t: string) => Promise<unknown> },
  sb: SupabaseClient,
  userId: string,
  isAffirm: boolean
): Promise<boolean> {
  const { data: rows } = await sb.from("telegram_pending_tools")
    .select("id,user_id,tool,input,summary,status,expires_at")
    .eq("user_id", userId)
    .eq("status", "pending")
    // «أيوه» مكتوبة بتأكد كارت اتعرض في تليجرام بس: كارت التطبيق ماشافهوش هنا.
    .eq("channel", "telegram")
    .order("created_at", { ascending: false })
    .limit(5);
  // سؤال «لمين الدوا؟» أو مبلغ الطلب مش «أيوه/لا»: بيتجاوب بزراره أو برقم.
  const row = (rows as {
    id: string; user_id: string; tool: string; input: Record<string, unknown>;
    summary: string; status: string; expires_at: string;
  }[] | null)?.find((r) => !isWhoAsk(r.tool, r.input) && r.tool !== "errand_done_amount" && r.tool !== "errand_unavailable_alt" && r.tool !== COURSE_TOOL);
  if (!row || row.user_id !== userId) return false;

  if (!isAffirm) {
    await sb.from("telegram_pending_tools").update({ status: "cancelled" }).eq("id", row.id).eq("status", "pending");
    await ctx.reply("تمام، ملغيته");
    return true;
  }
  if (new Date(row.expires_at).getTime() < Date.now()) {
    await sb.from("telegram_pending_tools").update({ status: "cancelled" }).eq("id", row.id);
    await ctx.reply("الطلب ده عدى عليه وقت طويل — ابعته تاني لو لسه عايزه.");
    return true;
  }

  const claim = await claimPendingRow(sb, "telegram_pending_tools", row.id);
  if (claim === "already") return true;
  if (claim === "error") {
    await ctx.reply("معلش، حصلت مشكلة — جرب تاني.");
    return true;
  }

  const confirmed = await agentConfirm(userId, row.tool, row.input);
  if (!confirmed.ok) {
    console.error("telegram tool text confirmation failed:", row.tool);
    await sb.from("telegram_pending_tools").update({ status: "pending" }).eq("id", row.id);
    await ctx.reply("معلش، التنفيذ فشل — جرب تاني.");
    return true;
  }
  await ctx.reply(`تنفذ: ${row.summary}`);
  return true;
}

function courseDeps(ctx: Context, sb: SupabaseClient, userId: string): CourseDeps {
  return {
    sb,
    userId,
    chatId: ctx.chat?.id ?? 0,
    exec: (tool, input) => agentExecute(userId, tool, input),
    ask: async (text, keyboard) =>
      (await ctx.reply(text, { reply_markup: keyboard ? toGrammyKeyboard(keyboard) : { force_reply: true } })).message_id,
    say: (text) => ctx.reply(text),
  };
}

/**
 * رد بمبلغ بعد «جبته» أو ببديل بعد «مش لاقيه» في طلب عيلة. بترجع true لو اتعالجت أو اتلغت.
 */
async function handlePendingErrandAmount(
  ctx: Context,
  sb: SupabaseClient,
  userId: string,
  text: string,
): Promise<boolean> {
  const { data: rows } = await sb.from("telegram_pending_tools")
    .select("id,user_id,tool,input,status,expires_at")
    .eq("user_id", userId)
    .in("tool", ["errand_done_amount", "errand_unavailable_alt"])
    .eq("status", "pending")
    .order("created_at", { ascending: false })
    .limit(10);
  const pending = pickErrandPending(
    (rows ?? []) as { id: string; user_id: string; tool: string; input: Record<string, unknown>; status: string; expires_at: string }[],
    ctx.message?.reply_to_message?.message_id,
  );
  if (!pending || pending.user_id !== userId) return false;
  const errandId = String(pending.input.errand_id ?? "");
  // بعد إلغاء أو انتهاء أو فشل: الزراير ترجع للمنفّذ يحاول تاني.
  const retryKeys = errandId
    ? { reply_markup: toGrammyKeyboard(errandKeyboard(errandId, { status: "accepted", role: "runner" }).inline_keyboard) }
    : undefined;
  if (new Date(pending.expires_at).getTime() < Date.now()) {
    await sb.from("telegram_pending_tools").update({ status: "cancelled" }).eq("id", pending.id);
    await ctx.reply("الطلب ده عدى عليه وقت طويل — ابعته تاني لو لسه عايزه.", retryKeys);
    return true;
  }
  if (isErrandCancelReply(text)) {
    await sb.from("telegram_pending_tools").update({ status: "cancelled" }).eq("id", pending.id).eq("status", "pending");
    await ctx.reply("تمام، ملغيته", retryKeys);
    return true;
  }
  const isAlt = pending.tool === "errand_unavailable_alt";
  const amount = isAlt ? null : parseErrandAmount(text);
  const alt = isAlt ? parseErrandAlt(text) : null;
  if (isAlt ? alt === undefined : amount === null) {
    await ctx.reply(isAlt ? ERRAND_WORDS.askAlt : ERRAND_WORDS.askAmount, { reply_markup: { force_reply: true } });
    return true;
  }

  const claim = await claimPendingRow(sb, "telegram_pending_tools", pending.id);
  if (claim === "already") return true;
  if (claim === "error") {
    await ctx.reply("معلش، حصلت مشكلة — جرب تاني.");
    return true;
  }
  const port = supabaseRequestAnswerPort(sb);
  const reply = isAlt
    ? await execErrandUnavailable(userId, errandId, alt ?? null, port)
    : await execErrandDone(userId, {
      id: errandId,
      paidFrom: pending.input.paid_from === "house" ? "house" : "own",
      amount: amount!,
      item: String(pending.input.item ?? "الطلب").slice(0, 80),
      qty: Number(pending.input.qty ?? 1) || 1,
    }, port);
  if (isErrandFailure(reply)) {
    // فشل: الصف يرجع pending (زي باقي الأدوات) والزراير ترجع للمنفّذ.
    await sb.from("telegram_pending_tools").update({ status: "pending" }).eq("id", pending.id);
    await ctx.reply(reply, retryKeys);
    return true;
  }
  await ctx.reply(reply);
  return true;
}

bot.on("message:text", async (ctx) => {
  if (ctx.message.text.startsWith("/")) return; // أوامر متسجلة فوق بتتعامل لوحدها
  const sb = createClient(SUPABASE_URL, SERVICE_ROLE_KEY);
  const userId = await resolveUserId(sb, ctx.chat.id);
  if (!userId) {
    if (isFamilyInviteCode(ctx.message.text)) {
      await ctx.reply(FAMILY_CODE_REPLY);
    } else if (looksLikeLinkCode(ctx.message.text)) {
      await redeemLinkCode(ctx, sb, normalizeBindingCode(ctx.message.text)!);
    } else {
      await ctx.reply("أهلاً! لو عندك كود ربط من تطبيق زاد ابعته كده: /start الكود");
    }
    return;
  }
  await maybeAskCountry(sb, ctx.chat.id, userId);

  if (await handlePendingErrandAmount(ctx, sb, userId, ctx.message.text)) return;
  if (await courseText(courseDeps(ctx, sb, userId), ctx.message.text, ctx.message.reply_to_message?.message_id)) return;

  // تأكيد/رفض بالنص — العميل يقدر يرد "أيوه"/"لا" بدل الضغط على الزر (نفس اللي
  // بيعمله التطبيق). بنقرا أحدث pending write/tool لسه pending بتاعه، ولو رده
  // موافق/رافض ننفذ نفس منطق الـ callback بالظبط عبر handleSpendCallbackText /
  // handleToolCallbackText تحت (idempotent: claim بـ status).
  //
  // ٢٠٢٦-٠٩-٢٥: الـregex القديم كان بـ`\b` فمكانش بيشوف أي رد عربي خالص (parseYesNoReply
  // في telegram.ts فيها السبب بالتفصيل)، وكان بيدوّر على المصروف المكتوب والأداة بس — لا
  // تذكير الجرعة ولا اقتراح الإشعار البنكي. دلوقتي الاتنين بيتقفلوا بالكلام كمان.
  // «لا قبضت يوم ٢٦» تصحيح لبداية الدورة مش رفض ولا قبول لكارت: بتروح للوكيل مع تلميح (replyIntentHint).
  const yesNo = parsePaydayCorrectionDay(ctx.message.text) !== null ? null : parseYesNoReply(ctx.message.text);
  // «لا قبضت يوم ٢٦» مع سجل فلوس معلّق: الأول السجل يتلغي («لا» عادية)، وبعدها التصحيح بيكمّل للوكيل
  // بمساره وتأكيده العادي، وكله في رد واحد (negatedPayday.ts). مفيش موافقة على السجل أبداً.
  const noop = { reply: async () => undefined };
  const negPayday = await cancelThenPlanCorrection(ctx.message.text, [
    () => handleSpendCallbackText(noop, sb, userId, false),
    () => handleToolCallbackText(noop, sb, userId, false),
  ]);
  if (yesNo) {
    const isAffirm = yesNo === "yes";
    if (await handleSpendCallbackText(ctx, sb, userId, isAffirm)) return;
    if (await handleToolCallbackText(ctx, sb, userId, isAffirm)) return;
  }
  const doseReply = parseDoseReply(ctx.message.text);
  if (yesNo || doseReply) {
    const [doses, proposal] = await Promise.all([openDoseMoments(sb, userId), yesNo ? openProposal(sb, userId) : null]);
    const dose = doses[0];
    // «لا» لوحدها ممكن تبقى على الجرعة أو على الإشعار البنكي — بتروح للي اتبعت آخر.
    // «أخدته» / «مخدتش» عن الدوا بس، مهما كان فيه اقتراح.
    const toDose = dose && (doseReply || !proposal || dose.sentAt >= proposal.createdAt);
    if (toDose && doses.length > 1) {
      // تذكيرين مفتوحين لشخصين مختلفين: «أخدته» لوحدها ماتقولش مين — بالأزرار، مايتخمّنش.
      await ctx.reply("تقصد جرعة مين؟ دوس على زرار صاحبها.");
      for (const d of doses) {
        await sendTelegramMessage(ctx.chat.id, `${d.person ? `دوا ${d.person}` : "دواك"}: ${d.names}`, doseKeyboard(d.id));
      }
      return;
    }
    if (toDose) {
      const action = doseReply ?? (yesNo === "yes" ? "taken" : "skipped");
      await ctx.reply(await settleDose(sb, userId, dose.id, action));
      return;
    }
    if (proposal && yesNo) {
      if (yesNo === "no") {
        await resolveProposalAndReply(ctx, sb, ctx.chat.id, userId, proposal.id, "reject");
      } else if (proposal.status === "awaiting_confirmation") {
        await resolveProposalAndReply(ctx, sb, ctx.chat.id, userId, proposal.id, "confirm");
      } else {
        // «أيوه» على حركة مش معروف اتجاهها ماتكفيش — مانخمنش مصروف ولا دخل.
        await sendTelegramMessage(ctx.chat.id, "تمام — بس دي مصروف ولا دخل ولا تحويل؟",
          transactionProposalKeyboard(proposal.id, "needs_classification"));
      }
      return;
    }
    // مفيش حاجة معلّقة → كمّل كرسالة عادية للوكيل
  }

  // سؤال المخزون بالكلام (طلب المالك ٧/١١): «لسه زي ما هي»، «باقي حبة»، «الرز خلص والزيت نصه» — بنفس طريق الزرار.
  // مفيش فهم أكيد = الرسالة بتكمّل للعقل زي الأول.
  if (await answerCheckinsByText(ctx, sb, userId, ctx.message.text)) return;

  await ctx.replyWithChatAction("typing").catch(() => {});

  // المرحلة ٢-د — نداء واحد بكل الأدوات، بدل تلات مرات تصنيف نية منفصلة. الأدوات
  // المباشرة (مخزون/صيدلية/تسوق/بلد وعملة) بتكون اتنفذت خلاص لما الرد ده يوصل؛ أدوات
  // الفلوس بترجع كاقتراح لسه ماحصلش، وبيتحوّل لنفس زر التأكيد الموجود من الأول.
  // رسالة محوّلة = كلام حد تاني (رسالة بنك، عرض…): أي كتابة فلوس منها بكارت تأكيد.
  const turnReply = await agentTurnReply(
    sb,
    userId,
    ctx.chat.id,
    ctx.message.text,
    true,
    !!ctx.message.forward_origin,
    false,
    true,
    `telegram:${ctx.chat.id}:${ctx.message.message_id}`,
    repliedTextOf(ctx.message),
  );
  const errorReason = turnReply.errorReason;
  // لو الوكيل ماردش (مفيش سطور) الإلغاء بيتقال مع رسالة الـholding تحت، مش لوحده.
  if (negPayday?.cancelled && turnReply.lines.length > 0) turnReply.lines = withCancelNote(turnReply.lines, true);

  if (turnReply.lines.length > 0) {
    const body = clampForTelegram(turnReply.lines.join("\n\n") + (turnReply.note ?? ""));
    if (turnReply.needsAdCredit) {
      await ctx.reply(body, { reply_markup: toGrammyKeyboard(adCreditKeyboard(SUPABASE_URL)) });
    } else if (turnReply.pendingId || turnReply.toolPendingId) {
      await ctx.reply(body, { reply_markup: toGrammyKeyboard(turnKeyboard(turnReply)) });
    }
    if (turnReply.pendingId || turnReply.toolPendingId) {
      for (const f of turnReply.followUps ?? []) await ctx.reply(f.text, { reply_markup: toGrammyKeyboard(f.keyboard) });
    } else if (!turnReply.needsAdCredit) {
      const amz = amazonLinkButtons(body, (u) => amazonOpenUrl(SUPABASE_URL, u));
      const sh = sheinLinkButtons(amz.text, turnReply.sheinLinks, (u) => sheinOpenUrl(SUPABASE_URL, u));
      const shop = { text: sh.text, rows: [...(turnReply.undo ?? []), ...(turnReply.appCommands ?? []), ...amz.rows, ...sh.rows] };
      await ctx.reply(shop.text, shop.rows.length ? { reply_markup: toGrammyKeyboard(shop.rows) } : undefined);
      // رد فيه إحساس (تشجيع، قلق، عتاب خفيف) ⇒ بصوت زاد كمان (voiceReply.ts)، بعد النص وفي الخلفية.
      runInBackground(maybeVoiceReply(sb, userId, ctx.chat.id, turnReply.lines.join("\n\n"), false));
      for (const f of turnReply.followUps ?? []) await ctx.reply(f.text, { reply_markup: toGrammyKeyboard(f.keyboard) });
    }
    return;
  }

  // العقل مش متاح (نت/موديل/مهلة): مفيش عقل تاني يخمّن بتعليمات تانية (كان بيرد من بيانات
  // قديمة وبرده ماكانش بيتحفظ، ٢٠٢٦-١٠-٠١). الرسالة بتدخل طابور، والرد الحقيقي بيوصل أول ما
  // العقل يرجع (job=retry_failed كل دقيقتين).
  if (errorReason) {
    console.error("agent turn failed, queued for retry:", errorReason);
    logAgentFallback(sb, userId, "text", errorReason);
  }
  const { error: queueErr } = await sb.from("zad_brain_queue").insert({
    user_id: userId, trigger: TELEGRAM_RETRY_TRIGGER,
    user_message: JSON.stringify({ chat_id: ctx.chat.id, text: ctx.message.text, replied_to: repliedTextOf(ctx.message) }),
    last_error: (errorReason ?? "").slice(0, 300),
  });
  const holding0 = queueErr
    ? "معلش، مش قادر أرد دلوقتي ومقدرتش أحفظ رسالتك — ابعتها تاني كمان شوية"
    : "معلش، مش قادر أرد دلوقتي. رسالتك محفوظة، وهرد عليك هنا أول ما أرجع — مش محتاج تبعتها تاني.";
  const holding = negPayday?.cancelled ? `${PENDING_CANCELLED_NOTE}\n${holding0}` : holding0;
  await ctx.reply(holding);
  await recordChatTurn(sb, userId, "assistant", holding);
});

// رسالة صوتية — نفس فكرة رسالة الكتابة العادية، بس بعد تفريغ الصوت لنص عبر
// zad-core-intelligence's voice_agent (Whisper + استخراج نية بخطوة واحدة). أي صرف/دخل
// برضه بيعدي على نفس تأكيد الكتابة العادية (telegram_pending_writes + زر تأكيد) — مفيش
// كتابة مباشرة في zad_transactions من صوت متسمعش صح، نفس قاعدة الأمان بتاعة النص.
// إضافة مخزون بس هي اللي بتتكتب مباشرة (نفس فلسفة مسح الكاميرا في التطبيق: مخزون خطره
// أقل بكتير من فلوس حقيقية في الدفتر).
// «شارك موقعك»: the shops near this person (zad-brain's shopPlan.ts, find_nearby_stores). Kept as the app keeps it: three
// decimals, about 110 m. The database clears it for a child's account.
bot.on("message:location", async (ctx) => {
  const sb = createClient(SUPABASE_URL, SERVICE_ROLE_KEY);
  const userId = await resolveUserId(sb, ctx.chat.id);
  if (!userId) {
    await ctx.reply("أهلاً! لو عندك كود ربط من تطبيق زاد ابعته كده: /start الكود");
    return;
  }
  const { data, error } = await sb.from("zad_users")
    .update({ ...coarsePoint(ctx.message.location), last_location_at: new Date().toISOString() })
    .eq("id", userId).select("last_lat").maybeSingle();
  if (error) console.error("location not saved:", error.message);
  const reply = error ? PLACE_FAILED : data?.last_lat == null ? PLACE_OF_CHILD : PLACE_SAVED;
  await ctx.reply(reply);
  await recordConversation(sb, userId, [
    { role: "user", text: "[بعت مكانه على تليجرام]" },
    { role: "assistant", text: reply },
  ]);
});

bot.on("message:voice", async (ctx) => {
  const sb = createClient(SUPABASE_URL, SERVICE_ROLE_KEY);
  const userId = await resolveUserId(sb, ctx.chat.id);
  if (!userId) {
    await ctx.reply("أهلاً! لو عندك كود ربط من تطبيق زاد ابعته كده: /start الكود");
    return;
  }
  // البوابة المدفوعة — قبل التنزيل عن قصد: مستخدم مقفول ميصحش نصرف عليه
  // تنزيل ملف ولا نداء موديل. النص بتاعه لسه شغال مجاناً، فهو مش مقطوع.
  const gate = await mediaGate(sb, userId, "voice");
  if (!gate.allowed) {
    await ctx.reply(gate.reply!);
    return;
  }
  const refundVoice = async () => {
    if (gate.charged) await sb.rpc("zad_entitlement_refund", { p_user: userId, p_kind: "voice" });
  };

  await ctx.replyWithChatAction("typing").catch(() => {});

  const bytes = await downloadTelegramFileBytes(ctx.message.voice.file_id);
  if (!bytes) {
    await refundVoice();
    await ctx.reply("معلش، مقدرتش أنزّل الرسالة الصوتية — جرب تاني.");
    return;
  }

  const result = await callCoreIntelligence<VoiceAgentResult>("voice_agent", {
    audio_base64: arrayBufferToBase64(bytes),
    mime_type: ctx.message.voice.mime_type || "audio/ogg",
  });
  if (!result || !result.transcript) {
    await refundVoice();
    await ctx.reply("معلش، مسمعتش كلام واضح في الرسالة الصوتية — جرب تاني.");
    return;
  }
  const heard = `"${isolate(sanitizeName(result.transcript))}"\n\n`;

  // كان هنا dispatch يدوي على `result.action` — ٧ أفعال بس (مصروف/دخل/مخزون/دوا/
  // ميزانية/جرعة/دردشة)، بينما نفس الجملة مكتوبة كانت بتوصل لـ٣٦ أداة. الفرق مكانش
  // في الأمان، كان في إن الصوت اتبنى قبل لفة الوكيل ومحدش رجع وصّله بيها: فويس نوت
  // بتقول "اشترك نتفليكس ١٠٠ في الشهر" مكانش ليها أي طريق تتسجل كاشتراك.
  //
  // التفريغ هو الحاجة الوحيدة اللي محتاجينها من voice_agent دلوقتي. النص الناتج بيدخل
  // نفس agentTurnReply اللي الكتابة بتدخله — نفس الأدوات، نفس التحقق، نفس سجل التدقيق،
  // ونفس زر التأكيد على الفلوس. مفيش مسار كتابة تاني اتفتح هنا.
  const turnReply = await agentTurnReply(
    sb,
    userId,
    ctx.chat.id,
    result.transcript,
    true,
    !!ctx.message.forward_origin,
    true,
    true,
    `telegram:${ctx.chat.id}:${ctx.message.message_id}`,
    repliedTextOf(ctx.message),
  );

  if (turnReply.lines.length > 0) {
    const body = clampForTelegram(heard + turnReply.lines.join("\n\n") + (turnReply.note ?? ""));
    if (turnReply.needsAdCredit) {
      await ctx.reply(body, { reply_markup: toGrammyKeyboard(adCreditKeyboard(SUPABASE_URL)) });
    } else if (turnReply.pendingId || turnReply.toolPendingId) {
      await ctx.reply(body, { reply_markup: toGrammyKeyboard(turnKeyboard(turnReply)) });
    }
    if (turnReply.pendingId || turnReply.toolPendingId) {
      for (const f of turnReply.followUps ?? []) await ctx.reply(f.text, { reply_markup: toGrammyKeyboard(f.keyboard) });
    } else if (!turnReply.needsAdCredit) {
      const amz = amazonLinkButtons(body, (u) => amazonOpenUrl(SUPABASE_URL, u));
      const sh = sheinLinkButtons(amz.text, turnReply.sheinLinks, (u) => sheinOpenUrl(SUPABASE_URL, u));
      const shop = { text: sh.text, rows: [...(turnReply.undo ?? []), ...(turnReply.appCommands ?? []), ...amz.rows, ...sh.rows] };
      await ctx.reply(shop.text, shop.rows.length ? { reply_markup: toGrammyKeyboard(shop.rows) } : undefined);
      // بعت فويس ⇒ الرد يتقال بصوت زاد كمان (voiceReply.ts)، بعد النص وفي الخلفية.
      runInBackground(maybeVoiceReply(sb, userId, ctx.chat.id, turnReply.lines.join("\n\n"), true));
      for (const f of turnReply.followUps ?? []) await ctx.reply(f.text, { reply_markup: toGrammyKeyboard(f.keyboard) });
    }
    return;
  }

  // اللفة نفسها وقعت. الرسالة الصوتية دايماً بتبقى طلب — الصمت أو "تمام" هنا بيخلي
  // العميل يفتكر إن اللي قاله اتسجل، وهو ماتسجلش.
  if (turnReply.errorReason) {
    console.error("voice agent turn failed:", turnReply.errorReason);
    logAgentFallback(sb, userId, "voice", turnReply.errorReason);
  }
  await ctx.reply(clampForTelegram(
    heard + `${userFacingFailure(turnReply.errorReason ?? "")}. اللي قلته **ماتسجّلش** — جرب تبعته تاني كمان شوية.`,
  ));
  await recordChatTurn(sb, userId, "assistant", "ماقدرتش أنفّذ الرسالة الصوتية دي وقتها، ومااتسجلش منها حاجة.");
});

// صورة (فاتورة أو صنف) — نفس مبدأ التسجيل الصوتي: الأصناف بتتضاف للمخزون مباشرة (زي
// مسح الكاميرا في التطبيق)، أي مبلغ إجمالي مقروء من الفاتورة بيعدي على نفس تأكيد
// الكتابة العادية قبل ما يتسجل في zad_transactions.
// محادثة واحدة لكل اللي حصل (_shared/conversationLog.ts): الصورة والزرار وردود زاد عليهم بيتكتبوا في
// zad_chat_turns، عشان «الدوا بعتهولك» بعد صورة دوا مايتردش عليها بـ«ورّيني بعت إيه؟» (١٥/١٠).
// طبقة قبل الهاندلر الأصلي: بتلقط ctx.reply وبتكتب بعد ما يخلص، من غير ما تلمس منطقه.
// deno-lint-ignore no-explicit-any
function captureReplies(ctx: any): string[] {
  const said: string[] = [];
  const original = ctx.reply.bind(ctx);
  // deno-lint-ignore no-explicit-any
  ctx.reply = (text: string, ...rest: any[]) => {
    if (typeof text === "string") said.push(text);
    return original(text, ...rest);
  };
  return said;
}

bot.on(["message:video", "message:video_note", "message:audio", "message:contact"], async (ctx) => {
  const reply = unsupportedKindReply(ctx.message);
  if (!reply) return;
  const sb = createClient(SUPABASE_URL, SERVICE_ROLE_KEY);
  const userId = await resolveUserId(sb, ctx.chat.id);
  await ctx.reply(userId ? reply : "أهلاً! لو عندك كود ربط من تطبيق زاد ابعته كده: /start الكود");
});

bot.on(["message:photo", "message:document"], async (ctx, next) => {
  if (!pictureOf(ctx.message)) {
    await next();
    return;
  }
  const said = captureReplies(ctx);
  await next();
  const sb = createClient(SUPABASE_URL, SERVICE_ROLE_KEY);
  const userId = await resolveUserId(sb, ctx.chat.id).catch(() => null);
  if (!userId) return;
  const caption = ctx.message.caption?.trim();
  await recordConversation(sb, userId, [
    { role: "user", text: `[بعت صورة على تليجرام${caption ? `: «${caption.slice(0, 200)}»` : ""}]` },
    { role: "assistant", text: said.join("\n\n") },
  ]);
});

bot.on("callback_query:data", async (ctx, next) => {
  const said = captureReplies(ctx);
  await next();
  if (said.length === 0) return;
  const sb = createClient(SUPABASE_URL, SERVICE_ROLE_KEY);
  const chatId = ctx.chat?.id;
  const userId = chatId ? await resolveUserId(sb, chatId).catch(() => null) : null;
  if (!userId) return;
  const data = ctx.callbackQuery.data;
  const label = (ctx.callbackQuery.message?.reply_markup?.inline_keyboard ?? []).flat()
    // deno-lint-ignore no-explicit-any
    .find((b: any) => b.callback_data === data)?.text;
  await recordConversation(sb, userId, [
    { role: "user", text: `[داس على زرار${label ? ` «${label}»` : ""}]` },
    { role: "assistant", text: said.join("\n\n") },
  ]);
});

/** Zad's public flyer bucket (migration 20261103200000) — the only pictures a deal may carry. */
const FLYER_PREFIX = `${SUPABASE_URL}/storage/v1/object/public/zad-flyers/`;

/**
 * نشرة محل من شات الأدمن (طلب المالك ٣/١١ بدل الإيميل في ٤.١٣): الصورة بتتحفظ في zad-flyers، وجيميناي بيقرا عروضها،
 * وكل عرض بيدخل zad_deals بـ`flyer` ورابط الصورة — فتحية الصبح بتبعت النشرة نفسها للي محتاج الصنف. شات الأدمن بس:
 * عميل بيبعت صورة = فاتورة زي ما هي، ومحدش غير المالك يقدر يدخّل عروض.
 */
async function handleFlyerPhoto(
  ctx: Context & { message: { photo?: Array<{ file_id: string }>; document?: { file_id?: string; mime_type?: string | null; file_size?: number | null }; caption?: string } },
  pic: IncomingPicture | null = pictureOf(ctx.message),
): Promise<void> {
  if (!pic) return;
  const parsed = parseFlyerCaption(ctx.message.caption);
  if (!parsed) {
    await ctx.reply(FLYER_HOW_TO);
    return;
  }
  const sb = createClient(SUPABASE_URL, SERVICE_ROLE_KEY);
  const { data: rows, error: rowsErr } = await sb.from("zad_deal_seed_stores").select("country,store,currency").eq("active", true);
  if (rowsErr) console.error("[flyer] seed stores failed:", rowsErr.message);
  const target = pickFlyerStore((rows ?? []) as FlyerStoreRow[], parsed);
  if ("error" in target) {
    await ctx.reply(target.error === "ambiguous"
      ? `«${parsed.store}» موجود في أكتر من بلد — اكتب البلد كمان، زي: «${parsed.store} السعودية».`
      : `مش عارف «${parsed.store}» في أي بلد — اكتب البلد كمان، زي: «${parsed.store} مصر».`);
    return;
  }
  await ctx.replyWithChatAction("typing").catch(() => {});
  const bytes = await downloadTelegramFileBytes(pic.fileId);
  if (!bytes) {
    await ctx.reply("معلش، مقدرتش أنزّل الصورة — جرب تاني.");
    return;
  }
  const ext = pic.mime === "image/png" ? "png" : pic.mime === "image/webp" ? "webp" : "jpg";
  const path = `${target.country}/${new Date().toISOString().slice(0, 10)}/${crypto.randomUUID()}.${ext}`;
  const { error: upErr } = await sb.storage.from("zad-flyers").upload(path, new Uint8Array(bytes), { contentType: pic.mime });
  if (upErr) {
    console.error("[flyer] upload failed:", upErr.message);
    await ctx.reply(FLYER_SAVE_FAILED);
    return;
  }
  const imageUrl = `${FLYER_PREFIX}${path}`;
  const reply = await callCoreIntelligence<{ ok?: boolean; deals?: Array<{ item_name: string; price: number; price_before: number | null; valid_until: string | null }> }>(
    "store_deals_flyer", { store: target.store, country: target.country, currency: target.currency, image_url: imageUrl, caption: ctx.message.caption ?? "" },
  );
  const deals = reply?.ok && Array.isArray(reply.deals) ? reply.deals : [];
  let put = 0;
  let refused = 0;
  const items: string[] = [];
  let until: string | null = null;
  for (const deal of deals) {
    const { data, error } = await sb.rpc("zad_deal_put", { p: flyerDealPayload(target, deal, imageUrl) });
    if (!error && (data as { ok?: boolean } | null)?.ok) {
      put++;
      items.push(`${deal.item_name} بـ${deal.price}${deal.price_before ? ` بدل ${deal.price_before}` : ""}`);
      if (deal.valid_until && (!until || deal.valid_until.slice(0, 10) > until)) until = deal.valid_until.slice(0, 10);
    } else {
      refused++;
      if (error) console.error("[flyer] deal put failed:", error.message);
    }
  }
  if (put === 0) {
    const { error: rmErr } = await sb.storage.from("zad-flyers").remove([path]);
    if (rmErr) console.error("[flyer] cleanup failed:", rmErr.message);
  }
  console.log(`[flyer] ${target.country} «${target.store}» read=${deals.length} put=${put} refused=${refused}`);
  await ctx.reply(flyerReply(target.store, { read: !!reply?.ok, put, refused, items, until }));
}

bot.on(["message:photo", "message:document"], async (ctx) => {
  const pic = pictureOf(ctx.message);
  const sb = createClient(SUPABASE_URL, SERVICE_ROLE_KEY);
  const userId = await resolveUserId(sb, ctx.chat.id);
  if (!pic) {
    const reply = unsupportedKindReply(ctx.message);
    if (!reply) return;
    await ctx.reply(userId ? reply : "أهلاً! لو عندك كود ربط من تطبيق زاد ابعته كده: /start الكود");
    return;
  }
  if (isFlyerPhoto(ctx.chat.id, adminChatId(Deno.env.get("ZAD_ADMIN_CHAT_ID")), !!userId, ctx.message.caption)) {
    await handleFlyerPhoto(ctx, pic);
    return;
  }
  if (!userId) {
    await ctx.reply("أهلاً! لو عندك كود ربط من تطبيق زاد ابعته كده: /start الكود");
    return;
  }
  // البوابة المدفوعة — قبل التنزيل عن قصد: مستخدم مقفول ميصحش نصرف عليه
  // تنزيل ملف ولا نداء موديل. النص بتاعه لسه شغال مجاناً، فهو مش مقطوع.
  const gate = await mediaGate(sb, userId, "scan");
  if (!gate.allowed) {
    await ctx.reply(gate.reply!);
    return;
  }
  // صورة مااتقرتش مابتتحسبش على العميل.
  const refund = async () => {
    if (gate.charged) await sb.rpc("zad_entitlement_refund", { p_user: userId, p_kind: "scan" });
    if (gate.freePhoto) await sb.rpc("zad_free_photo_refund", { p_user: userId });
  };

  await ctx.replyWithChatAction("typing").catch(() => {});

  const bytes = await downloadTelegramFileBytes(pic.fileId);
  if (!bytes) {
    await refund();
    await ctx.reply("معلش، مقدرتش أنزّل الصورة — جرب تاني.");
    return;
  }

  const result = await callCoreIntelligence<AnalyzeReceiptResult>("analyze_receipt", {
    image_base64: arrayBufferToBase64(bytes),
    mime_type: pic.mime,
  });
  if (!result) {
    // المزوّد واقع أو حصته خلصت — مش مشكلة الصورة.
    await refund();
    await ctx.reply(VISION_UNAVAILABLE_MESSAGE);
    return;
  }
  if (result.items.length === 0 && (!result.total || result.total <= 0)) {
    await refund();
    await ctx.reply("معلش، مقدرتش أقرا حاجة واضحة في الصورة دي — جرب صورة أوضح.");
    return;
  }

  // كارت ميزانية/رصيد (سكرين شوت راتب أو رصيد حساب، مش فاتورة مقاضي فعلية): مفيش أصناف
  // نحقنها، ومفيش مصروف نسجله — كتابة monthly_limit من رقم OCR بدون تأكيد صريح خطر (رقم
  // غلط بيكسر كل حسابات الميزانية). أقصى حاجة آمنة: نعرض الرقم اللي اتقرا ونوجّه المستخدم
  // يأكده بجملة عادية في الشات، اللي عنده مسار تأكيد فعلي بالفعل (voice_agent/chat actions).
  // وين تروح الصورة: كلام العميل في الكابشن الأول، وبعده نوع القارئ (photoRoute.ts).
  const route = routePhoto(result.receiptType, ctx.message.caption);

  if (route === "budget_card") {
    // مفيش مسار كتابة لـ monthly_limit من الشات/الصوت حالياً (check_budget قراءة بس) —
    // مينفعش نعد المستخدم بأمر نصي بيسجلها، فبس نوضح إنها مش فاتورة ونوجهه للتطبيق.
    const amountHint = result.total > 0
      ? `قريت رقم ${result.total} في الصورة دي، بس شكلها كارت رصيد أو راتب مش فاتورة مقاضي — مقريتش منها أصناف. لو عايز تحدد ميزانيتك، ده من تطبيق زاد.`
      : "الصورة دي شكلها كارت رصيد أو راتب مش فاتورة، فمقريتش منها أصناف.";
    await ctx.reply(amountHint);
    return;
  }

  // OCR only supplies fields. Nothing is written before the customer picks a button (owner's
  // decision 2026-10-19, ZAD_PLAN ٣.٦ ج): the money and the lines are held together in
  // telegram_pending_writes, and «سجّل الكل» / «المخزن بس» send them as one purchase
  // (zad_record_purchase_service). Before, the pantry filled at once and a «لأ» left half a
  // purchase behind.
  const currencyOf = async () =>
    (await sb.from("zad_users").select("currency").eq("id", userId).maybeSingle()).data?.currency ?? "غير معروف";
  const wallet = receiptWallet(result.paymentMethod);
  const readItems = result.items;
  const total = result.total > 0 ? Math.round(result.total * 100) / 100 : null;

  async function holdPurchase(input: {
    title: string; category: string; sourceType: string; lines: PurchaseLine[]; merchant: string | null; before?: string;
  }): Promise<boolean> {
    const { data: pending, error } = await sb.from("telegram_pending_writes").insert({
      user_id: userId, chat_id: ctx.chat.id, txn_kind: "expense", amount: total,
      title: input.title, category: input.category, confidence: 0.75, wallet,
      merchant_name: input.merchant, source_type: input.sourceType,
      purchase_lines: input.lines.length > 0 ? input.lines : null,
    }).select("id").single();
    if (error || !pending) {
      console.error("photo purchase pending insert failed:", error?.message);
      return false;
    }
    const preview = [receiptItemsText(readItems, total, await currencyOf()), purchasePreview(input.lines)].filter((s) => s).join("\n\n");
    const pendingId = (pending as { id: string }).id;
    // فاتورة كارت ليها إشعار بنك (متسجل أو لسه مستني) = نفس الدفعة: نسأل نربطها بدل ما تتخصم مرتين (P2.10b).
    const match = total ? await findBankMatch(sb, userId as string, total, wallet) : null;
    if (total && match) {
      await ctx.reply(
        [input.before, preview, linkQuestion(match, money(match.amount, await currencyOf()))].filter((s) => s).join("\n\n"),
        { reply_markup: toGrammyKeyboard(linkKeyboard(pendingId, match)) },
      );
      return true;
    }
    const hasLines = input.lines.length > 0;
    const body = total
      ? confirmSpendMessage({ is_spend: true, kind: "expense", amount: total, title: input.title, category: input.category, confidence: 0.75 }, await currencyOf(), wallet) +
        (hasLines ? `\n\nاخصم ${money(total, await currencyOf())} من الرصيد وسجّل الفاتورة، ولا أسجّل البنود في المخزن/السجل بس من غير خصم؟` : "")
      : "مقريتش مبلغ واضح في الفاتورة — أضيف الأصناف من غير مصروف؟";
    await ctx.reply(
      [input.before, preview, body].filter((s) => s).join("\n\n"),
      { reply_markup: toGrammyKeyboard(purchaseKeyboard(pendingId, { hasAmount: total !== null, hasLines })) },
    );
    return true;
  }

  if (route === "pharmacy" && result.items.length > 0) {
    // المعروف يدخل مع الشرا، والجديد بتأكيد واحد للفاتورة كلها (قرار المالك ١٣/١١ — كانت رسالة لكل دوا):
    // دوا جديد بيفتح تذكيرات، فمايتضافش من غير ضغطة. ولمين من الكابشن («دا دوا مامتي»)، ولو مقالش
    // الأزرار بتسأل — والعقل (add_pharmacy_item) هو اللي بيقرر صيدلية مين.
    let who = captionPerson(ctx.message.caption);
    // «دوا بنتي» وعنده بنتين ⇒ نسأل، مانختارش.
    if (who?.kind === "person") {
      const members = await familyMedicineCandidates(sb, userId).catch(() => []);
      if (ambiguousPerson(normalizeForPerson(who.label) ?? who.label, members)) who = null;
    }
    const { data: meds } = await sb.from("zad_pharmacy_items").select("name,for_person").eq("user_id", userId);
    // «موجود» = موجود عند نفس الشخص: نفس الدوا لماما مش معناه إنه عند بابا.
    const owned = medicinesOfPerson(
      (meds ?? []) as Array<{ name: string | null; for_person: string | null }>,
      who === null ? null : who.kind === "self" ? "أنا" : who.label,
    );
    const { known, fresh } = splitPhotoMedicines(result.items, owned.map((m) => m.name ?? ""));
    let replied = false;
    let medFailed = false;
    if (fresh.length > 0) {
      const batchId = crypto.randomUUID();
      const { error: medErr } = await sb.from("telegram_pending_pharmacy").insert(fresh.map((med) => ({
        user_id: userId, chat_id: ctx.chat.id, name: med.name, unit: med.unit, quantity: med.quantity,
        category: "عام", daily_dose_count: 1, dose_times: null, batch_id: batchId,
        for_person: who?.kind === "person" ? who.label : null,
      })));
      if (medErr) {
        console.error("photo pharmacy pending insert failed:", medErr.message);
        medFailed = true;
      } else {
        const options = who === null ? await medicineWhoOptions(sb, userId).catch(() => []) : [];
        await ctx.reply(batchMedicineMessage(fresh, who, known.length), {
          reply_markup: toGrammyKeyboard(batchMedicineKeyboard(batchId, who, options)),
        });
        replied = true;
      }
    }
    const lines = purchaseLinesFromPhoto(known.map((m) => ({ ...m, category: "عام" })), "pharmacy");
    if (total || lines.length > 0) {
      const held = await holdPurchase({
        title: (result.storeName || "فاتورة صيدلية").slice(0, 80), category: "الرعاية الصحية",
        sourceType: "receipt", lines, merchant: result.storeName?.trim() ? result.storeName.trim().slice(0, 80) : null,
      });
      if (held) return;
    }
    if (!replied) {
      if (medFailed) {
        await refund();
        await ctx.reply("حصلت مشكلة، جرب تاني.");
      } else {
        await ctx.reply("معلش، ملقتش أصناف واضحة في الصورة دي.");
      }
    }
    return;
  }

  // أصناف المخزون من فاتورة بقالة بس — أكل مطعم أو بنزين أو خدمة مش حاجة في البيت. أسعار البون
  // للجمهور («اتشاف هنا») بتتبلّغ من الدالة لسطور المخزن، مع الشرا.
  const lines = purchaseLinesFromPhoto(route === "grocery" ? result.items : [], "pantry");
  if (total || lines.length > 0) {
    const held = await holdPurchase({
      title: (result.storeName || "فاتورة").slice(0, 80), category: (result.category || "أخرى").slice(0, 40),
      // المصروف بيتسجل إنه من فاتورة وباسم المحل (20261011170000) — زي فاتورة التطبيق.
      sourceType: "receipt", lines, merchant: result.storeName?.trim() ? result.storeName.trim().slice(0, 80) : null,
    });
    if (held) return;
  }

  await ctx.reply("معلش، ملقتش أصناف ولا مبلغ واضح في الصورة دي.");
});

/**
 * مقابل البنك لفاتورة (P2.10b، E22): القرار في السيرفر (zad_receipt_bank_candidates_service، نفس RPC التطبيق)،
 * فاتورة الكاش وتحويل إنستاباي داخلين. أي فشل = مفيش مقابل.
 */
async function findBankMatch(sb: SupabaseClient, userId: string, total: number, wallet: string | null): Promise<BankMatch | null> {
  try {
    const { data, error } = await sb.rpc("zad_receipt_bank_candidates_service", {
      p_user: userId, p_total: total, p_spent_at: new Date().toISOString(), p_paid_with: wallet,
    });
    if (error) throw new Error(error.message);
    return pickLinkCandidate(parseBankCandidates(data));
  } catch (e) {
    console.error("bank match lookup failed:", e instanceof Error ? e.message : String(e));
    return null;
  }
}

/**
 * «سجّل الكل» / «المخزن بس» على صف محجوز: نفس بروتوكول تأكيد المصروف (claim بـstatus، ولو فشل
 * يرجع pending)، والكتابة كلها في zad_record_purchase_service. مفتاح الشرا = id الصف، فداسة مرتين
 * أو إعادة بعد فشل ملتبس بترجع نفس الرد. مصروف بنفس المبلغ من دقايق (غالباً صف البنك لنفس الدفعة)
 * = دمج، زي شيت الفاتورة في التطبيق: مصروف واحد، والأصناف بتدخل.
 */
async function recordPendingPurchase(
  ctx: { reply: (t: string) => Promise<unknown> },
  sb: SupabaseClient,
  userId: string,
  row: PendingPurchase & { status: string; expires_at: string },
  mode: PurchaseMode,
  link?: { mergeWith?: string; separate?: boolean },
): Promise<void> {
  if (row.status !== "pending") {
    await ctx.reply("الطلب ده اتعامل معاه قبل كده.");
    return;
  }
  if (new Date(row.expires_at) < new Date()) {
    await sb.from("telegram_pending_writes").update({ status: "cancelled" }).eq("id", row.id);
    await ctx.reply("الطلب ده انتهت صلاحيته — ابعت الفاتورة تاني.");
    return;
  }
  const base = purchaseFromPending(row, mode);
  const purchase = base && link?.mergeWith ? { ...base, merge_with: link.mergeWith }
    : base && link?.separate ? { ...base, allow_duplicate: true } : base;
  if (!purchase) {
    await ctx.reply(mode === "all" ? "مفيش مبلغ في الفاتورة دي أسجله." : "مفيش أصناف في الفاتورة دي أضيفها.");
    return;
  }
  const claim = await claimPendingRow(sb, "telegram_pending_writes", row.id);
  if (claim === "already") return;
  if (claim === "error") {
    await ctx.reply("حصلت مشكلة، جرب تاني.");
    return;
  }

  const send = (p: Record<string, unknown>) =>
    sb.rpc("zad_record_purchase_service", { p_user: userId, p_purchase: p });
  let { data, error } = await send(purchase);
  let result = data as Record<string, unknown> | null;
  const twin = (result?.twin as { id?: string } | undefined)?.id;
  if (!error && result?.status === "duplicate_suspected" && twin) {
    ({ data, error } = await send({ ...purchase, merge_with: twin }));
    result = data as Record<string, unknown> | null;
  }
  if (error || result?.ok !== true) {
    console.error("telegram purchase failed:", error?.message ?? String(result?.reason ?? result?.status ?? "no result"));
    await sb.from("telegram_pending_writes").update({ status: "pending" }).eq("id", row.id);
    await ctx.reply("معلش، التسجيل فشل — جرب تاني.");
    return;
  }

  const done = purchaseDoneLine(result);
  if (mode === "lines") {
    await ctx.reply(`تمام، ${done || "الأصناف اتضافت"} — من غير مصروف.`);
    return;
  }
  const { data: u } = await sb.from("zad_users").select("currency").eq("id", userId).maybeSingle();
  const cur = (u as { currency?: string } | null)?.currency ?? "غير معروف";
  const merged = result.status === "merged" ? " (على نفس عملية البنك)" : "";
  const left = row.wallet === "cash" && !merged ? await cashLeftNote(sb, userId) : "";
  await ctx.reply(
    `اتسجل: ${isolate(sanitizeName(row.title))} — ${isolate(money(Number(row.amount), cur))}${merged}${left}` +
      (done ? `\n${done}` : ""),
  );
}

// Bank notifications use one durable proposal shared with Android. The RPC locks the
// row and posts at most one transaction, so two quick taps or an app + Telegram race
// both return the same terminal result without duplicating money. Shared by the buttons
// and by a typed «أيوه/لا» (2026-09-25).
async function resolveProposalAndReply(
  ctx: { reply: (t: string) => Promise<unknown> },
  sb: SupabaseClient,
  chatId: number,
  userId: string,
  proposalId: string,
  decision: TransactionProposalDecision,
): Promise<void> {
  const { data: result, error } = await sb.rpc("zad_resolve_transaction_proposal_service", {
    p_user: userId,
    p_proposal: proposalId,
    p_decision: decision,
    p_channel: "telegram",
  });
  if (error || !result) {
    console.error("transaction proposal resolution failed:", error?.message ?? "missing result");
    await ctx.reply("معلش، مقدرتش أنفذ القرار دلوقتي. جرب تاني.");
    return;
  }
  const resolved = result as { ok?: boolean; status?: string; already_resolved?: boolean };
  if (resolved.status === "duplicate_suspected") {
    // الدالة ماقيدتش: فيه معاملة متسجلة بنفس المبلغ من ربع ساعة. نفس السؤال اللي بيظهر
    // في التطبيق، والقرار التالي (pd/ps) بيرجع لنفس الدالة.
    if (!(await sendDuplicateProposalQuestion(sb, chatId, userId, proposalId))) {
      await ctx.reply("فيه عملية متسجلة بنفس المبلغ في نفس الوقت تقريبًا. افتح التطبيق وقولي دي نفس المعاملة ولا لأ.");
    }
    return;
  }
  if (resolved.status === "merged") {
    await ctx.reply(resolved.already_resolved ? "اتحسبت مرة واحدة بالفعل." : "تمام، اعتبرتهم معاملة واحدة ومش هتتحسب مرتين.");
    return;
  }
  if (resolved.status === "needs_classification") {
    // "عملية تانية" على اقتراح اتجاهه لسه مش معروف — مايتقيدش بتخمين.
    await sendTelegramMessage(chatId, "تمام، عملية تانية. دي مصروف ولا دخل ولا تحويل؟",
      transactionProposalKeyboard(proposalId, "needs_classification"));
    return;
  }
  if (resolved.status === "expired") {
    await ctx.reply("الطلب ده انتهت صلاحيته.");
    return;
  }
  if (resolved.status === "rejected") {
    await ctx.reply(resolved.already_resolved ? "العملية دي اتقفلت من قبل من غير تسجيل. لو لسه عايز تسجلها، ابعتلي المبلغ والمكان." : "تمام، العملية اترفضت ومش هتتحسب.");
    return;
  }
  if (resolved.status === "posted") {
    await ctx.reply(resolved.already_resolved ? "العملية كانت متسجلة بالفعل، وماتكررتش." : "تمام، اتأكدت واتسجلت مرة واحدة.");
    return;
  }
  await ctx.reply("القرار موصلش لحالة نهائية. افتح التطبيق وراجع العملية.");
  return;
}

// ── تسوية تذكير الجرعة: زرار أو كلام، نفس المسار (٢٠٢٦-٠٩-١٩، ومخدتهاش ٢٠٢٦-٠٩-٢٥) ──
//
// باب واحد (ZAD_PLAN ٣.٤): الكتابة نفسها في أداة العقل answer_dose_reminder (_shared/doseDoor.ts)،
// والبوت بيعرض ردها بس. الرد بيقول صراحةً لو حاجة ماتسجلتش.
async function settleDose(_sb: SupabaseClient, userId: string, momentId: string, action: DoseAction): Promise<string> {
  const done = await agentExecute(userId, "answer_dose_reminder", { moment_id: momentId, action });
  return done.summary?.replace(/^مرفوض:\s*/, "")
    ?? "معلش، مقدرتش أسجّل ده دلوقتي — ماتسجلش، جرّب من صفحة الصيدلية في التطبيق.";
}

/**
 * آخر تذكير جرعة اتبعت للعميل من ٣ ساعات ومحدش رد عليه — عشان «أخدته» / «لا» المكتوبة
 * تتربط بيه. «محدش رد» = مفيش صف في `zad_pharmacy_doses` للخانة دي لأي دوا فيها.
 */
async function openDoseMoments(
  sb: SupabaseClient, userId: string,
): Promise<Array<{ id: string; sentAt: number; person: string; names: string }>> {
  // آخر تذكير مفتوح لكل شخص (facts.person فاضي = العميل نفسه).
  const open = new Map<string, { id: string; sentAt: number; person: string; names: string }>();
  const since = new Date(Date.now() - 3 * 60 * 60 * 1000).toISOString();
  const { data } = await sb.from("zad_voice_moments")
    .select("id,facts,sent_at,created_at")
    .eq("user_id", userId)
    .in("moment", [...DOSE_MOMENTS])
    .eq("status", "sent")
    .gte("created_at", since)
    .order("created_at", { ascending: false })
    .limit(5);
  for (const row of (data ?? []) as Array<{ id: string; facts: Record<string, unknown>; sent_at: string | null; created_at: string }>) {
    const ids = Array.isArray(row.facts?.item_ids) ? (row.facts.item_ids as unknown[]).map(String) : [];
    const scheduledAt = typeof row.facts?.scheduled_at === "string" ? row.facts.scheduled_at : null;
    if (ids.length === 0 || !scheduledAt) continue;
    const slotOf = doseSlots(row.facts, scheduledAt);
    const { data: answered } = await sb.from("zad_pharmacy_doses")
      .select("item_id,scheduled_at")
      // معرّفات الأدوية من لحظة السيرفر نفسها؛ دوا قريب جرعاته على حساب صاحبه مش حساب اللي بيرد.
      .in("item_id", ids);
    const done = new Set(((answered ?? []) as Array<{ item_id: string; scheduled_at: string | null }>)
      .filter((a) => a.scheduled_at)
      .map((a) => `${a.item_id}|${new Date(a.scheduled_at!).getTime()}`));
    // مفتوح لو أي دوا في التذكير لسه ماتجاوبش عليه في خانته.
    if (ids.some((id) => !done.has(`${id}|${new Date(slotOf(id)).getTime()}`))) {
      const person = typeof row.facts?.person === "string" ? row.facts.person : "";
      if (!open.has(person)) {
        open.set(person, {
          id: row.id, sentAt: new Date(row.sent_at ?? row.created_at).getTime(), person,
          names: String(row.facts?.item_name ?? "الدوا"),
        });
      }
    }
  }
  return [...open.values()];
}

/** آخر اقتراح معاملة بنكية لسه مستني قرار (نفس الحالات اللي الأزرار بتشتغل عليها). */
async function openProposal(sb: SupabaseClient, userId: string): Promise<{ id: string; status: string; createdAt: number } | null> {
  const { data } = await sb.from("zad_transaction_proposals")
    .select("id,status,created_at")
    .eq("user_id", userId)
    .in("status", ["awaiting_confirmation", "needs_classification"])
    .gt("expires_at", new Date().toISOString())
    .gte("created_at", new Date(Date.now() - 24 * 60 * 60 * 1000).toISOString())
    .order("created_at", { ascending: false })
    .limit(1)
    .maybeSingle();
  const row = data as { id: string; status: string; created_at: string } | null;
  return row ? { id: row.id, status: row.status, createdAt: new Date(row.created_at).getTime() } : null;
}

bot.on("callback_query:data", async (ctx) => {
  await ackCallback(ctx);
  const sb = createClient(SUPABASE_URL, SERVICE_ROLE_KEY);
  const chatId = ctx.chat?.id;
  if (!chatId) return;

  const userId = await resolveUserId(sb, chatId);
  if (!userId) {
    await ctx.reply("الحساب ده مش مربوط — افتح تطبيق زاد واعمل كود ربط.");
    return;
  }

  const data = ctx.callbackQuery.data;

  // «ارجع فيه» (F4): الداتابيز الأول والرد بعدين. الملكية بتتحقق جوه zad_agent_undo بهوية صاحب الربط.
  const undo = parseUndoCallback(data);
  if (undo) {
    const { data: result, error } = await sb.rpc("zad_agent_undo_service", { p_user: userId, p_action_id: undo.actionId });
    if (error) console.error("[undo] rpc failed:", error.message);
    const reply = undoReply(error ? null : result as { ok?: boolean; error?: string });
    const done = !error && ["already_undone", undefined].includes((result as { error?: string } | null)?.error);
    if (done) {
      // الزرار ده بس بيتشال — زراير التأكيد وباقي التراجعات بتفضل.
      const rows = (ctx.callbackQuery.message?.reply_markup?.inline_keyboard ?? [])
        .map((r) => r.filter((b) => !("callback_data" in b) || b.callback_data !== data))
        .filter((r) => r.length > 0);
      await ctx.editMessageReplyMarkup({ reply_markup: { inline_keyboard: rows } }).catch(() => {});
    }
    await ctx.reply(reply);
    return;
  }

  // طلب من العيلة: الـuserId من الشات المربوط (resolveUserId) مش من الـcallback، والقرار في execMemberHandoff.
  let errandReply = await answerErrandCallback(data, userId, supabaseRequestAnswerPort(sb));
  if (errandReply !== null) {
    const cb = parseErrandCallback(data);
    let nextRows: InlineKeyboardButton[][] = [];
    if (cb?.action === "accept" && !errandReply.startsWith("مرفوض")) {
      const { data: erRow } = await sb.from("zad_agent_handoffs").select("status,to_user_id")
        .eq("id", cb.id).eq("handoff_kind", "errand").maybeSingle();
      const r = erRow as { status?: string; to_user_id?: string } | null;
      // ضغطة تانية على «هعملها» والطلب متقبّل فعلاً: نقول إنه متقبّل مش «اتقفل».
      if (r?.to_user_id === userId && r.status === "accepted" && errandReply === ERRAND_WORDS.alreadyClosed) {
        errandReply = "قولتله إنك هتعملها.";
      }
      if (r?.to_user_id === userId && r.status === "accepted") {
        nextRows = errandKeyboard(cb.id, { status: r.status, role: "runner" }).inline_keyboard;
      }
    } else if (cb?.action === "bought" && errandReply === ERRAND_WORDS.askPaidFrom) {
      nextRows = errandPaidFromKeyboard(cb.id, true).inline_keyboard;
    } else if (
      (errandReply === ERRAND_WORDS.askAmount &&
        (cb?.action === "bought" || cb?.action === "bought_own" || cb?.action === "bought_house")) ||
      (errandReply === ERRAND_WORDS.askAlt && cb?.action === "unavailable")
    ) {
      const { data: erRow } = await sb.from("zad_agent_handoffs").select("item_name,item_qty,payload")
        .eq("id", cb.id).eq("handoff_kind", "errand").maybeSingle();
      const r = erRow as { item_name?: string | null; item_qty?: number | null; payload?: { message?: string } | null } | null;
      const item = String(r?.item_name || r?.payload?.message || "الطلب").slice(0, 80);
      const qty = Number(r?.item_qty ?? 1) || 1;
      const tool = cb.action === "unavailable" ? "errand_unavailable_alt" : "errand_done_amount";
      // نلغي أسئلة نفس الطلب بس، مش أسئلة طلبات تانية.
      await sb.from("telegram_pending_tools").update({ status: "cancelled" })
        .eq("user_id", userId).in("tool", ["errand_done_amount", "errand_unavailable_alt"]).eq("status", "pending")
        .eq("input->>errand_id", cb.id);
      const chatId = ctx.chat?.id ?? ctx.callbackQuery.message?.chat.id ?? 0;
      const { data: ins, error: insErr } = await sb.from("telegram_pending_tools").insert({
        user_id: userId,
        chat_id: chatId,
        tool,
        input: {
          errand_id: cb.id,
          paid_from: cb.action === "bought_house" ? "house" : "own",
          item,
          qty,
        },
        summary: item,
      }).select("id,input").single();
      if (insErr || !ins) {
        console.error("errand pending row insert failed:", insErr?.message);
        await ctx.reply(ERRAND_WORDS.reasonText());
        return;
      }
      await ctx.editMessageReplyMarkup({ reply_markup: { inline_keyboard: [] } }).catch(() => {});
      const prompt = await ctx.reply(`${item} — ${errandReply}`, { reply_markup: { force_reply: true } });
      // رقم رسالة السؤال: الرد عليها بيتربط بالطلب ده بالظبط (pickErrandPending).
      await sb.from("telegram_pending_tools")
        .update({ input: { ...(ins as { input: Record<string, unknown> }).input, prompt_message_id: prompt.message_id } })
        .eq("id", (ins as { id: string }).id);
      return;
    }
    const shown = errandReply;
    await ctx.editMessageText(shown, { reply_markup: nextRows.length ? toGrammyKeyboard(nextRows) : { inline_keyboard: [] } })
      .catch(() => ctx.reply(shown, nextRows.length ? { reply_markup: toGrammyKeyboard(nextRows) } : undefined));
    return;
  }

  // «دفعته» / «لسه» under a bill reminder (billPaid.ts): the press is the confirmation.
  const bill = data.startsWith("bp:") ? await pressBill(sb, userId, data, await accountDialect(sb, userId), agentConfirm) : null;
  if (bill) {
    if (bill.settled) {
      const rows = rowsAfterBillPress(ctx.callbackQuery.message?.reply_markup?.inline_keyboard ?? [], data);
      await ctx.editMessageReplyMarkup({ reply_markup: { inline_keyboard: rows } }).catch(() => {});
    }
    if (bill.reply) await ctx.reply(bill.reply);
    return;
  }

  const country = parseCountryCallback(data);
  if (country) {
    await ctx.editMessageReplyMarkup({ reply_markup: { inline_keyboard: [] } }).catch(() => {});
    // نفس اللي شاشة اختيار السوق في التطبيق بتكتبه (setMarket)، ونقرا الصف تاني قبل ما نقول «تمام».
    const { data: saved, error } = await sb.from("zad_users")
      .update({ country: country.country, currency: country.currency })
      .eq("id", userId).select("country").maybeSingle();
    const ok = !error && (saved as { country?: string } | null)?.country === country.country;
    if (!ok) console.error("country save failed:", error?.message ?? "row not read back");
    await ctx.reply(ok ? countrySavedReply(country.label) : "ماقدرتش أحفظ البلد دلوقتي — جرّب تاني بعد شوية، أو اختارها من إعدادات التطبيق.");
    return;
  }

  // ── زر الجرعة: قاعدة البيانات الأول، الشكر بعدين (٢٠٢٦-٠٩-١٩) ─────────────
  //
  // ده المسار اللي بيستبدل «اكتب أخدته وسيب الموديل يفهم». الترتيب هنا مقصود بالحرف:
  // بنقرا اللحظة من `zad_voice_moments` (مصدر الحقيقة الوحيد لأسماء الأدوية
  // ومواعيدها — مفيش أي اسم بييجي من كلام الموديل)، بننادي الـRPC الذرّية لكل دوا،
  // وبنرد على العميل **بس** لو الكتابة نجحت. أي فشل بيقول له صراحةً إنها ماتسجلتش.
  const doseCallback = parseDoseCallback(data);
  if (doseCallback) {
    await ctx.editMessageReplyMarkup({ reply_markup: { inline_keyboard: [] } }).catch(() => {});
    await ctx.reply(await settleDose(sb, userId, doseCallback.momentId, doseCallback.action));
    return;
  }

  // «رحت الموعد؟»: الكتابة في أداة العقل (الباب)، والرد بعدين.
  const wentCheck = parseAppointmentCheckCallback(data);
  if (wentCheck) {
    await ctx.editMessageReplyMarkup({ reply_markup: { inline_keyboard: [] } }).catch(() => {});
    const done = await agentExecute(userId, "confirm_appointment_attended", { moment_id: wentCheck.momentId });
    await ctx.reply(done.summary?.replace(/^مرفوض:\s*/, "") ?? "معلش، مقدرتش أسجّل ده دلوقتي — دوس «تم» من مواعيدي في التطبيق.");
    return;
  }

  // نداء طوارئ محدش أكده: التأكيد في الداتابيز الأول (الملكية من اللحظة جوه الـRPC)، والرد بعدين.
  const sosAck = parseSosAckCallback(data);
  if (sosAck) {
    await ctx.editMessageReplyMarkup({ reply_markup: { inline_keyboard: [] } }).catch(() => {});
    const { data: result, error } = await sb.rpc("zad_sos_ack_service", { p_user: userId, p_moment: sosAck.momentId });
    if (error) console.error("[sos_ack] rpc failed:", error.message);
    await ctx.reply(sosAckReply(error ? null : result as Parameters<typeof sosAckReply>[0]));
    return;
  }

  // «اقفل يومك»: اليوم بيتقفل في الداتابيز الأول، والرد بعدين. الملكية واليوم بيتحققوا جوه الـRPC.
  const closeDay = parseCloseDayCallback(data);
  if (closeDay) {
    await ctx.editMessageReplyMarkup({ reply_markup: { inline_keyboard: [] } }).catch(() => {});
    const { data: result, error } = await sb.rpc("zad_close_day_service", {
      p_user: userId, p_moment: closeDay.momentId, p_outcome: closeDay.outcome,
    });
    if (error) console.error("[close_day] rpc failed:", error.message);
    await ctx.reply(closeDayReply(closeDay.outcome, error ? null : result as Parameters<typeof closeDayReply>[1]));
    return;
  }

  // «ده المرتب؟»: الدورة بتتنقل في الداتابيز الأول (الملكية من اللحظة جوه الـRPC)، والرد بعدين.
  const salary = parseSalaryCallback(data);
  if (salary) {
    await ctx.editMessageReplyMarkup({ reply_markup: { inline_keyboard: [] } }).catch(() => {});
    const { data: result, error } = await sb.rpc("zad_salary_cycle_service", {
      p_user: userId, p_moment: salary.momentId, p_yes: salary.yes,
    });
    if (error) console.error("[salary_cycle] rpc failed:", error.message);
    await ctx.reply(salaryReply(error ? null : result as Parameters<typeof salaryReply>[0]));
    return;
  }

  // حدث حياة (ZAD_PLAN ٢.٨): «سجّله وفكّرني» / «لأ» — نفس القرار بتاع كارت التطبيق، والملكية بـuser_id.
  const lifeEvent = parseLifeEventCallback(data);
  if (lifeEvent) {
    await ctx.editMessageReplyMarkup({ reply_markup: { inline_keyboard: [] } }).catch(() => {});
    const result = await decideLifeEvent(sb, userId, lifeEvent.id, lifeEvent.yes, { source: "confirm" }, lifeEvent.force === true).catch((e) => {
      console.error("[life_event] decide failed:", (e as Error)?.message);
      return null;
    });
    if (result?.status === "conflict" && result.conflicts?.length) {
      const ask = lifeEventClashAsk(lifeEvent.id, result.conflicts);
      await ctx.reply(ask.text, { reply_markup: { inline_keyboard: ask.keyboard } });
      return;
    }
    await ctx.reply(lifeEventReply(result));
    return;
  }

  // عرض الصبح (ZAD_PLAN ٤.٢٠): «ضيفه لقايمتي» / «مش مهتم» — الملكية والكتابة جوه الـRPC، والرد بعدين.
  const deal = parseDealCallback(data);
  if (deal) {
    await ctx.editMessageReplyMarkup({ reply_markup: { inline_keyboard: [] } }).catch(() => {});
    const { data: result, error } = deal.wrong
      ? await sb.rpc("zad_deal_report_service", { p_user: userId, p_moment: deal.momentId })
      : await sb.rpc("zad_deal_answer_service", { p_user: userId, p_moment: deal.momentId, p_add: deal.add });
    if (error) console.error("[deal_answer] rpc failed:", error.message);
    await ctx.reply(dealReply(error ? null : result as Parameters<typeof dealReply>[0]));
    return;
  }

  // «اتعلمت إن» (ZAD_PLAN ٥.٢): «صح / مش صح» — الملكية والجواب الواحد جوه الـRPC، والرد بعدين.
  const learning = parseLearningCallback(data);
  if (learning) {
    await ctx.editMessageReplyMarkup({ reply_markup: { inline_keyboard: [] } }).catch(() => {});
    const { data: result, error } = await sb.rpc("zad_house_learning_answer_service", {
      p_user: userId, p_learning: learning.learningId, p_yes: learning.yes,
    });
    if (error) console.error("[house_learning] rpc failed:", error.message);
    await ctx.reply(learningReply(error ? null : result as Parameters<typeof learningReply>[0]));
    return;
  }

  // تجربة الأسبوعين (ZAD_PLAN ٥.٤): «نجرب / لأ» ثم «ثبّتها / بطّلها» — المرحلة والملكية جوه الـRPC.
  const habitTrial = parseHabitTrialCallback(data);
  if (habitTrial) {
    await ctx.editMessageReplyMarkup({ reply_markup: { inline_keyboard: [] } }).catch(() => {});
    const { data: result, error } = await sb.rpc("zad_habit_trial_answer_service", {
      p_user: userId, p_trial: habitTrial.trialId, p_yes: habitTrial.yes,
    });
    if (error) console.error("[habit_trial] rpc failed:", error.message);
    await ctx.reply(habitTrialReply(error ? null : result as Parameters<typeof habitTrialReply>[0]));
    return;
  }

  // مراجعة الذاكرة (ZAD_PLAN ٥.٣): زرار لكل ملاحظة — بيتشال لوحده بس، عشان الباقيين يفضلوا يتجاوبوا.
  const memoryCheck = parseMemoryCheckCallback(data);
  if (memoryCheck) {
    const { data: result, error } = await sb.rpc("zad_memory_check_answer_service", {
      p_user: userId, p_check: memoryCheck.checkId, p_yes: memoryCheck.yes,
    });
    if (error) console.error("[memory_check] rpc failed:", error.message);
    const rows = (ctx.callbackQuery?.message as { reply_markup?: { inline_keyboard?: InlineKeyboardButton[][] } } | undefined)
      ?.reply_markup?.inline_keyboard ?? [];
    const left = new InlineKeyboard();
    for (const row of rows) {
      if (row.some((b) => b.callback_data?.startsWith(`mc:${memoryCheck.checkId}:`))) continue;
      for (const b of row) b.url ? left.url(b.text, b.url) : left.text(b.text, b.callback_data ?? "");
      left.row();
    }
    await ctx.editMessageReplyMarkup({ reply_markup: left }).catch(() => {});
    await ctx.reply(memoryCheckReply(error ? null : result as Parameters<typeof memoryCheckReply>[0]));
    return;
  }

  // «✏️ المبلغ غلط» (٢٠٢٦-٠٩-٢٥): الاقتراح بيترفض — الرقم الغلط مايدخلش الدفتر أبداً — والعميل
  // بيتقاله يكتب المبلغ الصح، فبيعدّي على لفة الوكيل وزرار تأكيد عادي زي أي مصروف.
  const amountWrongId = parseAmountWrongCallback(data);
  if (amountWrongId) {
    await ctx.editMessageReplyMarkup({ reply_markup: { inline_keyboard: [] } }).catch(() => {});
    const { data: result, error } = await sb.rpc("zad_resolve_transaction_proposal_service", {
      p_user: userId, p_proposal: amountWrongId, p_decision: "reject", p_channel: "telegram",
    });
    const status = (result as { status?: string } | null)?.status;
    if (error || (status !== "rejected")) {
      console.error("amount-wrong reject failed:", error?.message ?? JSON.stringify(result));
      await ctx.reply(status === "posted"
        ? "العملية دي كانت اتسجلت بالفعل — عدّل المبلغ من صفحة المعاملات في التطبيق."
        : "معلش، مقدرتش أقفل الاقتراح ده دلوقتي — جرب تاني.");
      return;
    }
    await ctx.reply("تمام، شلت الرقم الغلط ومش هيتحسب. ابعتلي المبلغ الصح كده: «صرفت ١٥٠ جنيه في المكان» وأنا أسجلها بعد ما تأكد.");
    return;
  }

  // رفض مبادرة استباقية ← ذاكرة مهيكلة الماسح بيقراها (subject_kind/suppress_until).
  // الملكية بتتحقق جوه الدالة نفسها (المهمة لازم تكون بتاعة userId المحلول من الشات).
  // نداء الرفيق: [🍖 أكّله] / [💧 اسقيه] بيكتب وقت الأكلة أو الشربة على السيرفر (zad_companion_care، اللي
  // الموبايل بيسحب منه والسيرفر بيكسب — greatest()). last_care_at والسلسلة مابيتلمسوش: دول حساب الموبايل.
  const petCare = parsePetCareCallback(data);
  if (petCare) {
    const now = new Date().toISOString();
    const { data: careRow, error: careErr } = await sb.from("zad_companion_care")
      .update(petCare.care === "fed" ? { fed_at: now, updated_at: now } : { watered_at: now, updated_at: now })
      .eq("user_id", userId)
      .select("user_id")
      .maybeSingle();
    if (careErr || !careRow) {
      if (careErr) console.error("[pet_care] update failed:", careErr.message);
      await ctx.reply("معرفتش أوصله دلوقتي — افتح زاد واهتم بيه من هناك");
      return;
    }
    await ctx.editMessageReplyMarkup({ reply_markup: { inline_keyboard: [] } }).catch(() => {});
    await ctx.reply(petCareReply(petCare.care));
    return;
  }

  // «تمام» / «قولّي أكتر» تحت مبادرة: رد، مش رفض — مفيش كتم. «عرفت خلاص» على رسايل قديمة بيتعامل زي «تمام»: ده
  // اللي العميل كان يقصده (بلاغ المالك ١١/١١: أي زرار كان بيسكّت التنبيه أيام).
  const proactiveReply = parseProactiveReplyCallback(data);
  const oldKnew = parseProactiveDismissCallback(data);
  if (proactiveReply || oldKnew?.reason === "timing") {
    await ctx.editMessageReplyMarkup({ reply_markup: { inline_keyboard: [] } }).catch(() => {});
    if (proactiveReply?.kind === "more") {
      await ctx.replyWithChatAction("typing").catch(() => {});
      const moreReqId = `telegram:${chatId}:more:${ctx.callbackQuery.id}`.slice(0, 80);
      const more = await agentTurnReply(sb, userId, chatId, PROACTIVE_MORE_PROMPT, true, false, false, false, moreReqId);
      const moreKeyboard = turnKeyboard(more);
      await ctx.reply(
        more.lines.length ? clampForTelegram(more.lines.join("\n\n")) : "معلش، مش قادر أشرح دلوقتي — ابعتلي سؤالك وهرد عليك أول ما أقدر",
        moreKeyboard.length ? { reply_markup: toGrammyKeyboard(moreKeyboard) } : undefined,
      );
      return;
    }
    // لفة من العميل: حارس النتيجة (zad_guardian_outcomes) بيعدّها رد، فالنوع مابيسكتش لوحده بعدين كأنه اتجاهل.
    await recordChatTurn(sb, userId, "user", PROACTIVE_OK_TURN);
    await ctx.reply("تمام، معاك");
    return;
  }

  const proactiveDismiss = oldKnew;
  if (proactiveDismiss) {
    const { data: result, error } = await sb.rpc("zad_memory_record_proactive_dismissal", {
      p_user: userId, p_task_id: proactiveDismiss.taskId, p_reason: proactiveDismiss.reason,
    });
    if (error) console.error("[proactive_dismissal] rpc failed:", error.message);
    else if (!(result as { ok?: boolean } | null)?.ok) console.error("[proactive_dismissal] rejected:", JSON.stringify(result));
    // الأزرار بتتشال عشان نفس الرسالة ماتترفضش مرتين بسببين مختلفين.
    await ctx.editMessageReplyMarkup({ reply_markup: { inline_keyboard: [] } }).catch(() => {});
    await ctx.reply(proactiveDismissReply(error ? null : result as Parameters<typeof proactiveDismissReply>[0]));
    return;
  }

  // رد سريع على الإشعار البنكي الغامض (أزرار مصروف/إيداع/تجاهل) — بيبعت نص جاهز
  // لنفس مسار agent_turn، فبياخد تأكيد وaudit زي أي رسالة عادية.
  const reviewCallback = parseNotificationReviewCallback(data);
  if (reviewCallback) {
    if (reviewCallback.direction === "skip") {
      await ctx.reply("تمام، الإشعار ده هيتتجاهل ومش هيتسجل.");
      return;
    }
    const event = await sb.from("zad_notification_ingest_events")
      .select("id,package_name,title,body")
      .eq("id", reviewCallback.eventId)
      .eq("user_id", userId)
      .maybeSingle();
    const ev = event.data as { package_name: string; title: string | null; body: string } | null;
    if (!ev) {
      await ctx.reply("الإشعار ده مش موجود أو اتقفل — جرّب ابعتلي المبلغ بنفسك.");
      return;
    }
    const snippet = `${ev.title ?? ""} ${ev.body}`.trim().slice(0, 200);
    const directionText = reviewCallback.direction === "expense" ? "ده مصروف/سحب" : "ده إيداع";
    const language = await resolveTurnLanguage(sb, userId, chatId);
    const reviewReqId = `telegram:${chatId}:review:${reviewCallback.eventId}`.slice(0, 80);
    const turn = await agentTurn(userId, `${directionText}. الإشعار: ${snippet}`, [], { confirmWrites: true, language, requestId: reviewReqId });
    if (turn.result?.reply) {
      await ctx.reply(turn.result.reply);
    } else {
      await ctx.reply("استلمت ردك — هسألك تفاصيل لو احتجت أرقام أدق.");
    }
    return;
  }

  // Bank notifications use one durable proposal shared with Android. The RPC locks the
  // row and posts at most one transaction, so two quick taps or an app + Telegram race
  // both return the same terminal result without duplicating money.
  const proposalCallback = parseTransactionProposalCallback(data);
  if (proposalCallback) {
    await resolveProposalAndReply(ctx, sb, chatId, userId, proposalCallback.proposalId, proposalCallback.decision);
    return;
  }

  // تأكيد أداة غير مالية (tx:/tc:) — نفس بروتوكول تأكيد الفلوس بالظبط: نقرا الصف،
  // نتأكد إنه بتاع نفس المستخدم، ما اتصرفش فيه قبل كده، وما انتهتش صلاحيته؛ ندّعيه
  // بتحديث مشروط عشان ضغطتين سريعتين ما ينفذوش الأداة مرتين؛ وبعدين ننفذ عن طريق
  // zad-brain نفسه (agent_confirm) مش من هنا — تليجرام مابيكتبش عملية مؤكدة بنفسه
  // أبداً، عشان التحقق وسجل التدقيق يفضلوا في مكان واحد.
  const toolCallback = parseToolCallback(data);
  if (toolCallback) {
    const { data: pendingRow } = await sb.from("telegram_pending_tools")
      .select("id,user_id,tool,input,summary,status,expires_at")
      .eq("id", toolCallback.pendingId)
      .maybeSingle();
    const row = pendingRow as {
      id: string; user_id: string; tool: string; input: Record<string, unknown>;
      summary: string; status: string; expires_at: string;
    } | null;

    if (!row || row.user_id !== userId) {
      await ctx.reply("الطلب ده مش موجود.");
      return;
    }
    if (row.status !== "pending") {
      await ctx.reply("الطلب ده اتصرف فيه خلاص.");
      return;
    }
    if (toolCallback.action === "cancel") {
      await sb.from("telegram_pending_tools").update({ status: "cancelled" }).eq("id", row.id);
      await ctx.reply("تمام، ملغي.");
      return;
    }
    if (new Date(row.expires_at).getTime() < Date.now()) {
      await sb.from("telegram_pending_tools").update({ status: "cancelled" }).eq("id", row.id);
      await ctx.reply("الطلب ده عدى عليه وقت طويل — ابعته تاني لو لسه عايزه.");
      return;
    }

    const claim = await claimPendingRow(sb, "telegram_pending_tools", row.id);
    if (claim === "already") return;
    if (claim === "error") {
      await ctx.reply("معلش، حصلت مشكلة — جرب تاني.");
      return;
    }

    const done = await agentConfirm(userId, row.tool, row.input);
    if (!done.ok) {
      // رجّع الصف لـ pending: الأداة ماتنفذتش، فالعميل لازم يقدر يضغط تأكيد تاني
      // بدل ما الطلب يفضل "مؤكد" وهو محصلش — نفس تصرف تأكيد الفلوس.
      await sb.from("telegram_pending_tools").update({ status: "pending" }).eq("id", row.id);
      await ctx.reply("معلش، مقدرتش أنفذها — جرب تاني كمان شوية.");
      return;
    }
    await ctx.reply(`تمام، ${isolate(sanitizeName(done.summary ?? row.summary))}`);
    return;
  }

  if (data === "az") {
    await replyAmazonPicks(sb, userId, ctx.reply.bind(ctx));
    return;
  }

  if (data === "b") {
    // Phase 0 — the same RPC row the app's budget card and zad-brain read. This button
    // used to run its own calendar-month sum AND blank the ceiling whenever
    // limit_confirmed_at was null, which is null on accounts that do hold a real
    // monthly_limit (AGENT_GAP_ANALYSIS.md §6) — so it told those customers their budget
    // was 0. Both behaviours are gone: one query, one formula, salary-cycle aware.
    const { data: state, error } = await sb.rpc("zad_budget_state", { p_user: userId });
    // The same words the chat answers «فاضل كام» with.
    const reply = state ? answerAsk({ kind: "money_left" }, { snap: moneySnap(state as Record<string, unknown>) }) : null;
    if (!reply) console.error(`[zad-telegram-bot] /balance zad_budget_state FAILED: ${String(error?.message ?? error)}`);
    await ctx.reply(reply ?? "مقدرتش أحسب الرصيد دلوقتي — جرب تاني بعد شوية.");
    return;
  }

  if (data === "t") {
    const { data: txs } = await sb.from("zad_transactions")
      .select("title,amount,txn_kind,created_at")
      .eq("user_id", userId)
      .order("created_at", { ascending: false })
      .limit(10);
    await ctx.reply(formatTransactionsMessage((txs ?? []) as any));
    return;
  }

  if (data === "i") {
    const { data: insights } = await sb.from("zad_insights")
      .select("id,title,body")
      .eq("user_id", userId)
      .eq("status", "pending")
      // كارت عن يوم فات («تجديد بكرة ٣ أكتوبر» يوم ٥) مايتعرضش.
      .or(`expires_at.is.null,expires_at.gt.${new Date().toISOString()}`)
      .limit(5);
    const rows = (insights ?? []) as Array<{ id: string; title: string; body: string }>;
    if (rows.length === 0) {
      await ctx.reply("مفيش تنبيهات معلقة دلوقتي");
    } else {
      for (const insight of rows) {
        await ctx.reply(formatInsightTitle(insight), { reply_markup: toGrammyKeyboard(dismissKeyboard(insight.id)) });
      }
    }
    return;
  }

  // «اربطها» / «سجّلها لوحدها» على فاتورة ليها إشعار بنك (P2.10b). الحالة في telegram_pending_writes،
  // والهدف (إشعار أو عملية) في الـcallback نفسه، وبنتأكد إنه بتاع العميل قبل أي كتابة.
  const linkPick = parseLinkCallback(data);
  const separatePick = linkPick ? null : parseSeparateCallback(data);
  if (linkPick || separatePick) {
    const { data: pendingRow } = await sb.from("telegram_pending_writes")
      .select("id,amount,title,category,status,expires_at,wallet,merchant_name,source_type,purchase_lines")
      .eq("id", linkPick?.pendingId ?? separatePick!)
      .eq("user_id", userId)
      .maybeSingle();
    if (!pendingRow) {
      await ctx.reply("الطلب ده مش موجود أو مش بتاعك.");
      return;
    }
    const row = pendingRow as PendingPurchase & { status: string; expires_at: string };
    await ctx.editMessageReplyMarkup({ reply_markup: { inline_keyboard: [] } }).catch(() => {});
    if (!linkPick) {
      await recordPendingPurchase(ctx, sb, userId, row, "all", { separate: true });
      return;
    }
    if (row.status !== "pending" || new Date(row.expires_at) < new Date()) {
      await recordPendingPurchase(ctx, sb, userId, row, "all");
      return;
    }
    let mergeWith: string | null = null;
    if (linkPick.targetKind === "transaction") {
      const { data: t } = await sb.from("zad_transactions").select("id,txn_kind")
        .eq("id", linkPick.targetId).eq("user_id", userId).eq("source_type", "notification_listener").maybeSingle();
      mergeWith = (t as { id?: string } | null)?.id ?? null;
      // دفع إنستاباي لمحل جاي تحويل: يتحوّل مصروف من الباب الوحيد (money.logged + links_to) وبعدها باب الشرا يدمج فيه.
      if (mergeWith && (t as { txn_kind?: string }).txn_kind === "transfer") {
        const { data: door, error: doorErr } = await sb.rpc("zad_commit_intent", {
          p_intent: {
            user_id: userId, kind: "money.logged", client_event_id: `receipt_link:${row.id}`, source: "receipt",
            payload: { links_to: mergeWith, title: row.title, category: row.category, merchant_name: row.merchant_name },
          },
        });
        if (doorErr || (door as { ok?: boolean } | null)?.ok !== true) {
          console.error("receipt link: transfer reclassify failed:", doorErr?.message ?? JSON.stringify(door));
          mergeWith = null;
        }
      }
    } else {
      const { data: p } = await sb.from("zad_transaction_proposals").select("status")
        .eq("id", linkPick.targetId).eq("user_id", userId).maybeSingle();
      const status = (p as { status?: string } | null)?.status;
      if (status === "awaiting_confirmation" || status === "needs_classification") {
        const { data: res, error } = await sb.rpc("zad_resolve_transaction_proposal_service", {
          p_user: userId, p_proposal: linkPick.targetId,
          p_decision: status === "needs_classification" ? "expense" : "confirm", p_channel: "telegram",
        });
        if (error) console.error("receipt link: proposal confirm failed:", error.message);
        mergeWith = (res as { transaction_id?: string | null } | null)?.transaction_id ?? null;
      } else if (status === "posted") {
        const { data: done } = await sb.from("zad_transaction_proposals").select("transaction_id")
          .eq("id", linkPick.targetId).eq("user_id", userId).maybeSingle();
        mergeWith = (done as { transaction_id?: string | null } | null)?.transaction_id ?? null;
      }
    }
    if (!mergeWith) {
      await ctx.reply("مقدرتش أربط الفاتورة بإشعار البنك دلوقتي — رد على إشعار البنك الأول، أو ابعت الفاتورة تاني.");
      return;
    }
    await recordPendingPurchase(ctx, sb, userId, row, "all", { mergeWith });
    return;
  }

  // «سجّل الكل» / «المخزن بس» على صورة فاتورة (٣.٦ ج). «لأ» هو زرار الإلغاء العادي (c:) تحت.
  const purchasePick = parsePurchaseCallback(data);
  if (purchasePick) {
    const { data: pendingRow } = await sb.from("telegram_pending_writes")
      .select("id,amount,title,category,status,expires_at,wallet,merchant_name,source_type,purchase_lines")
      .eq("id", purchasePick.pendingId)
      .eq("user_id", userId)
      .maybeSingle();
    if (!pendingRow) {
      await ctx.reply("الطلب ده مش موجود أو مش بتاعك.");
      return;
    }
    await ctx.editMessageReplyMarkup({ reply_markup: { inline_keyboard: [] } }).catch(() => {});
    await recordPendingPurchase(ctx, sb, userId, pendingRow as PendingPurchase & { status: string; expires_at: string }, purchasePick.mode);
    return;
  }

  // تأكيد/إلغاء تسجيل مصروف. الكتابة الوحيدة في zad_transactions بتحصل هنا بس،
  // بعد ضغطة تأكيد صريحة من العميل.
  const spend = parseSpendCallback(data);
  if (spend) {
    const { data: pendingRow } = await sb.from("telegram_pending_writes")
      .select("id,user_id,txn_kind,amount,title,category,status,expires_at,wallet,merchant_name,source_type,purchase_lines,input")
      .eq("id", spend.pendingId)
      // إعادة التحقق: الـ chat اللي بيأكد لازم يكون لسه مربوط بنفس اليوزر صاحب الطلب.
      .eq("user_id", userId)
      .maybeSingle();

    const row = pendingRow as {
      id: string; txn_kind: string; amount: number; title: string;
      category: string | null; status: string; expires_at: string; wallet: string | null;
      merchant_name: string | null; source_type: string | null; purchase_lines: unknown;
      input: Record<string, unknown> | null;
    } | null;

    if (!row) {
      await ctx.reply("الطلب ده مش موجود أو مش بتاعك.");
      return;
    }
    if (row.status !== "pending") {
      await ctx.reply("الطلب ده اتعامل معاه قبل كده.");
      return;
    }
    if (new Date(row.expires_at) < new Date()) {
      await sb.from("telegram_pending_writes").update({ status: "cancelled" }).eq("id", row.id);
      await ctx.reply("الطلب ده انتهت صلاحيته — ابعت المصروف تاني.");
      return;
    }

    if (spend.action === "cancel") {
      await sb.from("telegram_pending_writes").update({ status: "cancelled" }).eq("id", row.id);
      await ctx.reply("تمام، ملغي");
      return;
    }

    // اتنقل لـ confirmed الأول: لو الإدخال فشل بعد كده مش هنكرر الكتابة، ولو ضغط
    // تأكيد مرتين بسرعة التانية هتلاقي status مش pending وتقف.
    const claim = await claimPendingRow(sb, "telegram_pending_writes", row.id);
    if (claim === "already") return;
    if (claim === "error") {
      await ctx.reply("حصلت مشكلة، جرب تاني.");
      return;
    }

    const confirmed = await agentConfirm(userId, "log_transaction", {
      ...pendingSpendInput(row),
      // «➕ دي عملية تانية» تحت سؤال التكرار: الجواب من العميل نفسه.
      ...(spend.action === "again" ? { allow_duplicate: true } : {}),
    });
    if (!confirmed.ok) {
      console.error("telegram expense confirmation via zad-brain refused:", String(confirmed.summary ?? "").slice(0, 200));
      await sb.from("telegram_pending_writes").update({ status: "pending" }).eq("id", row.id);
      const refused = refusedSpendReply(confirmed.summary, row.id);
      await ctx.reply(refused.text, refused.keyboard ? { reply_markup: toGrammyKeyboard(refused.keyboard) } : undefined);
      return;
    }

    const { data: u } = await sb.from("zad_users").select("currency").eq("id", userId).maybeSingle();
    const cur = (u as { currency?: string } | null)?.currency ?? "غير معروف";
    await ctx.reply(`اتسجل: ${isolate(sanitizeName(row.title))} — ${isolate(money(row.amount, cur))}` + bankTwinNote(confirmed.summary));
    return;
  }

  // فاتورة صيدلية = تأكيد واحد (pharmacyPhoto.ts، قرار المالك ١٣/١١). نفس بروتوكول تأكيد الدوا الواحد تحت:
  // claim بـstatus، والكتابة من العقل (add_pharmacy_item) دوا دوا — وهو اللي بيقرر صيدلية مين وبيتأكد من الموافقة.
  const pharmacyBatch = parseBatchCallback(data);
  if (pharmacyBatch) {
    const { data: batchRows } = await sb.from("telegram_pending_pharmacy")
      .select("id,name,unit,quantity,category,for_person,status,expires_at")
      .eq("batch_id", pharmacyBatch.batchId)
      .eq("user_id", userId)
      .order("created_at");
    const rows = (batchRows ?? []) as Array<{
      id: string; name: string; unit: string; quantity: number; category: string;
      for_person: string | null; status: string; expires_at: string;
    }>;
    if (rows.length === 0) {
      await ctx.reply("الطلب ده مش موجود أو مش بتاعك.");
      return;
    }
    const open = rows.filter((r) => r.status === "pending");
    if (open.length === 0) {
      await ctx.reply("الطلب ده اتعامل معاه قبل كده.");
      return;
    }
    if (pharmacyBatch.choice.kind === "cancel" || open.some((r) => new Date(r.expires_at) < new Date())) {
      const expired = pharmacyBatch.choice.kind !== "cancel";
      await sb.from("telegram_pending_pharmacy").update({ status: "cancelled" })
        .eq("batch_id", pharmacyBatch.batchId).eq("user_id", userId).eq("status", "pending");
      await ctx.editMessageReplyMarkup({ reply_markup: { inline_keyboard: [] } }).catch(() => {});
      await ctx.reply(expired ? "الطلب ده انتهت صلاحيته — ابعت الصورة تاني." : "تمام، ملغي");
      return;
    }

    if (pharmacyBatch.choice.kind === "other") {
      await sb.from("telegram_pending_pharmacy").update({ status: "cancelled" })
        .eq("batch_id", pharmacyBatch.batchId).eq("user_id", userId).eq("status", "pending");
      await ctx.editMessageReplyMarkup({ reply_markup: { inline_keyboard: [] } }).catch(() => {});
      await ctx.reply("ماسجلتش حاجة. ابعت الصورة تاني واكتب في التعليق «دوا» وبعدها اسمه، زي «دوا تيتا».");
      return;
    }
    let target: Record<string, unknown> | null;
    let forLabel: string | null = null;
    if (pharmacyBatch.choice.kind === "caption") {
      forLabel = open[0].for_person;
      target = forLabel ? { for_person: forLabel } : null;
    } else {
      target = whoTarget(pharmacyBatch.choice, await medicineWhoOptions(sb, userId).catch(() => []));
      forLabel = typeof target?.for_person === "string" && pharmacyBatch.choice.kind === "named" ? target.for_person : null;
    }
    if (!target) {
      await ctx.reply("مقدرتش أعرف ده مين دلوقتي. ابعت الصورة تاني.");
      return;
    }

    const { data: claimedRows, error: claimError } = await sb.from("telegram_pending_pharmacy")
      .update({ status: "confirmed" })
      .eq("batch_id", pharmacyBatch.batchId).eq("user_id", userId).eq("status", "pending")
      .select("id");
    if (claimError) {
      await ctx.reply("حصلت مشكلة، جرب تاني.");
      return;
    }
    const claimed = new Set(((claimedRows ?? []) as Array<{ id: string }>).map((r) => r.id));
    const todo = open.filter((r) => claimed.has(r.id));
    const names = todo.map((r) => r.name);
    const added: string[] = [];
    const failed: string[] = [];
    let memberName: string | null = null;
    for (const [i, row] of todo.entries()) {
      const res = await agentExecute(userId, "add_pharmacy_item", {
        name: row.name, unit: row.unit, quantity: row.quantity, category: row.category, ...target,
        // صاحب الصيدلية (لو فرد تاني) بيتبلّغ مرة واحدة بالفاتورة كلها، مع آخر دوا.
        member_notice: i === todo.length - 1 ? { names, untimed: names } : false,
      });
      if (res.ok) {
        added.push(row.name);
        memberName ??= routedMemberName(res.summary);
      } else {
        console.error("telegram batch add_pharmacy through zad-brain failed:", row.name, (res.summary ?? "no summary").slice(0, 300));
        failed.push(row.name);
        // يرجع pending: الزرار نفسه بيعيد اللي فشل بس.
        await sb.from("telegram_pending_pharmacy").update({ status: "pending" }).eq("id", row.id);
      }
    }
    if (failed.length === 0) await ctx.editMessageReplyMarkup({ reply_markup: { inline_keyboard: [] } }).catch(() => {});
    await ctx.reply(batchDoneMessage({ added, failed, memberName, forLabel, asking: true }));
    await startCourse(courseDeps(ctx, sb, userId), added, target);
    return;
  }

  const coursePress = parseCourseCallback(data);
  if (coursePress) {
    await ctx.editMessageReplyMarkup({ reply_markup: { inline_keyboard: [] } }).catch(() => {});
    await courseButton(courseDeps(ctx, sb, userId), coursePress);
    return;
  }

  // «لمين الدوا؟» بعد رسالة كتابة أو صوت: الإضافة بتحصل بعد الاختيار بس.
  const whoPress = parseWhoCallback(data);
  if (whoPress) {
    const { data: pendingRow } = await sb.from("telegram_pending_tools")
      .select("id,tool,input,status,expires_at")
      .eq("id", whoPress.pendingId).eq("user_id", userId).maybeSingle();
    const row = pendingRow as {
      id: string; tool: string; input: Record<string, unknown>; status: string; expires_at: string;
    } | null;
    if (!row || row.tool !== "add_pharmacy_item") {
      await ctx.reply("الطلب ده مش موجود أو مش بتاعك.");
      return;
    }
    if (row.status !== "pending") {
      await ctx.reply("الطلب ده اتعامل معاه قبل كده.");
      return;
    }
    const expired = new Date(row.expires_at) < new Date();
    if (whoPress.choice.kind === "cancel" || expired) {
      await sb.from("telegram_pending_tools").update({ status: "cancelled" }).eq("id", row.id);
      await ctx.editMessageReplyMarkup({ reply_markup: { inline_keyboard: [] } }).catch(() => {});
      await ctx.reply(expired ? "الطلب ده انتهت صلاحيته — ابعته تاني." : "تمام، ملغي");
      return;
    }
    const target = whoTarget(whoPress.choice, await medicineWhoOptions(sb, userId).catch(() => []));
    if (!target) {
      await ctx.reply("مقدرتش أعرف ده مين دلوقتي. قولّي اسمه في رسالة.");
      return;
    }
    const { data: claimed } = await sb.from("telegram_pending_tools")
      .update({ status: "confirmed" }).eq("id", row.id).eq("status", "pending").select("id");
    if (!claimed?.length) return;
    const res = await agentExecute(userId, row.tool, { ...row.input, ...target });
    if (!res.ok) {
      console.error("telegram who add_pharmacy through zad-brain failed:", (res.summary ?? "no summary").slice(0, 300));
      await sb.from("telegram_pending_tools").update({ status: "pending" }).eq("id", row.id);
      await ctx.reply("معلش، التسجيل فشل — جرب تاني.");
      return;
    }
    await ctx.editMessageReplyMarkup({ reply_markup: { inline_keyboard: [] } }).catch(() => {});
    await ctx.reply(batchDoneMessage({
      added: [String(row.input.name ?? "الدوا")],
      failed: [],
      memberName: routedMemberName(res.summary),
      forLabel: whoPress.choice.kind === "named" ? String(target.for_person) : null,
      timed: typeof row.input.dose_times === "string" && !!res.summary?.includes("المواعيد:"),
      asking: true,
    }));
    await startCourse(
      courseDeps(ctx, sb, userId),
      [String(row.input.name ?? "الدوا")],
      target,
      res.summary?.includes("المواعيد:") && typeof row.input.dose_times === "string" ? row.input.dose_times : undefined,
    );
    return;
  }

  // تأكيد/إلغاء دواء جديد بجدول جرعات (Smart Medication Parsing). الكتابة الوحيدة في
  // zad_pharmacy_items من الشات بتحصل هنا بس، بعد ضغطة تأكيد صريحة — نفس مبدأ تسجيل
  // المصروف فوق بالظبط، لأن دواء جديد بيفتح تذكيرات متكررة لما التطبيق يعمل sync.
  const medication = parseMedicationCallback(data);
  if (medication) {
    const { data: pendingRow } = await sb.from("telegram_pending_pharmacy")
      .select("id,name,dosage,daily_dose_count,dose_times,unit,quantity,category,status,expires_at")
      .eq("id", medication.pendingId)
      .eq("user_id", userId)
      .maybeSingle();

    const row = pendingRow as {
      id: string; name: string; dosage: string | null; daily_dose_count: number;
      dose_times: string | null; unit: string; quantity: number; category: string;
      status: string; expires_at: string;
    } | null;

    if (!row) {
      await ctx.reply("الطلب ده مش موجود أو مش بتاعك.");
      return;
    }
    if (row.status !== "pending") {
      await ctx.reply("الطلب ده اتعامل معاه قبل كده.");
      return;
    }
    if (new Date(row.expires_at) < new Date()) {
      await sb.from("telegram_pending_pharmacy").update({ status: "cancelled" }).eq("id", row.id);
      await ctx.reply("الطلب ده انتهت صلاحيته — ابعت تفاصيل الدواء تاني.");
      return;
    }

    if (medication.action === "cancel") {
      await sb.from("telegram_pending_pharmacy").update({ status: "cancelled" }).eq("id", row.id);
      await ctx.reply("تمام، ملغي");
      return;
    }

    const claim = await claimPendingRow(sb, "telegram_pending_pharmacy", row.id);
    if (claim === "already") return;
    if (claim === "error") {
      await ctx.reply("حصلت مشكلة، جرب تاني.");
      return;
    }

    const added = await agentExecute(userId, "add_pharmacy_item", {
      name: row.name,
      dosage: row.dosage,
      daily_dose_count: row.daily_dose_count,
      dose_times: row.dose_times,
      // المواعيد دي اتعرضت على العميل في رسالة التأكيد وضغط عليها — تتسجل زي ما شافها، حتى لو بالليل.
      times_explicit: Boolean(row.dose_times),
      unit: row.unit,
      quantity: row.quantity,
      category: row.category,
    });
    if (!added.ok) {
      // السبب كان بيضيع (١٣/١١: ٩ مرات «failed» من غير ولا كلمة ليه).
      console.error("telegram add_pharmacy through zad-brain failed:", (added.summary ?? "no summary").slice(0, 300));
      await sb.from("telegram_pending_pharmacy").update({ status: "pending" }).eq("id", row.id);
      await ctx.reply("معلش، التسجيل فشل — جرب تاني.");
      return;
    }

    // مفيش AlarmManager على السيرفر — التذكيرات الفعلية بتتفعل لما تطبيق زاد يعمل sync
    // ويلاقي الدواء الجديد في zad_pharmacy_items (نفس آلية PharmacyReminderScheduler
    // اللي بتشتغل تلقائي عند أي تغيير في قائمة الأدوية).
    // من صورة: مفيش مواعيد لسه — السؤال هنا، وتحية الصبح بتسأل تاني مرة لو ماتردش (الموجة ٣، ٧أ).
    await ctx.reply(row.dose_times
      ? `اتسجل: ${isolate(sanitizeName(row.name))} — المواعيد: ${isolate(row.dose_times)}\nهتلاقي التذكير شغال في التطبيق بعد أول فتح. بتاخد كام في المرة؟`
      : `اتسجل: ${isolate(sanitizeName(row.name))}. بتاخده الساعة كام، وكام في المرة؟ قولي («قرص ٨ الصبح و٨ بالليل») وأفعّل التذكير.`);
    return;
  }

  // «🔕 بطّل تسألني» على سؤال المخزون: كتم شهر، ومتسجل كذاكرة العقل بيشوفها (مايعرضش يسأل تاني).
  if (data === CHECKIN_OFF_CALLBACK) {
    // باب واحد (ZAD_PLAN ٣.٤): الذاكرة بيكتبها العقل (mute_checkin).
    const muted = await agentExecute(userId, "mute_checkin", {});
    if (!muted.ok) {
      console.error("[checkin_off] mute through zad-brain failed");
      await ctx.reply("معلش، مقدرتش أحفظ ده دلوقتي — جرّب تاني.");
      return;
    }
    await ctx.editMessageReplyMarkup({ reply_markup: { inline_keyboard: [] } }).catch(() => {});
    await ctx.reply("خلاص، مش هسألك عن المخزون بالليل تاني. لو حبيت أرجع أسأل، قولّي.");
    return;
  }

  // Telegram Micro-Checkins — "لسه موجود ✅" / "خلص ❌" reply to a proactive daily prompt.
  const checkin = parseCheckInCallback(data);
  if (checkin) {
    const { data: promptRow } = await sb.from("telegram_checkin_prompts")
      .select("id,item_name,quantity_at_prompt,status,expires_at")
      .eq("id", checkin.promptId)
      .eq("user_id", userId)
      .maybeSingle();
    const prompt = promptRow as {
      id: string; item_name: string; quantity_at_prompt: number; status: string; expires_at: string;
    } | null;

    if (!prompt) {
      await ctx.reply("السؤال ده مش موجود أو مش بتاعك.");
      return;
    }
    if (prompt.status !== "pending") {
      await ctx.reply("رديت على السؤال ده قبل كده.");
      return;
    }
    if (new Date(prompt.expires_at) < new Date()) {
      await sb.from("telegram_checkin_prompts").update({ status: "expired" }).eq("id", prompt.id);
      await ctx.reply("السؤال ده قديم — هسأل تاني في المرة الجاية.");
      return;
    }

    // نفس نمط zad-brain's update_inventory_qty tool بالظبط: أي إجابة كمية لازم تتسجل
    // كـ observation وتعيد حساب معدل الاستهلاك، وإلا الصنف يفضل "غير معروف" للأبد
    // (Task 18 Fault B) والعقل يسأل عنه تاني وتاني من غير ما يتعلم حاجة.
    // «كتير/نصه/قليل» نسبة من آخر شرا، والعقل بيحسب الكمية (ZAD_PLAN ٣.٩). «لسه موجود» القديمة
    // (fraction = null) بتسجّل الكمية زي ما هي.
    const amount = checkin.fraction === null
      ? { new_qty: prompt.quantity_at_prompt }
      : checkin.fraction === 0 ? { new_qty: 0 } : { fraction_left: checkin.fraction };
    const observed = await agentExecute(userId, "update_inventory_qty", {
      item_name: prompt.item_name,
      ...amount,
      reason: "إجابة العميل على سؤال متابعة المخزون",
    });
    if (!observed.ok) {
      console.error("checkin: update_inventory_qty refused", prompt.item_name, observed.summary ?? "(no summary)");
      await ctx.reply("معلش، مقدرتش أحفظ إجابتك — جرّب تاني.");
      return;
    }

    await sb.from("telegram_checkin_prompts")
      .update({
        status: checkin.stillInStock ? "answered_yes" : "answered_no",
        answered_at: new Date().toISOString(),
        answer_fraction: checkin.fraction,
      })
      .eq("id", prompt.id);

    const itemLabel = isolate(sanitizeName(prompt.item_name));
    await ctx.reply(
      !checkin.stillInStock ? `سجلتها خلصت: ${itemLabel}`
        : checkin.label ? `تمام، ${itemLabel}: فاضل ${checkin.label} — كده بتعلم بيخلص في قد إيه.`
        : "تمام، هفتكر إني سألت عنه.",
    );
    return;
  }

  const dismiss = parseDismissCallback(data);
  if (dismiss) {
    const reason = reasonForCode(dismiss.reasonCode);
    if (!reason) return;
    const { data: insight } = await sb.from("zad_insights")
      .select("title,about_item")
      .eq("id", dismiss.insightId)
      .eq("user_id", userId)
      .maybeSingle();
    await sb.from("zad_insights")
      .update({ status: "dismissed", dismiss_reason: reason, updated_at: new Date().toISOString() })
      .eq("id", dismiss.insightId)
      .eq("user_id", userId);
    const subject = (insight as any)?.about_item ?? (insight as any)?.title ?? "";
    const note = memoryNoteForDismissal(reason, subject);
    if (note) {
      await sb.rpc("zad_memory_upsert_sourced", { p_user: userId, p_scope: note.scope, p_note: note.note, p_source: "manual", p_conf: note.confidence });
    }
    await ctx.reply("تم");
  }
});

// An explicitly-set project secret always wins; otherwise derive one (see context.ts for
// why). Either way WEBHOOK_SECRET is now always a real value, so grammY's secretToken
// check is genuinely enforced — previously it fell through to undefined and was skipped.
const WEBHOOK_SECRET = BOT_CONFIGURED
  ? (WEBHOOK_SECRET_ENV ?? await deriveWebhookSecret(BOT_TOKEN))
  : "";
const FUNCTION_URL = `${SUPABASE_URL}/functions/v1/zad-telegram-bot`;

/** Self-registration. setWebhook can't be run from the deploy path used here (it needs
 * the bot token, which is a write-only secret), so the function registers itself: it
 * already has the token at runtime. Idempotent — checks getWebhookInfo first and only
 * calls setWebhook when the registered URL differs from this deployment's. */
async function ensureWebhook(force = false): Promise<Record<string, unknown>> {
  if (!BOT_CONFIGURED) {
    return { ok: false, reason: "TELEGRAM_BOT_TOKEN is not set on this project" };
  }
  try {
    const infoRes = await telegramFetch(`https://api.telegram.org/bot${BOT_TOKEN}/getWebhookInfo`);
    const info = await infoRes.json();
    const current = info?.result?.url ?? "";
    if (!force && current === FUNCTION_URL) {
      return {
        ok: true, changed: false, url: current,
        pending: info?.result?.pending_update_count ?? 0,
        // آخر خطأ تسليم من تليجرام. مش سر — بس هو الفرق بين "تليجرام مش قادر
        // يسلّم" و"تليجرام مستلمش حاجة أصلاً"، والاتنين شكلهم واحد من برّه.
        last_error: info?.result?.last_error_message ?? null,
        last_error_at: info?.result?.last_error_date
          ? new Date(info.result.last_error_date * 1000).toISOString() : null,
      };
    }
    const setRes = await telegramFetch(`https://api.telegram.org/bot${BOT_TOKEN}/setWebhook`, {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({
        url: FUNCTION_URL,
        secret_token: WEBHOOK_SECRET,
        allowed_updates: ["message", "callback_query"],
        drop_pending_updates: false,
      }),
    });
    const set = await setRes.json();
    console.log("ensureWebhook: setWebhook ->", JSON.stringify(set));
    return { ok: set?.ok === true, changed: true, previous: current, url: FUNCTION_URL, telegram: set };
  } catch (e) {
    console.error("ensureWebhook failed:", e);
    return { ok: false, error: String(e) };
  }
}

/**
 * مسح الطابور المتراكم عند تليجرام + إعادة الربط (٢٠٢٦-٠٩-١٩).
 *
 * لما الحلقة تكون شغالة فترة، تليجرام بيبقى ماسك مئات التحديثات المعلّقة وبيعيد
 * تسليمها أول ما الفانكشن ترجع تستجيب — يعني إصلاح الكود لوحده مش كفاية، الطابور
 * القديم لسه هينزل. `deleteWebhook` بـ`drop_pending_updates: true` بيرمي الطابور ده،
 * وبعدها `setWebhook` بيرجّع الربط.
 *
 * ⚠️ مش في `ensureWebhook` وعمره ما هيتنادى لوحده: إسقاط الطابور بيرمي كمان رسايل
 * عملاء حقيقية لسه ماتعالجتش. ده إجراء يدوي بسيكريت، مش سلوك تلقائي عند كل نشر.
 */
async function resetWebhook(): Promise<Record<string, unknown>> {
  if (!BOT_CONFIGURED) return { ok: false, reason: "TELEGRAM_BOT_TOKEN is not set on this project" };
  const before = await telegramFetch(`https://api.telegram.org/bot${BOT_TOKEN}/getWebhookInfo`)
    .then((r) => r.json()).catch(() => null);
  const dropped = before?.result?.pending_update_count ?? null;
  const delRes = await telegramFetch(`https://api.telegram.org/bot${BOT_TOKEN}/deleteWebhook`, {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify({ drop_pending_updates: true }),
  });
  const del = await delRes.json();
  if (del?.ok !== true) {
    console.error("resetWebhook: deleteWebhook rejected:", JSON.stringify(del));
    return { ok: false, stage: "deleteWebhook", telegram: del };
  }
  const setRes = await telegramFetch(`https://api.telegram.org/bot${BOT_TOKEN}/setWebhook`, {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify({
      url: FUNCTION_URL,
      secret_token: WEBHOOK_SECRET,
      allowed_updates: ["message", "callback_query"],
      drop_pending_updates: true,
    }),
  });
  const set = await setRes.json();
  console.log("resetWebhook: setWebhook ->", JSON.stringify(set));
  return { ok: set?.ok === true, dropped_pending: dropped, url: FUNCTION_URL, telegram: set };
}

// Register on cold start too, so a redeploy re-asserts the webhook without anyone
// having to poke it. Fire-and-forget: a Telegram outage must not stop the function
// from booting and serving updates it may already be receiving.
if (BOT_CONFIGURED) {
  ensureWebhook().catch((e) => console.error("boot ensureWebhook:", e));
} else {
  console.error("zad-telegram-bot: TELEGRAM_BOT_TOKEN is not set — bot is inert.");
}

// ── منع تكرار المعالجة (٢٠٢٦-٠٩-١٩) ─────────────────────────────────────────
//
// تليجرام بيضمن التسليم **مرة على الأقل**، مش مرة واحدة بالظبط. الـwebhook هنا بيستنى
// لفة الوكيل كلها قبل ما يرجّع 200، فأي لفة بطيئة (نداء موديل) بتتقري عنده كـtimeout
// وبيعيد تسليم نفس `update_id` — واللفة التانية بترد تاني. ده نص الحلقة اللانهائية،
// والنص التاني (راسل بوت) بيتقفل في isHumanUpdate.
//
// طبقتين عن قصد:
//  - كاش في الذاكرة: بيقفل أسرع إعادة تسليم — اللي بتنزل على نفس النسخة — من غير أي
//    استعلام. مابيكفيش لوحده: كل نسخة (isolate) ليها ذاكرتها، وتليجرام ممكن يوزّع.
//  - جدول `telegram_processed_updates`: مفتاحه الأساسي هو `update_id` نفسه، فالحجز
//    ذرّي — أول INSERT بيكسب والباقي بياخد 23505 ويترمي.
//
// بيفشل **مفتوح** عن قصد: لو الجدول مش موجود أو الداتابيز وقعت، التحديث بيتعالج.
// تكرار نادر أرحم من بوت ميت.
const seenUpdateIds = new Map<number, number>();
const SEEN_UPDATE_TTL_MS = 60 * 60_000;
const SEEN_UPDATE_MAX = 2_000;

/** `true` = التحديث ده لسه ماتعالجش وإحنا حجزناه. `false` = مكرر، يترمي بـ200. */
async function claimUpdate(sb: SupabaseClient, updateId: unknown): Promise<boolean> {
  if (typeof updateId !== "number" || !Number.isFinite(updateId)) return true;
  const now = Date.now();
  const seenAt = seenUpdateIds.get(updateId);
  if (seenAt !== undefined && now - seenAt < SEEN_UPDATE_TTL_MS) return false;
  if (seenUpdateIds.size > SEEN_UPDATE_MAX) {
    for (const [id, at] of seenUpdateIds) {
      if (now - at >= SEEN_UPDATE_TTL_MS) seenUpdateIds.delete(id);
    }
    // لسه كبير بعد التنضيف (سيل تحديثات) — الأقدم يمشي.
    while (seenUpdateIds.size > SEEN_UPDATE_MAX) {
      const oldest = seenUpdateIds.keys().next();
      if (oldest.done) break;
      seenUpdateIds.delete(oldest.value);
    }
  }
  seenUpdateIds.set(updateId, now);

  const { error } = await sb.from("telegram_processed_updates").insert({ update_id: updateId });
  if (!error) return true;
  if (error.code === "23505") {
    console.log(`[dedupe] update ${updateId} already processed — dropped`);
    return false;
  }
  console.error("[dedupe] claim failed, processing anyway:", error.code ?? "", error.message);
  return true;
}

// grammY بيستنى ١٠ ثواني بس افتراضياً، ولفة العقل (موديل + أدوات + مراجعة) بتعدّيهم:
// ٢٠٢٦-٠٩-٢٩ ١٩:٣٨ «Request timed out after 10000 ms». الرد وصل ساعتها لأن الشغل كمّل
// بعد ما رجّعنا 200، بس الـruntime مش ملزم يكمّله بعد الرد. ٥٠ ثانية تحت مهلة تليجرام،
// والتكرار لو حصل بيقفله claimUpdate.
const handleUpdate = webhookCallback(bot, "std/http", { secretToken: WEBHOOK_SECRET, timeoutMilliseconds: 50_000 });

/** اسم البوت المسجّل بالتوكن ده — تشخيص، ومعلومة عامة مش سر. */
async function identifyBot(): Promise<Record<string, unknown>> {
  if (!BOT_CONFIGURED) return { ok: false, reason: "no token" };
  try {
    const res = await telegramFetch(`https://api.telegram.org/bot${BOT_TOKEN}/getMe`);
    const j = await res.json();
    return j?.ok
      ? { ok: true, username: j.result?.username, id: j.result?.id, name: j.result?.first_name }
      : { ok: false, telegram: j?.description ?? "getMe failed" };
  } catch (e) {
    return { ok: false, error: String(e) };
  }
}

Deno.serve(async (req: Request) => {
  // GET is not a Telegram update — it's the health/registration probe. Reports whether
  // the webhook is wired up, without ever echoing the token or the secret itself.
  if (req.method === "GET") {
    // زرار «افتح زاد» تحت رسايل الرفيق، وزرار أمازون لتطبيق أمازون (telegram.ts): تحويل لمكان من قايمة مقفولة.
    const query = new URL(req.url).searchParams;
    const open = query.get("open");
    if (open !== null) {
      const agent = req.headers.get("user-agent");
      const location = open === "amazon"
        ? amazonAppRedirect(query.get("u"), agent)
        : open === "shein"
        ? sheinAppRedirect(query.get("u"), agent)
        : appLinkRedirect(open, query.get("code"));
      return location
        ? new Response(null, { status: 302, headers: { Location: location, "Cache-Control": "no-store" } })
        : new Response("not found", { status: 404 });
    }
    const status = await ensureWebhook(query.get("force") === "1");
    return new Response(
      JSON.stringify({
        function: "zad-telegram-bot",
        // Presence only — never the values themselves.
        config: {
          bot_token: BOT_CONFIGURED,
          webhook_secret: WEBHOOK_SECRET.length > 0,
          webhook_secret_source: WEBHOOK_SECRET_ENV ? "env" : (BOT_CONFIGURED ? "derived" : "none"),
          supabase_url: Boolean(SUPABASE_URL),
          service_role_key: Boolean(SERVICE_ROLE_KEY),
        },
        webhook: status,
        // اسم البوت من getMe — معلومة عامة (أي حد يقدر يشوفها في تليجرام)، مش سر.
        // بتجاوب على السؤال الوحيد اللي مافيش طريقة تانية تجاوبه: هل التوكن
        // المسجّل هنا بتاع نفس البوت اللي العميل بيبعتله؟ لو لأ، كل حاجة تانية
        // هتبان سليمة (webhook مظبوط، صفر معلّق) والرسايل تروح لمكان تاني.
        bot: await identifyBot(),
      }, null, 2),
      { headers: { "Content-Type": "application/json" } },
    );
  }
  // Daily check-in cron trigger — see the secrets block at the top for why this
  // needs its own auth instead of relying on verify_jwt. Checked before BOT_CONFIGURED so
  // a misconfigured bot token still reports a clear reason instead of falling through to
  // "bot not configured" below, which would otherwise read as this branch not existing.
  if (req.method === "POST" && new URL(req.url).searchParams.get("job") === "daily_checkins") {
    if (!(await secretMatches(req.headers.get("X-Checkin-Cron-Secret"), "ZAD_CHECKIN_CRON_SECRET"))) {
      return new Response("unauthorized", { status: 401 });
    }
    if (!BOT_CONFIGURED) {
      return new Response(JSON.stringify({ ok: false, reason: "bot not configured" }), { status: 503 });
    }
    try {
      const sb = createClient(SUPABASE_URL, SERVICE_ROLE_KEY);
      const result = await runDailyCheckins(sb, await req.json().catch(() => ({})));
      return new Response(JSON.stringify({ ok: true, ...result }), { headers: { "Content-Type": "application/json" } });
    } catch (e) {
      console.error("runDailyCheckins failed:", e);
      return new Response(JSON.stringify({ ok: false, error: String(e) }), { status: 500 });
    }
  }
  // رسايل تليجرام اللي العقل ماقدرش يرد عليها وقتها: بتتعاد كل دقيقتين، والرد بيتبعت في نفس الشات.
  if (req.method === "POST" && new URL(req.url).searchParams.get("job") === "retry_failed") {
    if (!(await secretMatches(req.headers.get("X-Checkin-Cron-Secret"), "ZAD_CHECKIN_CRON_SECRET"))) {
      return new Response("unauthorized", { status: 401 });
    }
    if (!BOT_CONFIGURED) return new Response(JSON.stringify({ ok: false, reason: "bot not configured" }), { status: 503 });
    const sb = createClient(SUPABASE_URL, SERVICE_ROLE_KEY);
    const result = await retryFailedTurns(sb);
    const heldPush = await drainHeldNotifications(sb).catch(() => ({ sent: 0, held: 0 }));
    return new Response(JSON.stringify({ ok: true, ...result, held_push: heldPush }), { headers: { "Content-Type": "application/json" } });
  }

  // Daily subscription/bill renewal cron trigger — same shape as daily_checkins above,
  // own secret (ZAD_SUBSCRIPTION_CRON_SECRET).
  if (req.method === "POST" && new URL(req.url).searchParams.get("job") === "subscription_alerts") {
    if (!(await secretMatches(req.headers.get("X-Subscription-Cron-Secret"), "ZAD_SUBSCRIPTION_CRON_SECRET"))) {
      return new Response("unauthorized", { status: 401 });
    }
    if (!BOT_CONFIGURED) {
      return new Response(JSON.stringify({ ok: false, reason: "bot not configured" }), { status: 503 });
    }
    try {
      const sb = createClient(SUPABASE_URL, SERVICE_ROLE_KEY);
      const run = await req.json().catch(() => ({})) as RunPart;
      if (typeof run.part === "number") await markPartsReady(sb, "subscription_alerts");
      const result = await runDailySubscriptionAlerts(sb, run);
      return new Response(JSON.stringify({ ok: true, ...result }), { headers: { "Content-Type": "application/json" } });
    } catch (e) {
      console.error("runDailySubscriptionAlerts failed:", e);
      return new Response(JSON.stringify({ ok: false, error: String(e) }), { status: 500 });
    }
  }

  // Real-time push — fired by a Postgres trigger (zad_transactions AFTER INSERT), not
  // cron. Payload is pre-formatted title/body text; this endpoint only resolves the
  // chat_id and delivers, no calculation happens here. Missing binding is a silent
  // no-op (200), not an error — most rows won't belong to a Telegram-linked user.
  // بوست قناة المجتمع اليومي: أرخص الأسعار من بلاغات العملاء (20260914011000). نفس سيكريت
  // realtime_push (موجود في vault). من غير TELEGRAM_COMMUNITY_CHAT_ID بيتخطى بهدوء.
  if (req.method === "POST" && new URL(req.url).searchParams.get("job") === "community_prices") {
    if (!(await secretMatches(req.headers.get("X-Realtime-Push-Secret"), "ZAD_REALTIME_PUSH_SECRET"))) {
      return new Response("unauthorized", { status: 401 });
    }
    const communityChat = (Deno.env.get("TELEGRAM_COMMUNITY_CHAT_ID") ?? "").trim();
    if (!BOT_CONFIGURED || !communityChat) {
      console.log("[community_prices] skipped — bot or TELEGRAM_COMMUNITY_CHAT_ID not configured");
      return new Response(JSON.stringify({ ok: true, posted: false, reason: "not configured" }), { headers: { "Content-Type": "application/json" } });
    }
    try {
      const sb = createClient(SUPABASE_URL, SERVICE_ROLE_KEY);
      const days = 7;
      const byMarket = [];
      for (const m of COMMUNITY_MARKETS) {
        const { data, error } = await sb.rpc("zad_cheapest_prices", { p_currency: m.currency, p_location: null, p_days: days, p_limit: 10 });
        if (error) throw new Error(`zad_cheapest_prices ${m.currency}: ${error.message}`);
        byMarket.push({ ...m, rows: (data ?? []) as CheapestRow[] });
      }
      const post = formatCommunityPricesPost(byMarket, days);
      if (!post) {
        return new Response(JSON.stringify({ ok: true, posted: false, reason: "not enough reports" }), { headers: { "Content-Type": "application/json" } });
      }
      const res = await telegramFetch(`https://api.telegram.org/bot${BOT_TOKEN}/sendMessage`, {
        method: "POST",
        headers: { "Content-Type": "application/json" },
        body: JSON.stringify({ chat_id: communityChat, text: post }),
      });
      const ok = res.ok;
      if (!ok) console.error("[community_prices] telegram rejected:", res.status, (await res.text()).slice(0, 300));
      return new Response(JSON.stringify({ ok, posted: ok }), { status: ok ? 200 : 502, headers: { "Content-Type": "application/json" } });
    } catch (e) {
      console.error("[community_prices] failed:", e);
      return new Response(JSON.stringify({ ok: false, error: String(e) }), { status: 500 });
    }
  }

  // فحص فويس التنبيهات من غير إرسال (٢٠٢٦-٠٩-١٤): «البوت مابيبعتش فويسات». النص بيوصل (delivery.telegram
  // = delivered) والصوت بيتعمل في الخلفية بعد الرد — أي فشل هناك بيتسجل في اللوج بس. هنا نفس الخطوات
  // (TTS بصوت زاد + تحويل MP3) بجملة ثابتة، بالتوقيت والحجم. مفيش بيانات عميل ولا إرسال.
  // موسم العروض (الجمعة البيضاء، طلب المالك ٤/١١): zad-brain بيبعت أحسن العروض اللي البيت محتاجها (seasonDigest.ts).
  // سطر عنوان، وبعده كل عرض كارت لوحده: صورة (غلاف فيديو يوتيوب) أو نص، وزرار رابطه؛ وبعدهم الأكواد. كل الكلام من
  // الحقائق اللي جاية، مفيش موديل هنا. delivered = العنوان وصل؛ كارت فشل بيتسجل في اللوج بس.
  if (req.method === "POST" && new URL(req.url).searchParams.get("job") === "deals_digest") {
    if (!(await secretMatches(req.headers.get("X-Realtime-Push-Secret"), "ZAD_REALTIME_PUSH_SECRET"))) {
      return new Response("unauthorized", { status: 401 });
    }
    if (!BOT_CONFIGURED) return Response.json({ ok: false, reason: "bot not configured" }, { status: 503 });
    try {
      const { user_id, season, cards, codes } = await req.json() as { user_id?: string; season?: unknown; cards?: unknown; codes?: unknown };
      if (!user_id) return Response.json({ ok: false, reason: "missing user_id" }, { status: 400 });
      const list = (Array.isArray(cards) ? cards : []).slice(0, 4) as DigestCard[];
      const codeList = (Array.isArray(codes) ? codes : []) as DigestCode[];
      const codesMessage = digestCodesMessage(codeList);
      if (!list.length && !codesMessage) return Response.json({ ok: true, delivered: false, reason: "empty" });
      const sb = createClient(SUPABASE_URL, SERVICE_ROLE_KEY);
      const chatId = await resolveChatId(sb, user_id);
      if (chatId === null) return Response.json({ ok: true, delivered: false, reason: "not linked" });
      const top = list.length > 0 && list.every((c) => (c as { why?: unknown }).why === "top");
      await sendTelegramMessage(chatId, digestHeader(season, list.length, codesMessage?.count ?? 0, top));
      for (const card of list) {
        const caption = digestCaption(card);
        const buttons = digestButtons(card);
        const photo = digestPhoto(card);
        try {
          if (photo) await sendTelegramPhotoCard(chatId, photo, caption, buttons);
          else await sendTelegramMessage(chatId, caption, buttons.length ? buttons : undefined);
        } catch (e) {
          console.error("deals_digest: card failed:", e);
          if (photo) await sendTelegramMessage(chatId, caption, buttons.length ? buttons : undefined).catch(() => {});
        }
      }
      if (codesMessage) {
        await sendTelegramMessage(chatId, codesMessage.text, codesMessage.rows.length ? codesMessage.rows : undefined)
          .catch((e) => console.error("deals_digest: codes failed:", e));
      }
      return Response.json({ ok: true, delivered: true, cards: list.length });
    } catch (e) {
      console.error("deals_digest failed:", e);
      return Response.json({ ok: false, error: String(e) }, { status: 500 });
    }
  }

  if (req.method === "POST" && new URL(req.url).searchParams.get("job") === "voice_selftest") {
    if (!(await secretMatches(req.headers.get("X-Realtime-Push-Secret"), "ZAD_REALTIME_PUSH_SECRET"))) {
      return new Response("unauthorized", { status: 401 });
    }
    const text = alertSpeechText("", "صباح الخير يا بطل! النهارده عندك دوا الضغط الساعة تسعة، وميعاد البنك الساعة خمسة. متنساش تفطر كويس، وأنا معاك طول اليوم.", speechLimitForMoment("morning_greeting"));
    const t0 = Date.now();
    const origError = console.error;
    const errors: string[] = [];
    console.error = (...a: unknown[]) => { errors.push(a.map(String).join(" ").replace(/[^\x20-\x7E]/g, "").slice(0, 200)); origError(...a); };
    try {
      const pcm = await synthesizeAlertPcm(text, geminiKeysFromEnv(), fetch, { emotion: "warm" as VoiceEmotion, country: "EG" });
      const ttsMs = Date.now() - t0;
      if (!pcm) return Response.json({ ok: false, stage: "tts", tts_ms: ttsMs, errors });
      const t1 = Date.now();
      const mp3 = pcmToMp3(pcm);
      return Response.json({
        ok: true, keys: geminiKeysFromEnv().length, tts_ms: ttsMs, pcm_bytes: pcm.byteLength,
        audio_seconds: Math.round(pcm.byteLength / 2 / 24000), mp3_ms: Date.now() - t1, mp3_bytes: mp3.byteLength, errors,
      });
    } catch (e) {
      return Response.json({ ok: false, stage: "threw", error: String((e as Error)?.message ?? e).slice(0, 200), errors });
    } finally {
      console.error = origError;
    }
  }

  // إعادة ضبط الـwebhook: يرمي الطابور المتراكم عند تليجرام ويربط من جديد. بسيكريت
  // لأن الـGET probe تحت مفتوح للكل (verify_jwt=false على الفانكشن دي) — من غير
  // البوابة دي أي حد على النت يقدر يمسح رسايل عملاء لسه ماوصلتش.
  if (req.method === "POST" && new URL(req.url).searchParams.get("job") === "reset_webhook") {
    if (!(await secretMatches(req.headers.get("X-Realtime-Push-Secret"), "ZAD_REALTIME_PUSH_SECRET"))) {
      return new Response("unauthorized", { status: 401 });
    }
    try {
      return Response.json(await resetWebhook());
    } catch (e) {
      console.error("reset_webhook failed:", e);
      return Response.json({ ok: false, error: String(e) }, { status: 500 });
    }
  }

  // تذكرة دعم جديدة، أو رسالة محادثة حية/إغلاق (تريجرات 20261206100000). الأدمن بس، مرة واحدة لكل صف.
  const supportJob = new URL(req.url).searchParams.get("job");
  if (req.method === "POST" && (supportJob === "support_ticket" || supportJob === "support_message")) {
    if (!(await secretMatches(req.headers.get("X-Realtime-Push-Secret"), "ZAD_REALTIME_PUSH_SECRET"))) {
      return new Response("unauthorized", { status: 401 });
    }
    if (!BOT_CONFIGURED) return Response.json({ ok: false, reason: "bot not configured" }, { status: 503 });
    try {
      const { id } = await req.json() as { id?: string | number };
      if (!id) return Response.json({ ok: false, reason: "missing id" }, { status: 400 });
      const sb = createClient(SUPABASE_URL, SERVICE_ROLE_KEY);
      let admin = adminChatId(Deno.env.get("ZAD_ADMIN_CHAT_ID"));
      if (admin !== null && await resolveUserId(sb, admin)) admin = null; // شات عميل مش شات أدمن
      if (admin === null) console.warn(`[${supportJob}] no usable admin chat`);
      const delivered = supportJob === "support_ticket"
        ? await sendTicketToAdmin(sb, String(id), admin, sendTelegramMessage)
        : await relaySupportMessage(sb, Number(id), admin, sendTelegramMessage, supportPush(sb));
      return Response.json({ ok: true, delivered });
    } catch (e) {
      console.error(`${supportJob} failed:`, e);
      return Response.json({ ok: false, error: String(e) }, { status: 502 });
    }
  }

  // تنبيهات صحة النظام (zad_notify_admin، 20261010130000) — لشات الأدمن السري بس، عمرها
  // ما بتروح لشات عميل. من غير ZAD_ADMIN_CHAT_ID التنبيه بيتسجل في اللوج ومابيتبعتش.
  if (req.method === "POST" && new URL(req.url).searchParams.get("job") === "admin_alert") {
    if (!(await secretMatches(req.headers.get("X-Realtime-Push-Secret"), "ZAD_REALTIME_PUSH_SECRET"))) {
      return new Response("unauthorized", { status: 401 });
    }
    if (!BOT_CONFIGURED) {
      return new Response(JSON.stringify({ ok: false, reason: "bot not configured" }), { status: 503 });
    }
    try {
      const { title, body } = await req.json() as { title?: string; body?: string };
      if (!title || !body) {
        return new Response(JSON.stringify({ ok: false, reason: "missing title/body" }), { status: 400 });
      }
      const chatId = adminChatId(Deno.env.get("ZAD_ADMIN_CHAT_ID"));
      if (chatId === null) {
        console.warn(`[admin_alert] ZAD_ADMIN_CHAT_ID not set — not sent: ${title}`);
        return new Response(JSON.stringify({ ok: true, delivered: false, reason: "no admin chat" }), { headers: { "Content-Type": "application/json" } });
      }
      // الشات ده مربوط كشات عميل؟ يبقى مش قناة أدمن — نفس الغلطة اللي بنقفلها.
      const sb = createClient(SUPABASE_URL, SERVICE_ROLE_KEY);
      if (await resolveUserId(sb, chatId)) {
        console.error(`[admin_alert] ZAD_ADMIN_CHAT_ID is a customer chat — refused: ${title}`);
        return new Response(JSON.stringify({ ok: false, delivered: false, reason: "admin chat is a customer chat" }), { status: 409 });
      }
      await sendTelegramMessage(chatId, `${title}\n\n${body}`);
      return new Response(JSON.stringify({ ok: true, delivered: true }), { headers: { "Content-Type": "application/json" } });
    } catch (e) {
      console.error("admin_alert failed:", e);
      return new Response(JSON.stringify({ ok: false, error: String(e) }), { status: 500 });
    }
  }

  // م٥.٧: صحة البحث على الويب. مزودين واقفين أو ٩٠٪ من البحث بصفر نتيجة ⇒ تنبيه لشات الأدمن بس، مرة كل ١٢ ساعة.
  // الحالة في zad_admin_alert_log (kind='search_health').
  if (req.method === "POST" && new URL(req.url).searchParams.get("job") === "search_health") {
    if (!(await secretMatches(req.headers.get("X-Realtime-Push-Secret"), "ZAD_REALTIME_PUSH_SECRET"))) {
      return new Response("unauthorized", { status: 401 });
    }
    try {
      const sb = createClient(SUPABASE_URL, SERVICE_ROLE_KEY);
      const now = new Date();
      const [rest, log, last] = await Promise.all([
        sb.from("zad_search_source_rest").select("source,until,reason"),
        sb.from("zad_deal_search_log").select("hits,searched_at").gte("searched_at", new Date(now.getTime() - 24 * 3600_000).toISOString()).limit(2000),
        sb.from("zad_admin_alert_log").select("last_sent").eq("kind", "search_health").maybeSingle(),
      ]);
      if (rest.error || log.error || last.error) {
        console.error("[search_health] read failed:", rest.error?.message ?? log.error?.message ?? last.error?.message);
        return new Response(JSON.stringify({ ok: false, reason: "read_failed" }), { status: 500 });
      }
      const lastSent = (last.data as { last_sent?: string } | null)?.last_sent;
      const d = decideSearchAlert({
        restRows: (rest.data ?? []) as RestRow[], dealLog: (log.data ?? []) as DealLogRow[], now,
        lastAlertAt: lastSent ? new Date(lastSent) : null,
      });
      if (!d.alert) return new Response(JSON.stringify({ ok: true, alert: false, reason: d.reason }), { headers: { "Content-Type": "application/json" } });
      const chatId = adminChatId(Deno.env.get("ZAD_ADMIN_CHAT_ID"));
      if (chatId === null) {
        console.warn("[search_health] ZAD_ADMIN_CHAT_ID not set — not sent");
        return new Response(JSON.stringify({ ok: true, alert: true, delivered: false, reason: "no admin chat" }), { headers: { "Content-Type": "application/json" } });
      }
      if (await resolveUserId(sb, chatId)) {
        console.error("[search_health] ZAD_ADMIN_CHAT_ID is a customer chat — refused");
        return new Response(JSON.stringify({ ok: false, delivered: false, reason: "admin chat is a customer chat" }), { status: 409 });
      }
      await sendTelegramMessage(chatId, `صحة البحث\n\n${d.message}`);
      await sb.from("zad_admin_alert_log").upsert({ kind: "search_health", last_sent: now.toISOString() });
      return new Response(JSON.stringify({ ok: true, alert: true, delivered: true, reason: d.reason }), { headers: { "Content-Type": "application/json" } });
    } catch (e) {
      console.error("search_health failed:", e);
      return new Response(JSON.stringify({ ok: false, error: String(e) }), { status: 500 });
    }
  }

  // قراية النشرات الأسبوعية فشلت أو رجّعت صفر عروض ⇒ تنبيه لشات الأدمن بس، لما الحالة تتغير بس (flyerHealthAlert.ts).
  // الحالة (توقيع المحلات الفاشلة) في zad_admin_alert_log (kind='flyer_health', state).
  if (req.method === "POST" && new URL(req.url).searchParams.get("job") === "flyer_health") {
    if (!(await secretMatches(req.headers.get("X-Realtime-Push-Secret"), "ZAD_REALTIME_PUSH_SECRET"))) {
      return new Response("unauthorized", { status: 401 });
    }
    try {
      const sb = createClient(SUPABASE_URL, SERVICE_ROLE_KEY);
      const now = new Date();
      const [reads, last] = await Promise.all([
        sb.from("zad_flyer_reads").select("store,ok,deals,reason,read_at").gte("read_at", new Date(now.getTime() - 48 * 3600_000).toISOString()).limit(500),
        sb.from("zad_admin_alert_log").select("last_sent,state").eq("kind", "flyer_health").maybeSingle(),
      ]);
      if (reads.error || last.error) {
        console.error("[flyer_health] read failed:", reads.error?.message ?? last.error?.message);
        return new Response(JSON.stringify({ ok: false, reason: "read_failed" }), { status: 500 });
      }
      const lastState = (last.data as { state?: string | null } | null)?.state ?? null;
      const d = decideFlyerAlert({ reads: (reads.data ?? []) as FlyerReadRow[], now, lastState });
      if (!d.alert) return new Response(JSON.stringify({ ok: true, alert: false, reason: d.reason }), { headers: { "Content-Type": "application/json" } });
      const chatId = adminChatId(Deno.env.get("ZAD_ADMIN_CHAT_ID"));
      if (chatId === null) {
        console.warn("[flyer_health] ZAD_ADMIN_CHAT_ID not set — not sent");
        return new Response(JSON.stringify({ ok: true, alert: true, delivered: false, reason: "no admin chat" }), { headers: { "Content-Type": "application/json" } });
      }
      if (await resolveUserId(sb, chatId)) {
        console.error("[flyer_health] ZAD_ADMIN_CHAT_ID is a customer chat — refused");
        return new Response(JSON.stringify({ ok: false, delivered: false, reason: "admin chat is a customer chat" }), { status: 409 });
      }
      await sendTelegramMessage(chatId, `صحة النشرات\n\n${d.message}`);
      await sb.from("zad_admin_alert_log").upsert({ kind: "flyer_health", last_sent: now.toISOString(), state: d.state });
      return new Response(JSON.stringify({ ok: true, alert: true, delivered: true, reason: d.reason }), { headers: { "Content-Type": "application/json" } });
    } catch (e) {
      console.error("flyer_health failed:", e);
      return new Response(JSON.stringify({ ok: false, error: String(e) }), { status: 500 });
    }
  }

  // خبر الإصدار الجديد يتبعت تلقائي مرة واحدة بس، بعد ما الإصدار ينزل على جوجل بلاي (updateNudge.ts).
  if (req.method === "POST" && new URL(req.url).searchParams.get("job") === "release_news") {
    if (!(await secretMatches(req.headers.get("X-Realtime-Push-Secret"), "ZAD_REALTIME_PUSH_SECRET"))) {
      return new Response("unauthorized", { status: 401 });
    }
    try {
      const sb = createClient(SUPABASE_URL, SERVICE_ROLE_KEY);
      const existing = await sb.from("app_notifications").select("id").eq("dedupe_key", RELEASE_KEY).limit(1);
      if (existing.error) {
        console.error("[release_news] read failed:", existing.error.message);
        return new Response(JSON.stringify({ ok: false, reason: "read_failed" }), { status: 500 });
      }
      const already = decideReleaseNews({ alreadySent: (existing.data?.length ?? 0) > 0, live: null });
      if (already.reason === "already_sent") {
        return new Response(JSON.stringify({ ok: true, sent: false, reason: "already_sent" }), {
          headers: { "Content-Type": "application/json" },
        });
      }
      const page = await fetch(`${PLAY_PAGE}&hl=en&gl=US`, { signal: AbortSignal.timeout(20_000) });
      if (!page.ok) {
        console.error("[release_news] Play fetch failed:", page.status);
        return new Response(JSON.stringify({ ok: false, sent: false, reason: "play_fetch_failed", status: page.status }), {
          status: 502,
          headers: { "Content-Type": "application/json" },
        });
      }
      const live = liveVersion(await page.text());
      const decision = decideReleaseNews({ alreadySent: false, live });
      if (!decision.send) {
        return new Response(JSON.stringify({ ok: true, sent: false, reason: decision.reason, live }), {
          headers: { "Content-Type": "application/json" },
        });
      }
      const result = await broadcastRelease(sb);
      if (!result) {
        return new Response(JSON.stringify({ ok: false, sent: false, reason: "audience_failed" }), {
          status: 500,
          headers: { "Content-Type": "application/json" },
        });
      }
      const chatId = adminChatId(Deno.env.get("ZAD_ADMIN_CHAT_ID"));
      if (chatId === null) {
        console.warn("[release_news] ZAD_ADMIN_CHAT_ID not set — not sent");
        return new Response(JSON.stringify({ ok: true, sent: true, result, delivered: false, reason: "no admin chat" }), {
          headers: { "Content-Type": "application/json" },
        });
      }
      if (await resolveUserId(sb, chatId)) {
        console.error("[release_news] ZAD_ADMIN_CHAT_ID is a customer chat — refused");
        return new Response(JSON.stringify({ ok: false, sent: true, result, delivered: false, reason: "admin chat is a customer chat" }), {
          status: 409,
          headers: { "Content-Type": "application/json" },
        });
      }
      await sendTelegramMessage(chatId, releaseDone(result));
      return new Response(JSON.stringify({ ok: true, sent: true, result, delivered: true }), {
        headers: { "Content-Type": "application/json" },
      });
    } catch (e) {
      console.error("release_news failed:", e);
      return new Response(JSON.stringify({ ok: false, error: String(e) }), { status: 500 });
    }
  }

  // البوت بيتكلم مع كل إشعار في التطبيق (التريجر على app_notifications). إشعار واحد = رسالة واحدة:
  // الصف في zad_bot_notification_push بيتحجز الأول (المفتاح id الإشعار)، وبعدين القرار (decideNotificationPush).
  if (req.method === "POST" && new URL(req.url).searchParams.get("job") === "notification_push") {
    if (!(await secretMatches(req.headers.get("X-Realtime-Push-Secret"), "ZAD_REALTIME_PUSH_SECRET"))) {
      return new Response("unauthorized", { status: 401 });
    }
    if (!BOT_CONFIGURED) {
      return new Response(JSON.stringify({ ok: false, reason: "bot not configured" }), { status: 503 });
    }
    const reply = (o: Record<string, unknown>, status = 200) =>
      new Response(JSON.stringify(o), { status, headers: { "Content-Type": "application/json" } });
    try {
      const { notification_id, user_id, title, body } = await req.json() as {
        notification_id?: unknown; user_id?: string; title?: string; body?: string;
      };
      if (!validNotificationId(notification_id) || !user_id || !title) return reply({ ok: false, reason: "missing notification_id/user_id/title" }, 400);
      const sb = createClient(SUPABASE_URL, SERVICE_ROLE_KEY);
      const chatId = await resolveChatId(sb, user_id);
      if (chatId === null) return reply({ ok: true, delivered: false, reason: "not linked" });

      const claim = await sb.from("zad_bot_notification_push")
        .insert({ notification_id, user_id, status: "skipped", reason: "pending" });
      const alreadyClaimed = claim.error?.code === "23505";
      if (claim.error && !alreadyClaimed) throw new Error(`claim failed: ${claim.error.message}`);

      const nowMs = Date.now();
      const decision = decideNotificationPush(await pushContext(sb, user_id, alreadyClaimed, nowMs), nowMs, title);
      if (!decision.send) {
        if (!alreadyClaimed) await sb.from("zad_bot_notification_push").update({ reason: decision.reason }).eq("notification_id", notification_id);
        return reply({ ok: true, delivered: false, reason: decision.reason });
      }
      if (!await attentionTake(sb, user_id, "telegram_notification", isPlanWelcome(title), { title: String(title ?? "") })) {
        await sb.from("zad_bot_notification_push").update({ reason: "attention_cap" }).eq("notification_id", notification_id);
        return reply({ ok: true, delivered: false, reason: "attention_cap" });
      }
      await sendTelegramMessage(chatId, notificationText(title, body ?? ""));
      await sb.from("zad_bot_notification_push").update({ status: "sent", reason: null, sent_at: new Date().toISOString() }).eq("notification_id", notification_id);
      return reply({ ok: true, delivered: true });
    } catch (e) {
      console.error("notification_push failed:", e);
      return reply({ ok: false, error: String(e) }, 500);
    }
  }

  // م٥.٧: أعطال الكرونات (فشل أو تأخير)، ومهام الطابور الفاشلة ومفاتيح الوقف لما تتوصل (_shared/opsAlert.ts) ⇒ تنبيه لشات الأدمن بس، مرة كل ٦ ساعات.
  // الحالة في zad_admin_alert_log (kind='ops_alert').
  if (req.method === "POST" && new URL(req.url).searchParams.get("job") === "ops_alert") {
    if (!(await secretMatches(req.headers.get("X-Realtime-Push-Secret"), "ZAD_REALTIME_PUSH_SECRET"))) {
      return new Response("unauthorized", { status: 401 });
    }
    try {
      const sb = createClient(SUPABASE_URL, SERVICE_ROLE_KEY);
      const now = new Date();
      const [health, log, http, budget] = await Promise.all([
        sb.rpc("zad_diag_cron_health"),
        sb.from("zad_admin_alert_log").select("kind,last_sent,state"),
        sb.rpc("zad_diag_http_calls"),
        sb.rpc("zad_google_budget_status"),
        logServerLoad(SUPABASE_URL, SERVICE_ROLE_KEY),
      ]);
      // Without the log there is no cooldown, so nothing is sent. Any other failed read is itself a fault to report.
      if (log.error) {
        console.error("[ops_alert] read failed:", log.error.message);
        return new Response(JSON.stringify({ ok: false, reason: "read_failed" }), { status: 500 });
      }
      const alertLog = (log.data ?? []) as AlertLogRow[];
      const rowOf = (kind: string) => alertLog.find((r) => r.kind === kind);
      const lastSent = rowOf("ops_alert")?.last_sent;
      const lastBudget = rowOf("budget_alert")?.last_sent;
      const budgetDue = !lastBudget || now.getTime() - Date.parse(lastBudget) > 24 * 3600_000;
      const crons = ((health.data as { jobs?: CronJobRow[] } | null)?.jobs ?? []);
      const vf = rowOf("voice_fallback");
      let vfState: { via?: string; why?: string } = {};
      try { vfState = JSON.parse(vf?.state ?? "{}"); } catch { /* state مش JSON ⇒ العطل العام */ }
      const voiceFallback = vf?.last_sent ? { at: vf.last_sent, via: vfState.via, why: vfState.why } : null;
      const d = decideOpsAlert({
        crons, voiceFallback, alertLog, now,
        http: http.data as HttpCalls | null,
        budget: budgetDue ? budget.data as BudgetStatus | null : null,
        healthError: health.error?.message ?? http.error?.message ?? budget.error?.message ?? null,
        lastAlertAt: lastSent ? new Date(lastSent) : null,
      });
      if (!d.alert) return new Response(JSON.stringify({ ok: true, alert: false, reason: d.reason }), { headers: { "Content-Type": "application/json" } });
      const chatId = adminChatId(Deno.env.get("ZAD_ADMIN_CHAT_ID"));
      if (chatId === null) {
        console.warn("[ops_alert] ZAD_ADMIN_CHAT_ID not set — not sent");
        return new Response(JSON.stringify({ ok: true, alert: true, delivered: false, reason: "no admin chat" }), { headers: { "Content-Type": "application/json" } });
      }
      if (await resolveUserId(sb, chatId)) {
        console.error("[ops_alert] ZAD_ADMIN_CHAT_ID is a customer chat — refused");
        return new Response(JSON.stringify({ ok: false, delivered: false, reason: "admin chat is a customer chat" }), { status: 409 });
      }
      await sendTelegramMessage(chatId, `أعطال\n\n${d.message}`);
      await sb.from("zad_admin_alert_log").upsert({ kind: "ops_alert", last_sent: now.toISOString() });
      if (d.reason.includes("budget")) await sb.from("zad_admin_alert_log").upsert({ kind: "budget_alert", last_sent: now.toISOString() });
      return new Response(JSON.stringify({ ok: true, alert: true, delivered: true, reason: d.reason }), { headers: { "Content-Type": "application/json" } });
    } catch (e) {
      console.error("ops_alert failed:", e);
      return new Response(JSON.stringify({ ok: false, error: String(e) }), { status: 500 });
    }
  }

  // P3.5: تقرير تغطية نطاق التوقعات للمالك، مرة في الأسبوع (_shared/forecastReport.ts). لشات الأدمن بس.
  if (req.method === "POST" && new URL(req.url).searchParams.get("job") === "forecast_report") {
    if (!(await secretMatches(req.headers.get("X-Realtime-Push-Secret"), "ZAD_REALTIME_PUSH_SECRET"))) {
      return new Response("unauthorized", { status: 401 });
    }
    try {
      const sb = createClient(SUPABASE_URL, SERVICE_ROLE_KEY);
      const now = new Date();
      const [cov, last] = await Promise.all([
        sb.rpc("zad_forecast_range_coverage"),
        sb.from("zad_admin_alert_log").select("last_sent").eq("kind", "forecast_report").maybeSingle(),
      ]);
      if (cov.error || last.error) {
        console.error("[forecast_report] read failed:", cov.error?.message ?? last.error?.message);
        return new Response(JSON.stringify({ ok: false, reason: "read_failed" }), { status: 500 });
      }
      const lastSent = (last.data as { last_sent?: string } | null)?.last_sent;
      const d = decideForecastReport(cov.data as CoverageReport | null, now, lastSent ? new Date(lastSent) : null);
      if (!d.send) return new Response(JSON.stringify({ ok: true, sent: false, reason: d.reason }), { headers: { "Content-Type": "application/json" } });
      const chatId = adminChatId(Deno.env.get("ZAD_ADMIN_CHAT_ID"));
      if (chatId === null) return new Response(JSON.stringify({ ok: true, sent: false, reason: "no admin chat" }), { headers: { "Content-Type": "application/json" } });
      if (await resolveUserId(sb, chatId)) {
        console.error("[forecast_report] ZAD_ADMIN_CHAT_ID is a customer chat — refused");
        return new Response(JSON.stringify({ ok: false, sent: false, reason: "admin chat is a customer chat" }), { status: 409 });
      }
      await sendTelegramMessage(chatId, d.message);
      await sb.from("zad_admin_alert_log").upsert({ kind: "forecast_report", last_sent: now.toISOString() });
      return new Response(JSON.stringify({ ok: true, sent: true }), { headers: { "Content-Type": "application/json" } });
    } catch (e) {
      console.error("forecast_report failed:", e);
      return new Response(JSON.stringify({ ok: false, error: String(e) }), { status: 500 });
    }
  }

  if (req.method === "POST" && new URL(req.url).searchParams.get("job") === "realtime_push") {
    if (!(await secretMatches(req.headers.get("X-Realtime-Push-Secret"), "ZAD_REALTIME_PUSH_SECRET"))) {
      return new Response("unauthorized", { status: 401 });
    }
    if (!BOT_CONFIGURED) {
      return new Response(JSON.stringify({ ok: false, reason: "bot not configured" }), { status: 503 });
    }
    try {
      const payload = await req.json();
      const { user_id, title, body, dismiss_task_id, speech, appointment_moment_id, appointment_child, sos_moment_id, dose_moment_id, close_day_moment_id, salary_moment_id, deal_moment_id, map_url, amazon_links, pet_need, life_event_id, life_event_offer, life_event_link, errand_id } = payload as {
        // اختياري: طلب من العيلة — معرّف صف zad_agent_handoffs، بيتحوّل لـ[هعملها] [مش هقدر].
        errand_id?: string;
        // اختياري: حدث حياة (٢.٨) — زرار الرابط و[سجّله وفكّرني] [لأ] لو فيه ميعاد جاي.
        life_event_id?: string; life_event_offer?: boolean; life_event_link?: unknown;
        user_id?: string; title?: string; body?: string; dismiss_task_id?: string;
        // اختياري: نداء الرفيق — أزراره بتفتح التطبيق (petCallKeyboard) بدل أزرار الرفض.
        pet_need?: string;
        // اختياري: كلام الفويس لو مختلف عن نص الرسالة (كلام بلهجة وإحساس بدل عنوان وأرقام).
        speech?: string;
        // اختياري: تنبيه جرعة — معرّف صف zad_voice_moments، بيتحوّل لزرار «أخدت الجرعة».
        dose_moment_id?: string;
        // اختياري: «رحت الموعد؟» — معرّف اللحظة، بيتحوّل لزرار «أيوه رحت».
        appointment_moment_id?: string;
        appointment_child?: boolean;
        // اختياري: نداء طوارئ محدش أكده — معرّف اللحظة، بيتحوّل لزرار تأكيد.
        sos_moment_id?: string;
        // اختياري: «اقفل يومك» — معرّف اللحظة، بيتحوّل لأزرارها الـ٣.
        close_day_moment_id?: string;
        // اختياري: «ده المرتب؟» — معرّف اللحظة، بيتحوّل لزرارين.
        salary_moment_id?: string;
        // اختياري: تحية صبح فيها عرض — معرّف اللحظة، بيتحوّل لـ[ضيفه لقايمتي] [مش مهتم].
        deal_moment_id?: string;
        // اختياري: رسالة محل — رابط خرايط المحل، بيبقى زرار فوق أزرار الرفض.
        map_url?: string;
        // اختياري: صنف ضروري خلص — لينكات أمازون، كل واحد زرار «🛒 … على أمازون».
        amazon_links?: unknown;
      };
      if (!user_id || !title || !body) {
        return new Response(JSON.stringify({ ok: false, reason: "missing user_id/title/body" }), { status: 400 });
      }
      const sb = createClient(SUPABASE_URL, SERVICE_ROLE_KEY);
      const chatId = await resolveChatId(sb, user_id);
      if (chatId === null) {
        return new Response(JSON.stringify({ ok: true, delivered: false, reason: "not linked" }), { headers: { "Content-Type": "application/json" } });
      }
      // 4.2: القايمة الواحدة. التنبيه الحرج (فويس أو لحظة مستعجلة) بيعدّي، والمتحسب قبل كده مابيتحسبش تاني.
      const pl = payload as { voice?: boolean; moment?: string; attention_counted?: boolean };
      if (!pl.attention_counted && !await attentionTake(sb, user_id, "telegram_push", pl.voice === true || URGENT_PUSH_MOMENTS.has(pl.moment ?? ""), { ...attentionMeta(pl.moment), title: String(title) })) {
        return new Response(JSON.stringify({ ok: true, delivered: false, reason: "attention_cap" }), { headers: { "Content-Type": "application/json" } });
      }
      // Worded for the account: explicit `typed` goes through wordNotice; untyped SQL payloads still get Arabic currency words and Gulf wording with user titles protected.
      const { typed } = payload as { typed?: unknown };
      const dialect = await accountDialect(sb, user_id);
      const protectedTyped = Array.isArray(typed) ? (typed as unknown[]).map(String) : undefined;
      const say = (text: string) => localizeRealtimePush(text, dialect, protectedTyped);
      const saidTitle = say(title);
      const saidBody = say(body);
      // اختياري: لو الرسالة مبادرة من مهمة استباقية، بتاخد أزرار رفض (pd:<task>). تريجرات
      // الداتابيز مابتبعتش الحقل ده، فرسايلهم بتفضل زي ما هي من غير أزرار.
      // تنبيه جرعة بيكسب على زرار الرفض: الأهم إن العميل يقدر يسجّل إنه خدها بضغطة
      // واحدة من غير ما يعدّي على فهم الموديل للكلام (سبب «بيشكرني ومابيسجلش»).
      const mapRow = mapButtonRow(map_url);
      const amazonRows = amazonButtonRows(amazon_links, (u) => amazonOpenUrl(SUPABASE_URL, u));
      const validTask = !!dismiss_task_id && /^[0-9a-fA-F-]{36}$/.test(dismiss_task_id);
      const petRows = validTask && (pet_need === "hungry" || pet_need === "thirsty")
        ? petCallKeyboard(pet_need, SUPABASE_URL)
        : [];
      // «قراءة البنك وقفت»: زرار يفتح شاشة التفعيل في التطبيق.
      const bankRow = pl.moment === "listener_gap_alert" ? bankFixRow(SUPABASE_URL) : null;
      const dismissRows = validTask && !petRows.length ? proactiveDismissKeyboard(dismiss_task_id!) : [];
      // «اتعلمت إن» (٥.٢): الملخص الأسبوعي اللي قال نمط بياخد «صح / مش صح» فوق أزرار الرفض. فشل القراية = من غيرهم.
      const learningRows = dismissRows.length ? await learningRowsForTask(sb, user_id, dismiss_task_id!) : [];
      // مراجعة الذاكرة (٥.٣): الملاحظات مترقّمة تحت الرسالة وزرارين لكل واحدة — النص من الجدول، مش من الموديل.
      const memoryChecks = dismissRows.length ? await memoryChecksForTask(sb, user_id, dismiss_task_id!) : [];
      const memoryBlock = memoryChecks.length ? memoryCheckBlock(memoryChecks) : null;
      // تجربة الأسبوعين (٥.٤): السلوك والأرقام من الجدول تحت الرسالة، وزرارين المرحلة.
      const habitTrial = dismissRows.length ? await habitTrialForTask(sb, user_id, dismiss_task_id!) : null;
      const habitBlock = habitTrial ? habitTrialBlock(habitTrial) : null;
      const closeDay = !dose_moment_id && close_day_moment_id && /^[0-9a-fA-F-]{36}$/.test(close_day_moment_id);
      // رسالة الليل الواحدة (ZAD_PLAN ١.٥): «اقفل يومك» بتشيل أسئلة المخزون بأزرارها، بنفس حراس
      // السؤال لوحده. فشل أي حاجة هنا = القفلة لوحدها، والسؤال الاحتياطي مابيطلعش الليلة دي.
      let nightQuestions: { text: string; rows: InlineKeyboardButton[][]; items: string[] } | null = null;
      if (closeDay) {
        try {
          const night = await nightCheckin(sb, user_id);
          const prompts = night ? await insertCheckinPrompts(sb, user_id, night.candidates) : [];
          if (night && prompts.length > 0) {
            nightQuestions = {
              text: checkInBundleMessage(
                prompts.map((p) => isolate(p.label)), night.plan === "ask_with_note",
                prompts.length === 1 ? night.candidates.find((c) => c.item_name === prompts[0].item_name)?.why : null,
              ),
              rows: checkInBundleKeyboard(prompts, night.plan === "ask_with_note"),
              items: prompts.map((p) => p.item_name),
            };
          }
        } catch (e) {
          console.error("realtime_push: night questions failed:", e);
        }
      }
      // عرض الصبح (ZAD_PLAN ٤.٢٠): رابط العرض زرار فوق «ضيفه / مش مهتم»، وصورته قبل الرسالة لو ليه صورة (فيديو يوتيوب).
      // المصدر من صف اللحظة نفسها بملكية العميل؛ فشل القراية = الرسالة بأزرارها من غير رابط.
      const dealSource: { row: InlineKeyboardButton[] | null; photo: string | null; caption: string } = { row: null, photo: null, caption: "" };
      if (!dose_moment_id && !closeDay && !salary_moment_id && deal_moment_id && /^[0-9a-fA-F-]{36}$/.test(deal_moment_id)) {
        const { data: moment, error: momentErr } = await sb.from("zad_voice_moments")
          .select("facts").eq("id", deal_moment_id).eq("user_id", user_id).maybeSingle();
        if (momentErr) console.error("realtime_push: deal source lookup failed:", momentErr.message);
        const deal = (moment as { facts?: { taste_deal?: { item?: unknown; store?: unknown; source?: { kind?: unknown; url?: unknown } } } } | null)
          ?.facts?.taste_deal;
        dealSource.row = dealSourceRow(deal?.source);
        dealSource.photo = dealPhotoUrl(deal?.source, FLYER_PREFIX);
        dealSource.caption = `${String(deal?.item ?? "")}${deal?.store ? ` — ${String(deal.store)}` : ""}`;
      }
      const lifeRows = life_event_id && /^[0-9a-fA-F-]{36}$/.test(life_event_id)
        ? lifeEventKeyboard(life_event_id, life_event_offer === true, life_event_link)
        : [];
      let errandRows: InlineKeyboardButton[][] = [];
      if (errand_id && /^[0-9a-fA-F-]{36}$/.test(errand_id)) {
        const { data: erData, error: erErr } = await sb.from("zad_agent_handoffs")
          .select("status,to_user_id,from_user_id,family_id,house_amount")
          .eq("id", errand_id).eq("handoff_kind", "errand").maybeSingle();
        if (erErr) {
          console.error("realtime_push: errand read failed:", erErr.message); // من غير كيبورد: مانخمّنش الحالة
        } else if (erData) {
          const erRow = erData as {
            status: string; to_user_id: string; from_user_id: string; family_id: string; house_amount: number | string | null;
          };
          let role: ErrandRole | null = null;
          if (erRow.to_user_id === user_id) {
            role = "runner";
          } else if (erRow.status === "awaiting_approval") {
            const { data: respRows } = await sb.from("zad_family_responsibilities")
              .select("max_amount,ends_at")
              .eq("family_id", erRow.family_id).eq("user_id", user_id).eq("domain", "house_money")
              .is("subject_user", null).is("revoked_at", null);
            const now = Date.now();
            const need = Number(erRow.house_amount ?? 0);
            const canApprove = ((respRows ?? []) as Array<{ max_amount: number | string | null; ends_at: string | null }>)
              .some((r) => (!r.ends_at || Date.parse(r.ends_at) > now) && (r.max_amount == null || Number(r.max_amount) >= need));
            role = canApprove ? "approver" : (erRow.from_user_id === user_id ? "asker" : null);
          } else if (erRow.from_user_id === user_id) {
            role = "asker";
          }
          if (role) {
            errandRows = errandKeyboard(errand_id, { status: erRow.status, role }).inline_keyboard;
          }
        }
      }
      // A bill reminder answers with «دفعته» / «لسه»; of the refusal buttons only «بلاش النوع ده» stays.
      const billRows = billKeyboard(payloadBills((payload as { bills?: unknown }).bills), dialect);
      const keyboard = billRows.length
        ? [...billRows, ...(validTask ? [[proactiveDismissKeyboard(dismiss_task_id!)[1][1]]] : [])]
        : lifeRows.length
        ? lifeRows
        : errandRows.length
        ? errandRows
        : appointment_moment_id && /^[0-9a-fA-F-]{36}$/.test(appointment_moment_id)
        ? appointmentCheckKeyboard(appointment_moment_id, appointment_child === true)
        : sos_moment_id && /^[0-9a-fA-F-]{36}$/.test(sos_moment_id)
        ? sosAckKeyboard(sos_moment_id)
        : dose_moment_id && /^[0-9a-fA-F-]{36}$/.test(dose_moment_id)
        ? doseKeyboard(dose_moment_id)
        : closeDay
        ? [...closeDayKeyboard(close_day_moment_id!), ...(nightQuestions?.rows ?? [])]
        : salary_moment_id && /^[0-9a-fA-F-]{36}$/.test(salary_moment_id)
        ? salaryKeyboard(salary_moment_id)
        : deal_moment_id && /^[0-9a-fA-F-]{36}$/.test(deal_moment_id)
        ? [...(dealSource.row ? [dealSource.row] : []), ...dealKeyboard(deal_moment_id)]
        : petRows.length
        ? petRows
        : mapRow || amazonRows.length || dismissRows.length || bankRow
        ? [...(bankRow ? [bankRow] : []), ...(mapRow ? [mapRow] : []), ...amazonRows, ...learningRows, ...(memoryBlock?.rows ?? []), ...(habitBlock?.rows ?? []), ...dismissRows]
        : undefined;
      const shown = [saidBody, memoryBlock?.text, habitBlock?.text].filter(Boolean).join("\n\n");
      if (dealSource.photo) {
        await sendTelegramPhoto(chatId, dealSource.photo, dealSource.caption)
          .catch((e) => console.error("realtime_push: deal photo failed:", e));
      }
      await sendTelegramMessage(chatId, nightMessage(`${saidTitle}\n\n${shown}`, nightQuestions?.text ?? null), keyboard);
      if (nightQuestions) await recordCheckinTurn(sb, user_id, nightQuestions.items);
      // تنبيه حرج (اللي بعته قال voice:true): فويس بصوت زاد بعد النص، في الخلفية.
      const voice = wantsVoice(payload);
      if (voice) {
        runInBackground(deliverVoiceAlert(sb, user_id, chatId, saidTitle, saidBody, alertEmotion(payload, `${title} ${body}`), typeof speech === "string" ? say(speech) : undefined, (payload as { moment?: unknown }).moment));
      }
      return new Response(JSON.stringify({ ok: true, delivered: true, voice: voice ? "queued" : "none" }), { headers: { "Content-Type": "application/json" } });
    } catch (e) {
      console.error("realtime_push failed:", e);
      return new Response(JSON.stringify({ ok: false, error: String(e) }), { status: 500 });
    }
  }

  // The parser could not recover a usable amount, so there is no safe structured proposal
  // yet. Telegram asks for the missing amount/direction in free text; the normal chat agent
  // will parse that reply and still require its usual financial confirmation.
  if (req.method === "POST" && new URL(req.url).searchParams.get("job") === "review_notification") {
    if (!(await secretMatches(req.headers.get("X-Confirm-Transaction-Secret"), "ZAD_CONFIRM_TRANSACTION_SECRET"))) {
      return new Response("unauthorized", { status: 401 });
    }
    if (!BOT_CONFIGURED) {
      return new Response(JSON.stringify({ ok: false, reason: "bot not configured" }), { status: 503 });
    }
    try {
      const { user_id, ingest_event_id } = await req.json() as { user_id?: string; ingest_event_id?: string };
      if (!user_id || !ingest_event_id) {
        return new Response(JSON.stringify({ ok: false, reason: "missing user_id/ingest_event_id" }), { status: 400 });
      }
      const sb = createClient(SUPABASE_URL, SERVICE_ROLE_KEY);
      const chatId = await resolveChatId(sb, user_id);
      if (chatId === null) {
        return new Response(JSON.stringify({ ok: true, delivered: false, reason: "not linked" }), {
          headers: { "Content-Type": "application/json" },
        });
      }

      const { data: event, error } = await sb.from("zad_notification_ingest_events")
        .select("id,user_id,status,package_name,title,body")
        .eq("id", ingest_event_id)
        .eq("user_id", user_id)
        .maybeSingle();
      const row = event as {
        status: string; package_name: string; title: string | null; body: string;
      } | null;
      if (error || !row) {
        console.error("review_notification event fetch failed:", error?.message ?? "not found");
        return new Response(JSON.stringify({ ok: false, reason: "notification not found" }), { status: 404 });
      }
      if (row.status !== "received" && row.status !== "ambiguous") {
        return new Response(JSON.stringify({ ok: true, delivered: false, reason: "already resolved" }), {
          headers: { "Content-Type": "application/json" },
        });
      }

      await sendTelegramMessage(chatId, clampForTelegram(notificationReviewMessage({
        packageName: sanitizeName(row.package_name),
        title: row.title ? sanitizeName(row.title) : null,
        body: sanitizeName(row.body),
      })), notificationReviewKeyboard(ingest_event_id));
      return new Response(JSON.stringify({ ok: true, delivered: true }), {
        headers: { "Content-Type": "application/json" },
      });
    } catch (e) {
      console.error("review_notification failed:", e);
      return new Response(JSON.stringify({ ok: false, error: String(e) }), { status: 500 });
    }
  }

  // A bank notification proposal already exists in the database. This endpoint only
  // resolves the linked chat and renders that same proposal; it never copies the amount
  // into a second pending table, so app and Telegram cannot disagree.
  if (req.method === "POST" && new URL(req.url).searchParams.get("job") === "confirm_transaction") {
    if (!(await secretMatches(req.headers.get("X-Confirm-Transaction-Secret"), "ZAD_CONFIRM_TRANSACTION_SECRET"))) {
      return new Response("unauthorized", { status: 401 });
    }
    if (!BOT_CONFIGURED) {
      return new Response(JSON.stringify({ ok: false, reason: "bot not configured" }), { status: 503 });
    }
    try {
      const { user_id, proposal_id } = await req.json() as { user_id?: string; proposal_id?: string };
      if (!user_id || !proposal_id) {
        return new Response(JSON.stringify({ ok: false, reason: "missing user_id/proposal_id" }), { status: 400 });
      }
      const sb = createClient(SUPABASE_URL, SERVICE_ROLE_KEY);
      const chatId = await resolveChatId(sb, user_id);
      if (chatId === null) {
        return new Response(JSON.stringify({ ok: true, delivered: false, reason: "not linked" }), {
          headers: { "Content-Type": "application/json" },
        });
      }

      const { data: proposal, error } = await sb.from("zad_transaction_proposals")
        .select("id,user_id,status,txn_kind,amount,title,category,currency,merchant_name,bank_name")
        .eq("id", proposal_id)
        .eq("user_id", user_id)
        .maybeSingle();
      const row = proposal as {
        id: string; status: "needs_classification" | "awaiting_confirmation" | "posted" | "rejected" | "expired";
        txn_kind: string | null; amount: number; title: string; category: string | null;
        currency: string | null; merchant_name: string | null; bank_name: string | null;
      } | null;
      if (error || !row) {
        console.error("confirm_transaction proposal fetch failed:", error?.message ?? "not found");
        return new Response(JSON.stringify({ ok: false, reason: "proposal not found" }), { status: 404 });
      }
      if (row.status !== "needs_classification" && row.status !== "awaiting_confirmation") {
        return new Response(JSON.stringify({ ok: true, delivered: false, reason: "already resolved" }), {
          headers: { "Content-Type": "application/json" },
        });
      }

      // إشعار بنفس مبلغ إشعار تاني خلال ربع ساعة: السؤال نفسه بيتغير لـ"هل دي نفس المعاملة؟"
      // بدل "أكد؟" — من غير كده العميل بيشوف رسالتين تأكيد لنفس الدفعة ويأكد الاتنين.
      if (await sendDuplicateProposalQuestion(sb, chatId, user_id, row.id)) {
        return new Response(JSON.stringify({ ok: true, delivered: true, kind: "duplicate_question" }), {
          headers: { "Content-Type": "application/json" },
        });
      }

      const { data: u } = await sb.from("zad_users").select("currency").eq("id", user_id).maybeSingle();
      const cur = row.currency || (u as { currency?: string } | null)?.currency || "غير معروف";
      const source = row.merchant_name || row.bank_name;
      const direction = row.status === "needs_classification"
        ? "مش واضح دي مصروف ولا دخل ولا تحويل"
        : row.txn_kind === "income" ? "دخل متوقع" : row.txn_kind === "transfer" ? "تحويل متوقع" : "مصروف متوقع";
      const text = [
        `حركة بنكية: ${isolate(money(row.amount, cur))}`,
        isolate(sanitizeName(row.title)),
        source ? `المصدر: ${isolate(sanitizeName(source))}` : "",
        direction,
        "راجعها قبل ما تأثر على الرصيد.",
      ].filter(Boolean).join("\n");

      const dialect = await accountDialect(sb, user_id);
      await sendTelegramMessage(chatId, clampForTelegram(localizeRealtimePush(text, dialect)), transactionProposalKeyboard(row.id, row.status, row.txn_kind));
      return new Response(JSON.stringify({ ok: true, delivered: true }), {
        headers: { "Content-Type": "application/json" },
      });
    } catch (e) {
      console.error("confirm_transaction failed:", e);
      return new Response(JSON.stringify({ ok: false, error: String(e) }), { status: 500 });
    }
  }

  // Real-time check-in — fired by a Postgres trigger (zad_inventory AFTER UPDATE) the
  // instant an item crosses into low-stock/predicted-depletion territory, instead of
  // waiting for runDailyCheckins' once-a-day pass. Reuses the exact same prompt-sending
  // path and daily budget as the cron job — this is not a second, unlimited channel.
  if (req.method === "POST" && new URL(req.url).searchParams.get("job") === "live_checkin") {
    if (!(await secretMatches(req.headers.get("X-Live-Checkin-Secret"), "ZAD_LIVE_CHECKIN_SECRET"))) {
      return new Response("unauthorized", { status: 401 });
    }
    if (!BOT_CONFIGURED) {
      return new Response(JSON.stringify({ ok: false, reason: "bot not configured" }), { status: 503 });
    }
    try {
      const { user_id, item_name, quantity } = await req.json() as { user_id?: string; item_name?: string; quantity?: number };
      if (!user_id || !item_name || typeof quantity !== "number") {
        return new Response(JSON.stringify({ ok: false, reason: "missing user_id/item_name/quantity" }), { status: 400 });
      }
      const sb = createClient(SUPABASE_URL, SERVICE_ROLE_KEY);
      const chatId = await resolveChatId(sb, user_id);
      if (chatId === null) {
        return new Response(JSON.stringify({ ok: true, delivered: false, reason: "not linked" }), { headers: { "Content-Type": "application/json" } });
      }
      // حاجة على فترات (الرنجة كل شهرين، ZAD_PLAN ٣.١٠): «لسه عندك؟» عليها إزعاج مش مساعدة. لو السؤال
      // نفسه فشل، السؤال بيتبعت زي الأول.
      const { data: occasional, error: occErr } = await sb.rpc("zad_item_is_occasional", { p_user: user_id, p_item: item_name });
      if (occErr) console.error("live_checkin: occasional check failed:", occErr.message);
      if (occasional === true) {
        return new Response(JSON.stringify({ ok: true, delivered: false, reason: "occasional item" }), { headers: { "Content-Type": "application/json" } });
      }
      const alreadySentToday = await checkinsSentToday(sb, user_id);
      if (alreadySentToday >= MAX_CHECKINS_PER_USER_PER_DAY) {
        return new Response(JSON.stringify({ ok: true, delivered: false, reason: "daily budget spent" }), { headers: { "Content-Type": "application/json" } });
      }
      // م٣.٣: نفس بوابة الأسبوع بتاعة سؤال الليل. فشل القراية = مايسألش.
      const { data: lastPrompt, error: lastErr } = await sb.from("telegram_checkin_prompts").select("sent_at")
        .eq("user_id", user_id).order("sent_at", { ascending: false }).limit(1).maybeSingle();
      if (lastErr || weeklyGateClosed(lastAskedDaysAgo((lastPrompt as { sent_at?: string | null } | null)?.sent_at, Date.now()))) {
        return new Response(JSON.stringify({ ok: true, delivered: false, reason: "weekly question already asked" }), { headers: { "Content-Type": "application/json" } });
      }
      const { data: existingPending } = await sb.from("telegram_checkin_prompts")
        .select("id").eq("user_id", user_id).eq("item_name", item_name).eq("status", "pending").maybeSingle();
      if (existingPending) {
        return new Response(JSON.stringify({ ok: true, delivered: false, reason: "already pending" }), { headers: { "Content-Type": "application/json" } });
      }
      const { data: unitRow } = await sb.from("zad_inventory").select("unit")
        .eq("user_id", user_id).eq("item_name", item_name).limit(1).maybeSingle();
      const unit = (unitRow as { unit?: string | null } | null)?.unit ?? null;
      const delivered = await sendCheckInPrompt(sb, user_id, chatId, item_name, quantity, unit);
      return new Response(JSON.stringify({ ok: true, delivered }), { headers: { "Content-Type": "application/json" } });
    } catch (e) {
      console.error("live_checkin failed:", e);
      return new Response(JSON.stringify({ ok: false, error: String(e) }), { status: 500 });
    }
  }

  if (!BOT_CONFIGURED) {
    // Fail loudly rather than 500-ing opaquely: Telegram retries on 5xx, and a retry
    // loop against a misconfigured project helps nobody.
    return new Response("bot not configured", { status: 503 });
  }

  // ── الحارس: مين يدخل لفة الوكيل أصلاً (٢٠٢٦-٠٩-١٩) ────────────────────────
  // أول حاجة بعد التحقق من الإعداد، وقبل grammY وقبل أي نداء ذكاء اصطناعي.
  // بيرجّع 200 دايماً للمرفوض — 4xx/5xx بيخلي تليجرام يعيد التسليم، وده بالظبط
  // اللي بنحاول نوقفه.
  //
  // الجسم بيتقرا مرة واحدة هنا وبيتبني منه Request جديد لـgrammY: `req.json()`
  // بيستهلك الـbody ومينفعش يتقرا تاني.
  // التحقق من سر الـwebhook **قبل** أي قراية أو كتابة. grammY بيتحقق منه برضه، بس
  // بعد ما الحارس تحت يكون كتب صف حجز في الداتابيز — يعني أي حد على النت كان يقدر
  // يضخّم `telegram_processed_updates` بطلبات مزوّرة. تليجرام بيبعت الهيدر ده مع كل
  // تحديث لأن setWebhook بيتسجّل بـsecret_token (شوف ensureWebhook فوق).
  if (req.headers.get("X-Telegram-Bot-Api-Secret-Token") !== WEBHOOK_SECRET) {
    console.error("[guard] webhook secret mismatch — rejected");
    return new Response("unauthorized", { status: 401 });
  }

  let update: UpdateEnvelope;
  let rawBody: string;
  try {
    rawBody = await req.text();
    update = JSON.parse(rawBody) as UpdateEnvelope;
  } catch {
    // جسم مش JSON مش تحديث تليجرام — مالوش لازمة يوصل grammY.
    return new Response("OK", { status: 200 });
  }

  if (!isHumanUpdate(update)) {
    console.log("[guard] dropped non-human update", JSON.stringify({
      update_id: update?.update_id,
      kind: update?.message ? "message" : update?.callback_query ? "callback_query" : "other",
      is_bot: update?.message?.from?.is_bot ?? update?.callback_query?.from?.is_bot ?? null,
    }));
    return new Response("OK", { status: 200 });
  }

  // الشات الخاص بس: جروب أو قناة = صمت تام، قبل حتى حجز التحديث في الداتابيز. الاستثناء شات الأدمن (adminRoute).
  if (!isPrivateUpdate(update) && !isAdminUpdate(update, adminChatId(Deno.env.get("ZAD_ADMIN_CHAT_ID")))) {
    return new Response("OK", { status: 200 });
  }

  const dedupeClient = createClient(SUPABASE_URL, SERVICE_ROLE_KEY);
  if (!(await claimUpdate(dedupeClient, update.update_id))) {
    return new Response("OK", { status: 200 });
  }

  try {
    // Request جديدة بنفس الطريقة والهيدرز (grammY بيتحقق من secret_token منها)
    // وبجسم مقرووء تاني.
    return await handleUpdate(new Request(req.url, { method: req.method, headers: req.headers, body: rawBody }));
  } catch (e) {
    console.error("zad-telegram-bot error:", e);
    // 500 هنا = تليجرام يعيد التسليم = نفس اللفة تتنفذ تاني. الحجز فوق بيمنع كده
    // برضه، بس الأنضف إننا نقر بالاستلام: الخطأ متسجل في اللوج ومحدش بيستفيد من
    // إعادة محاولة نداء موديل وقع.
    return new Response("OK", { status: 200 });
  }
});
