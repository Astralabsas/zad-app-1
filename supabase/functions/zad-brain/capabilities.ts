import { CHAT_TOOLS } from "./chatTools.ts";
import { TOOLS } from "./toolDefs.ts";
import { CHILD_BLOCKED_TOOLS, MUTATING_TOOLS } from "./validators.ts";

export interface Capability {
  name: string;
  when: string;
  writes: boolean;
  childAllowed: boolean;
  where: readonly Channel[];
  /** "free": our own DB only. "external": calls an outside service (quota or money per call). */
  cost: "free" | "external";
}

// shortcut: hand-kept list of tools that call outside services; upgrade to a per-tool flag in the tool defs if it drifts.
export const EXTERNAL_TOOLS: readonly string[] = [
  "web_search", "check_price_online", "weather_forecast", "gold_price", "fetch_current_exchange_rate",
  "find_nearby_stores", "medicine_price", "compare_travel",
];

export type Channel = "app" | "telegram" | "cron";

/**
 * Returns the list of capabilities derived from CHAT_TOOLS.
 * One entry per tool, in the same order.
 */
export function capabilities(): Capability[] {
  const cron = new Set(TOOLS.map((t) => t.name));
  const chat = new Set(CHAT_TOOLS.map((t) => t.name));
  // Background-only tools (emit_insight, ask_user, ...) live only in toolDefs.ts.
  const all = [...CHAT_TOOLS, ...TOOLS.filter((t) => !chat.has(t.name))];
  return all.map((tool) => {
    const name = tool.name;
    const desc = tool.description || "";

    // Extract the first sentence: text up to and including the first of ". " / "؟" / "." at end / newline.
    const match = desc.match(/^.*?(?:\. |؟|\.$|\n)/s);
    let when = (match ? match[0] : desc).trim();

    // Max 160 chars, cut if longer.
    if (when.length > 160) {
      when = when.slice(0, 160);
    }

    // Never empty: fall back to the name.
    if (!when) {
      when = name;
    }

    return {
      name,
      when,
      writes: MUTATING_TOOLS.includes(name),
      childAllowed: !CHILD_BLOCKED_TOOLS.includes(name),
      where: [
        // One brain (plan 3.6): app and Telegram offer the same chat tools.
        ...(chat.has(name) ? ["app", "telegram"] : []),
        ...(cron.has(name) ? ["cron"] : []),
      ] as Channel[],
      cost: EXTERNAL_TOOLS.includes(name) ? "external" : "free",
    };
  });
}

/**
 * Formats a capability into a human-readable line.
 */
export function capabilityLine(c: Capability): string {
  const type = c.writes ? "كتابة" : "قراءة";
  const child = c.childAllowed ? "" : "، مش للأطفال";
  const cost = c.cost === "external" ? "، خدمة برّه" : "";
  return `${c.name}: ${c.when} [${type}${child}${cost}]`;
}

/** Keeps only the tools the registry offers on this channel. A tool missing from the registry is dropped. */
export function toolsForChannel<T extends { name: string }>(tools: T[], channel: Channel): T[] {
  const ok = new Set(capabilities().filter((c) => c.where.includes(channel)).map((c) => c.name));
  return tools.filter((t) => ok.has(t.name));
}

/**
 * What the brain can do in each app section. One key per folder in zad_flutter/lib/features.
 * reads: tools that read data shown in the section. acts: tools that write it.
 * checks: the reading tool that shows the written result (proof that the write happened).
 * gap: what is missing, so nobody has to guess it from empty lists.
 * It is a map for people and tests; the brain itself does not read it.
 */
export interface Section {
  reads: readonly string[];
  acts: readonly string[];
  checks: readonly string[];
  gap?: string;
}

const NONE: readonly string[] = [];

export const SECTIONS: Readonly<Record<string, Section>> = {
  achievements: { reads: NONE, acts: NONE, checks: NONE, gap: "مفيش أداة تقرا الإنجازات أو تكتبها." },
  affiliate: { reads: ["suggest_product", "build_affiliate_basket"], acts: NONE, checks: NONE },
  alerts: { reads: NONE, acts: NONE, checks: NONE, gap: "مفيش أداة تقرا تسجيل الإشعارات على الجهاز أو أذوناته." },
  appointments: {
    reads: ["find_appointments"],
    acts: ["add_appointment", "update_appointment", "delete_appointment"],
    checks: ["find_appointments"],
  },
  bank: { reads: NONE, acts: NONE, checks: NONE, gap: "مفيش أداة تقرا رسايل البنك ولا تقبل المعاملات المعلّقة." },
  brain: {
    reads: NONE,
    acts: ["delete_memory", "share_memory_with_family", "restore_deleted", "remember_occasion", "schedule_task"],
    checks: NONE,
    gap: "مفيش أداة تقرا الذاكرة أو سلة المحذوفات أو المهام المجدولة، والذاكرة بتبان في الملخص بس. remember وweekly_savings_plan بيكتبوا ذاكرة ومش معلّمين كتابة.",
  },
  budget: {
    reads: ["month_end", "safe_daily_spend", "propose_next_month_budget", "forward_ledger", "buy_talk", "check_constraint_conflicts"],
    acts: ["set_monthly_limit", "set_category_budget", "start_new_budget_cycle", "confirm_cycle_start"],
    checks: ["month_end", "safe_daily_spend"],
    gap: "سقف الفئة (set_category_budget) مفيش أداة تقراه؛ الأدوات بتقرا الرصيد والأيام والالتزامات.",
  },
  companion: { reads: NONE, acts: NONE, checks: NONE, gap: "مفيش أداة تقرا بيانات الشخصية أو الألعاب أو تكتبها." },
  debts: {
    reads: ["read_house"],
    acts: ["add_debt", "update_debt", "delete_debt"],
    checks: ["read_house"],
  },
  documents: {
    reads: ["read_house"],
    acts: ["save_document", "delete_document"],
    checks: ["read_house"],
  },
  emergency: { reads: ["emergency_card"], acts: NONE, checks: NONE },
  family: {
    reads: ["query_family", "family_digest", "family_mediation", "ask_partner_pantry", "plan_gathering_time", "priority_plan"],
    acts: [
      "start_family_poll", "family_council", "plan_family_day", "cover_for_away", "relay_to_partner", "remind_member",
      "ask_member_agent", "answer_member_agent", "message_coparent", "answer_member_alarm", "answer_member_request",
      "set_family_relation",
    ],
    checks: NONE,
    gap: "اللي اتبعت للأفراد (رسايل وتصويت وطلبات وتذكيرات) مفيش أداة تقراه بعد الإرسال؛ query_family بتقرا الأفراد والأرصدة بس، وfamily_council بتعرض الجلسات بس.",
  },
  family_vault: { reads: NONE, acts: NONE, checks: NONE, gap: "مفيش أداة تقرا خزنة العيلة أو تكتب فيها." },
  glucose: {
    reads: NONE,
    acts: ["record_care_check"],
    checks: NONE,
    gap: "مفيش أداة تقرا قراءات السكر أو المتابعات الصحية. وlog_glucose_reading بتتضاف في index.ts بره capabilities() فمش متسجّلة هنا.",
  },
  goals: {
    reads: NONE,
    acts: ["add_goal_progress"],
    checks: NONE,
    gap: "مفيش أداة تقرا الأهداف؛ بتبان في الملخص بس. set_life_goal بتكتب هدف ومش معلّمة كتابة.",
  },
  home: {
    reads: ["home_health_score"],
    acts: ["set_life_circumstance", "end_life_circumstance", "confirm_life_shift"],
    checks: NONE,
    gap: "مفيش أداة تقرا الظرف الحالي (هدوء أو امتحانات)؛ بيبان في الملخص بس.",
  },
  household: {
    reads: NONE,
    acts: ["add_household_person", "assign_driver_trip"],
    checks: NONE,
    gap: "مفيش أداة تقرا أفراد البيت أو رحلات السواق؛ بيبانوا في الملخص بس. واجهة السواق في shared/staff مش في فولدر خاص.",
  },
  insights: {
    reads: NONE,
    acts: ["dismiss_insight"],
    checks: NONE,
    gap: "مفيش أداة تقرا الرؤى المعروضة؛ dismiss_insight بتدوّر عليها جوّه نفسها.",
  },
  intelligence: {
    reads: NONE,
    acts: ["update_emergency_fund_balance"],
    checks: NONE,
    gap: "مفيش أداة تقرا صندوق الطوارئ، ولا التقارير والرسومات (بتتحسب في التطبيق).",
  },
  inventory: {
    reads: ["read_house", "decide_restock", "restock_on_budget", "plan_gathering", "plan_menu"],
    acts: [
      "add_inventory_item", "update_inventory_qty", "consume_item", "delete_inventory_item", "add_shopping_item",
      "complete_shopping_item", "delete_shopping_item", "add_shortages_to_shopping", "add_gathering_to_list",
      "delegate_routine", "answer_same_product",
    ],
    checks: ["read_house"],
    gap: "قايمة التسوق مفيش أداة تقراها (shopping_list_pending في الملخص بس)، وread_house بيقرا المخزن بس. set_item_preference بتكتب تفضيل ومش معلّمة كتابة.",
  },
  maintenance: {
    reads: ["read_house"],
    acts: ["add_maintenance_item", "update_maintenance_item", "delete_maintenance_item", "save_trusted_technician"],
    checks: ["read_house"],
    gap: "read_house/maintenance_due بيرجّع اللي ضمانه ≤٦٠ يوم أو صيانته ≤٣٠ يوم بس، فجهاز جديد بعيد مابيبانش. الفنيين مفيش أداة تقراهم.",
  },
  market: {
    reads: NONE,
    acts: ["set_market"],
    checks: NONE,
    gap: "مفيش أداة تقرا السوق المختار (البلد والعملة)؛ بيبان في الملخص بس.",
  },
  modes: {
    reads: NONE,
    acts: ["set_broke_mode", "start_savings_challenge", "stop_savings_challenge"],
    checks: NONE,
    gap: "الوضعين بيبانوا في الملخص (broke_mode وsavings_challenge) ومفيش أداة تقراهم.",
  },
  nearby: { reads: ["find_nearby_stores", "store_location", "get_nearby_deals"], acts: NONE, checks: NONE },
  notification_reads: {
    reads: NONE,
    acts: NONE,
    checks: NONE,
    gap: "مفيش أداة تقرا «زاد قرا إيه النهارده» ولا مفاتيحه.",
  },
  notifications: { reads: ["quiet_reason", "read_house"], acts: NONE, checks: NONE },
  obligations: {
    reads: ["read_house"],
    acts: ["add_obligation", "update_obligation", "delete_obligation", "confirm_obligation"],
    checks: ["read_house"],
  },
  offers: { reads: ["find_deals"], acts: NONE, checks: NONE },
  pharmacy: {
    reads: ["check_medicine_reorder", "emergency_card", "medicine_price"],
    acts: ["add_pharmacy_item", "update_pharmacy_item", "delete_pharmacy_item", "log_pharmacy_dose", "snooze_pharmacy_dose"],
    checks: ["check_medicine_reorder", "emergency_card"],
    gap: "تأجيل الجرعة (snooze_pharmacy_dose) بيكتب zad_dose_snoozes ومفيش أداة تقراه.",
  },
  places: {
    reads: ["read_house"],
    acts: ["add_place_reminder", "cancel_place_reminder", "clear_place_visits"],
    checks: ["read_house"],
    gap: "read_house بيقرا الزيارات (recent_outings) بس؛ تذكيرات المكان مفيش أداة تقراها.",
  },
  prayer: { reads: NONE, acts: NONE, checks: NONE, gap: "مفيش أداة تقرا المواقيت أو بطاقات رمضان." },
  prices: {
    reads: ["check_price_trend", "check_price_online", "gold_price", "fetch_current_exchange_rate"],
    acts: ["report_price"],
    checks: ["check_price_trend"],
  },
  private_space: {
    reads: NONE,
    acts: NONE,
    checks: NONE,
    gap: "مقفول عن العقل عمداً: الصفوف متشفّرة على الجهاز (private_cipher.dart).",
  },
  profile: {
    reads: NONE,
    acts: ["update_customer_profile", "set_sleep_window"],
    checks: NONE,
    gap: "مفيش أداة تقرا الملف الشخصي أو ميعاد النوم؛ بيبانوا في الملخص بس.",
  },
  proposals: {
    reads: NONE,
    acts: NONE,
    checks: NONE,
    gap: "مفيش أداة تقرا اقتراحات المعاملات البنكية المعلّقة أو توافق عليها؛ الموافقة من التطبيق بس.",
  },
  recipes: {
    reads: ["suggest_recipes", "plan_menu"],
    acts: ["rate_recipe"],
    checks: NONE,
    gap: "رأي العميل في الوصفة بيكتبه rate_recipe ومفيش أداة تعرضه؛ suggest_recipes بتراعيه من غير ما تقراه للعميل.",
  },
  savings: {
    reads: NONE,
    acts: NONE,
    checks: NONE,
    gap: "مفيش أداة تقرا الصناديق (sinking_funds) أو تحديات العيلة المالية أو تكتبها. start_savings_challenge بتخدم شاشة modes مش دي.",
  },
  scan: { reads: NONE, acts: NONE, checks: NONE, gap: "مفيش أداة للمسح (فاتورة أو مستند أو صورة)؛ بيتم برّه الأدوات." },
  settings: {
    reads: NONE,
    acts: ["set_app_setting"],
    checks: NONE,
    gap: "مفيش أداة تقرا قيم الإعدادات؛ set_app_setting بتغيّر ٦ مفاتيح بس.",
  },
  smart_home: { reads: NONE, acts: NONE, checks: NONE, gap: "مفيش أداة للبيت الذكي (Home Assistant)." },
  statement: { reads: NONE, acts: NONE, checks: NONE, gap: "مفيش أداة تستورد كشف حساب البنك." },
  subscriptions: {
    reads: ["read_house"],
    acts: ["add_subscription", "update_subscription", "delete_subscription", "mark_subscription_paid"],
    checks: NONE,
    gap: "read_house/upcoming بيرجّع تاريخ التجديد الجاي بس، مش المبلغ ولا مفعّل أو موقوف؛ فمفيش أداة تثبت إن التعديل حصل.",
  },
  support: {
    reads: NONE,
    acts: NONE,
    checks: NONE,
    gap: "open_support_ticket بتكتب تذكرة ومش معلّمة كتابة، ومفيش أداة تقرا التذاكر أو ردود الدعم.",
  },
  tasbiha: {
    reads: ["family_digest"],
    acts: NONE,
    checks: NONE,
    gap: "القراية سلسلة التسبيح بس (من وصف family_digest)، ومفيش كتابة.",
  },
  telegram: { reads: NONE, acts: NONE, checks: NONE, gap: "مفيش أداة تقرا ربط تليجرام أو تعمله." },
  transactions: {
    reads: ["read_house", "safe_daily_spend", "month_end"],
    acts: [
      "log_transaction", "update_transaction", "delete_transaction", "set_transaction_category", "merge_duplicate_expense",
      "log_cash_spend", "log_cash_withdrawal", "reconcile_cash_balance",
    ],
    checks: ["read_house", "safe_daily_spend"],
    gap: "allocate_income بتغيّر معاملة (counts_toward_budget) ومش معلّمة كتابة.",
  },
};

/** Folders that are not a section with data. Each has the reason. */
export const NOT_SECTIONS: Readonly<Record<string, string>> = {
  auth: "تسجيل الدخول والشروط، مفيش بيانات بيت.",
  chat: "شاشة الكلام مع العقل نفسه.",
  kids: "وضع الأطفال: واجهة بتعرض بيانات أقسام تانية.",
  onboarding: "التعريف والخطوات الأولى، مفيش بيانات بيت.",
  paywall: "اشتراك زاد نفسه، مش بيانات البيت.",
  voice: "إدخال بالصوت، قناة مش بيانات.",
};

/** Chat tools that write but belong to no section, each with the reason. */
export const WRITE_EXCEPTIONS: Readonly<Record<string, string>> = {
  app_command: "بيفتح شاشة في التطبيق، مش بيكتب بيانات (validators.ts: قراءة وتنقّل بس).",
  learn_skill: "بيكتب مهارة للعقل نفسه (zad_skills) ومفيش شاشة ليها.",
  log_decision: "بيكتب سجل القرارات (zad_decision_log) ومفيش شاشة في التطبيق بتعرضه.",
  set_decision_result: "بيكمّل سجل القرارات، ومفيش شاشة ليه.",
};

/**
 * Tools that really write but have writes=false, because validators.ts MUTATING_TOOLS does not list them.
 * They cannot go in `acts`. The test keeps this list honest: if one gets flagged, it must move to a section.
 */
export const WRITES_NOT_FLAGGED: Readonly<Record<string, string>> = {
  allocate_income: "بيغيّر counts_toward_budget في معاملة (execShoppingBudget.ts).",
  set_life_goal: "بيكتب هدف في agent_goals (execCalendarGoals.ts).",
  set_item_preference: "بيكتب تفضيل صنف عبر zad_set_item_preference (execHouseholdLookups.ts).",
  remember: "بيكتب ملاحظة ذاكرة (execInsightsMemory.ts).",
  open_support_ticket: "بيدخّل تذكرة في zad_support_tickets ويبعت إيميل (execStoresPlans.ts).",
  weekly_savings_plan: "بيحفظ الخطة في الذاكرة عبر zad_memory_upsert_sourced (execStoresPlans.ts).",
};
