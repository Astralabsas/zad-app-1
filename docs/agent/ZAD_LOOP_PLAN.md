# زاد: خطة «اقفل الدايرة» (الاتجاه اتوافق عليه ٢٣/١٢، والترتيب مستني الاعتماد)

الهدف: **مفيش ميزات جديدة.** كل نتيجة بتحصل في التطبيق لازم ترجع للعقل وتأثّر على اللي بعده. الموجود بيسأل وبيحسب
وبينفّذ، وفي كذا مكان النتيجة بتقف في إشعار أو في صف محدش بيقراه.

المسارات تحت من `supabase/functions/` إلا لو اتكتب غير كده. الأسطر اتراجعت على `origin/main` عند `8f8205dee`.

## قواعد

- `zad_commit_intent` هو الباب الوحيد للكتابة، وماحدش يلف حواليه (`AGENTS_CONTEXT.md`).
- من غير مكتبات جديدة، ومن غير secrets جديدة في Supabase (وصلنا حد الـ١٠٠)، ومن غير `flutter build`.
- ممنوع قراية `env.json` و`.env*` وملفات الـkeystore و`~/.zad_qa`.
- الصف مايتقفلش غير بإثبات، ويتكتب وصل لأنهي مستوى: تست، QA حي، محاكي، عيلات حقيقية.
- الدمج في `main` بينشر على الإنتاج: مايحصلش من غير إذن المالك.

## الصفوف

| الحالة | الصف | يتقفل لما |
|---|---|---|
| ⬜ | C0 الرد المتأخر يوصل لعقل اللي سأل | A يسأل «إيه اللي حصل؟» بعد رد B، والعقل يجاوب من الرد |
| ⬜ | C1 أي فرد عليه سؤال يقدر يرد عليه | «أيوه» لوحدها من B بتنفّذ `answer_member_agent` |
| ⬜ | C2 النتايج ترجع دروس | مراجعة قرار ونتيجة مبادرة بيظهروا في «اتعلمته» |
| ⬜ | C3 التوفير المقاس | أكتر من نوع توفير بيتسجل، والعقل بيقراه |
| ⬜ | C4 نتيجة الحساب تدخل في القرار | خطة وافق عليها العميل بتتسجل قرار وبتتراجع |
| ⬜ | C5 سيناريوهات ذهبية | سيناريو حي لكل صف، وخطوة محاكي للي ليه واجهة |
| ⬜ | C6 زاد يعرف قدراته ويركّبها، لكل عيلة ولكل فرد | ٣ مشاكل المالك كتبها وقت الاختبار تتحل بأدوات من مجالين على الأقل، والخطة تتعدّل لما معلومة تتغيّر |

### C0: الرد المتأخر

- **المكسور:** `zad-brain/execAgentAsk.ts:117` (سمح) و`:109` (رفض) الرد بيروح لـA بـ`port.notify` بس (`:153-157`: إشعار وتيليجرام).
  والـsnapshot عند A بيقرا الأسئلة `pending` و`delivered` بس (`zad-brain/memoryFixWire.ts:58`،
  `_shared/askPendingLine.ts:14`)، فأول ما B يرد السطر بيختفي والإجابة مابتظهرش للعقل. و`settle` (`:148-151`)
  مابيكتبش `done_at`.
- **أصغر تغيير:** `familyHintLines` يقرا كمان `done` و`declined` بتوع آخر ٢٤ ساعة ويطلّع `asks_answered` من
  `payload.answer`، و`settle` يكتب `done_at`. من غير مايجريشن. الإجابة أصلاً متفلترة بـ`safeFacts`.
- **الإثبات:** `execAgentAsk_test.ts` + تست لـ`familyHintLines`؛ QA حي بحسابين: A يسأل، B يسمح، A يسأل «قال إيه؟».

### C1: رد B على السؤال

- **تصحيح للتشخيص:** الأسئلة المستنية **مش** للمالك بس. `zad-brain/snapshotFamily.ts:187` بيحمّلها لأي فرد ليه
  عيلة `is_home` (`zad-brain/index.ts:964`)، ومفيش فحص دور.
- **المكسور (من قراية الكود، لسه محتاج تست يأكده):** `zad-brain/specialists.ts:500-503` مابيعرضش
  `answer_member_agent` على رد قصير، وهي مش في `GENERAL_CORE_TOOLS` (`:756`). فـ«أيوه» لوحدها ممكن توصل للموديل
  من غير الأداة (الموجودة في تخصص `family` بس، `:715`).
- **أصغر تغيير:** لو `snap.family.agent_asks` مش فاضي، ضيف `answer_member_agent` للأدوات المعروضة في `index.ts`
  (جنب إضافات `asked_this_morning` حوالين `:2892`).
- **الإثبات:** تست إن «أيوه» مع سؤال مفتوح بتعرض الأداة (الأول يفشل)؛ QA حي من حساب مش المالك.

### C2: النتايج ترجع دروس

- **المكسور:** `zad-brain/learned.ts` بيطلّع «اتعلمته» من المشاوير والتذكيرات (`_shared/outcomeOf.ts:11-17`) ومن
  `zad_decision_log.result` (`learned.ts:35-36`) بس. مراجعة الـ٣٠/٩٠ يوم بتتكتب في عمود `outcome`
  (`zad-brain/staff.ts:731-732`) والدروس مابتقراهوش. ونتايج المبادرات (`zad_kind_outcomes`) بتغيّر التوقيت بس
  (`zad-brain/outcomeLearning.ts`)، مابتتقالش للعقل.
- **أصغر تغيير:** `loadLearnedLines` يقرا `outcome` و`zad_kind_outcomes` كمان. **من غير كتابة صفوف في
  `zad_memory`:** الدرس بيتحسب وقتها، فمفيش نسخة تانية تقدم. لو المالك عايزها ذاكرة دائمة يبقى قرار منفصل.
- **الإثبات:** تست صافي على `learnedLines`؛ QA حي: قرار متراجع بيظهر في `learned` في الـsnapshot.

### C3: التوفير المقاس

- **المكسور:** الجدول موجود (`supabase/migrations/20261233270000_saving_events.sql`) وفيه ٤ أنواع، بس الكاتب
  الوحيد `cancelled_sub`. `cheaper_price` و`avoided_waste` و`avoided_duplicate` محدش بيكتبهم. والسيرفر مابيقراش
  الجدول خالص (القارئ الوحيد `zad_flutter/lib/features/home/data/saved_this_month.dart:54`).
- **أصغر تغيير:** مفيش جدول جديد. نوع واحد كمان من حدث حقيقي ليه سعرين مسجلين (`cheaper_price`)، يتكتب جوه دالة
  الباب بتاعة الشرا زي `zad_intent_subscription`، وسطر مجموع الشهر في الـsnapshot. **تقديرات لأ.** مايجريشن واحدة.
- **الإثبات:** تست SQL (مرة واحدة لكل `source_ref`، ومفيش صف من غير سعرين)؛ QA حي؛ كارت «وفّرلك» على المحاكي.

### C4: نتيجة الحساب تدخل في القرار

- **المكسور:** `plan_menu` (`zad-brain/execHouseholdLookups.ts:731-747`) و«أرخص سلة»
  (`zad-core-intelligence/brainLab.ts:141`) بيرجّعوا نص أو عرض وخلاص. `zad_decision_log` مابيتكتبش غير من
  `log_decision` (`execHouseholdLookups.ts:473`)، فمفيش طريقة نعرف الخطة اتنفذت ولا نفعت.
- **أصغر تغيير:** أداة واحدة الأول (`plan_menu`): لما العميل يوافق، العقل ينادي `log_decision` بالتكلفة المحسوبة
  (قاعدة برومبت، من غير كود تسجيل جديد). المراجعة الموجودة بتكمّل، وC2 بيرجّعها درس.
- **الإثبات:** تست إن الأداة معروضة بعد الموافقة؛ QA حي: منيو، «ماشي»، صف في `zad_decision_log`.

### C5: السيناريوهات الذهبية

- **المكسور:** رحلات المحاكي (`zad_flutter/test/support/journeys.dart:56`) شغالة من غير سيرفر، فمابتثبتش ولا صف من
  اللي فوق. و`scripts/qa/life_nine_live.py` مافيهوش سؤال عقل لعقل ولا توفير ولا قرار.
- **أصغر تغيير:** `scripts/qa/loop_live.py` على نمط `life_nine_live.py`، خطوة لكل صف C0..C4 بحسابات QA، وتمسح
  بياناتها. على المحاكي: خطوة في الرحلات لكارت «وفّرلك» بس (C3)، والباقي سيرفر وإثباته حي.
- **الإثبات:** السكربت `EXIT=0`، وتشغيلة `emulator-visual-check` (المالك بيشغّلها).

### C6: يعرف قدراته ويركّبها (طلب المالك ٢٣/١٢)

مش نظام جديد. الموجود:

- **السجل موجود:** `zad-brain/capabilities.ts` (م٢.٣) فيه لكل أداة: إمتى، وكتابة ولا قراية، ومتاحة للطفل ولا لأ، وفين، ومجانية ولا
  بتنادي خدمة برّه. لكن العقل بيستعمله لتصفية القناة بس (`toolsForChannel`)، ومابيشوفوش وهو بيخطط.
- **التنفيذ على خطوات موجود:** الشات بيلف لحد ٨ لفات أدوات (`MAX_AGENT_TURNS`).

**المكسور:** الرسالة بتروح لتخصص واحد ومعاه استشاري واحد (`specialists.ts`)، والرسالة العامة بتشوف ١٢ أداة أساسية + اللي كلامها
بيشاور عليها. وحتى `load_tools` (ورا `ZAD_ONDEMAND_PROMPT`) بيعرض أسماء الباقي **من نفس التخصص بس** (`lazyToolsForCall(scoped)`).
فمشكلة بتجمع مواعيد وميزانية وبحث وعيلة، العقل مابيشوفش كل أدواتها، ومايعرفش إنها موجودة.

**أصغر تغيير، بالترتيب:**

1. `load_tools` يعرض كل الأدوات المسموحة للشخص ده من السجل، مش أدوات التخصص بس، ويشتغل لما الطلب يلمس أكتر من مجال. بوابات المفاتيح
   والطفل والموافقة زي ما هي، لأن التنفيذ لسه بيعدّي من `runTool` و`zad_commit_intent`.
2. السجل يزيد عليه اللي ناقص بس: البديل لو الأداة فشلت، والأدوات اللي بتحتاج قبلها أداة تانية. الموثوقية تتحسب من نتايج النداءات
   المتسجلة، مش رقم بالإيد.
3. قاعدة برومبت واحدة للمشاكل المركبة: الهدف، والناقص، وخطتين على الأكتر بتكلفتهم، والاختيار وسببه، والموافقة، والتنفيذ، والمراجعة.
   المقارنة بالأرقام من أدوات OR الموجودة، ولو مفيش رقم يقول «تقدير».

**لكل عيلة ولكل فرد:** الخطة تتبني من بيانات الشخص اللي بيسأل: دوره وصلاحياته، وتفضيلاته في الذاكرة، ومين متاح في البيت. الفرد البالغ
مابتتقريش بياناته الخاصة من غير موافقته، والطفل بيشوف أدوات الطفل بس. نفس المشكلة لعيلتين مختلفتين لازم تطلّع خطتين مختلفتين.

**الإثبات:** تست إن طلب من مجالين بيقدر يحمّل أداة من مجال تالت، وتست إن الطفل مايقدرش. وQA حي بـ٣ مشاكل المالك بيكتبها وقتها، وتتقيّم
بأسئلته: اكتشف الأدوات؟ فهم العلاقة؟ خطة صالحة؟ قارن؟ احترم الصلاحيات؟ لقى التعارض؟ اتكيّف؟ النتيجة تتراجع؟ وتتعاد على عيلتين مختلفتين.
**الخطر:** أدوات أكتر في النداء بتبطّئ الرد وتلخبط الاختيار، فالأسماء بس بتظهر الأول، ونقيس الزمن قبل وبعد.

## إجابات المالك الخمسة (٢٣/١٢)

من الكود والـgit ولوج الفلاجات. قاعدة الإنتاج ماتقرتش في المراجعة دي، واللي محتاجها مكتوب.

### ١. الأدوات اللي مااتندهتش

١٣٧ أداة. الجرد (L0) سمّى ٢٦ منهم مستعملين، وقال إن ١٦ كمان اتندهوا من غير ما يسمّي أغلبهم، فالجدول بيصنّف الـ١١١
الباقيين. التصنيف من وصف الأداة وبوابات `specialists.ts`، ومش كل زرار اتتبع لوحده.

| الصنف | العدد | القرار |
|---|---|---|
| ورا مفتاح: لو المفتاح مقفول، الأداة مابتتعرضش أصلاً | 11 | مايتحسبوش «غير مستخدمة» قبل ما نعرف حالة المفتاح |
| داخلية: العقل بيقررها لوحده | 15 | تفضل، ومن غير واجهة |
| متخصصة: موقف نادر (عمرة، طوارئ، عزومة) | 20 | تفضل |
| ليها طريق طبيعي بالزرار (تعديل، مسح، دفع) | 36 | تفضل، والشات طريق تاني |
| للعميل ومش مكتشفة | 29 | زاد يعرضها في وقتها. دي الفرصة الحقيقية |
| غير ضرورية | ٠ مثبت | مفيش حذف |

- ورا مفتاح: `build_affiliate_basket`، `cover_for_away`، `plan_family_day`، `remind_member`، `ask_member_agent`، `answer_member_agent`، `message_coparent`، `answer_member_request`، `answer_member_alarm`، `compare_travel`، `delegate_routine`
- داخلية: `learn_skill`، `confirm_life_shift`، `set_life_circumstance`، `end_life_circumstance`، `query_family`، `home_health_score`، `forward_ledger`، `check_constraint_conflicts`، `household_resilience`، `decision_experience`، `set_decision_result`، `set_market`، `store_location`، `add_gathering_to_list`، `dismiss_insight`
- متخصصة: `manasik_step`، `emergency_card`، `medicine_price`، `weather_forecast`، `plan_occasion`، `plan_gathering`، `plan_gathering_time`، `assign_driver_trip`، `handover_card`، `record_care_check`، `family_mediation`، `save_document`، `delete_document`، `save_trusted_technician`، `add_household_person`، `set_family_relation`، `open_support_ticket`، `set_sleep_window`، `clear_place_visits`، `quiet_reason`
- زرار: `delete_transaction`، `set_transaction_category`، `set_category_budget`، `consume_item`، `delete_inventory_item`، `update_pharmacy_item`، `complete_shopping_item`، `snooze_pharmacy_dose`، `add_subscription`، `update_subscription`، `delete_subscription`، `mark_subscription_paid`، `add_debt`، `update_debt`، `delete_debt`، `update_obligation`، `delete_obligation`، `add_maintenance_item`، `update_maintenance_item`، `delete_maintenance_item`، `update_emergency_fund_balance`، `update_appointment`، `delete_appointment`، `start_savings_challenge`، `stop_savings_challenge`، `set_broke_mode`، `set_life_goal`، `add_goal_progress`، `start_family_poll`، `family_council`، `rate_recipe`، `report_price`، `set_app_setting`، `delete_memory`، `add_place_reminder`، `cancel_place_reminder`
- مش مكتشفة: `allocate_income`، `log_cash_withdrawal`، `log_cash_spend`، `start_new_budget_cycle`، `schedule_task`، `propose_next_month_budget`، `relay_to_partner`، `ask_partner_pantry`، `add_shortages_to_shopping`، `restore_deleted`، `share_memory_with_family`، `priority_plan`، `month_end`، `decision_impact`، `log_decision`، `suggest_product`، `check_price_online`، `family_digest`، `weekly_savings_plan`، `area_trends`، `check_price_trend`، `restock_on_budget`، `plan_menu`، `check_medicine_reorder`، `safe_daily_spend`، `decide_restock`، `where_to_buy`، `set_item_preference`، `get_nearby_deals`

للمراجعة بعدين، من غير حذف: `where_to_buy` و`find_deals` و`get_nearby_deals` قريبين من بعض، وكمان `restock_on_budget` و`decide_restock`.

### ٢. وحدات OR

العدد في `_shared/or/` دلوقتي ٥٧ (من غير التستات و`experiments`).

| الدور | العدد | الوحدات |
|---|---|---|
| بتغيّر قرار أو توقيت | ٢٢ | attentionBudget, awayCover, banditTone, basketMilp, choreAssignment, familyDay, familyMilp, gatheringTime, layeredSolve, medicineTask, memberGoal, menuPlan, offerValue, pantryPriorities, partnerPantryAlert, pharmacyShortage, restockAlert, restockAlertDispatch, safeSpend, speakDecision, undoPolicy, weeklyMoment |
| محللات وتوقع | ١٦ | backtest, constraintConflicts, factInference, forecastAccuracy, medicineRunOut, pantryForecast, pharmacyStock, purchaseIntervals, recurringBills, recurringBillsMeasure, restockAvailability, seasonMultipliers, trendSurge, tsb, tsbCalibration, utilityBills |
| حراس | ٨ | crossMemberLeak, glucoseGuard, healthInferenceGuard, jokeFilter, minorGuard, modelGate, numberGuard, visibilityMatrix |
| مساعدات | ١١ | checkInQuestion, familyDayText, gatewayRouting, lp, memberBusy, memberMorningDigest, restockAvailabilityData, travelCompanion, trendSurgeData, trendSurgeRead, trendSurgeRecord |

**الوحدة المختارة: `layeredSolve`** («معايا مبلغ قليل، أجيب إيه الأول؟»). السبب: موصّلة خلف `ZAD_LAYERED_SOLVE`، ومقارنة
قبل وبعد (`flagCompare.ts`) والقياس الأسبوعي موجودين، وبتختبر تعارض الميزانية مع الأولويات. **العقبة:** شرط الفتح ٢٠٠ حالة من ٢٠
بيت، ومع ٣١ مستخدم ممكن مايتحققش قريب. المقترح: نحكم الأول بعيلات QA مولّدة، والمفتاح يفضل مقفول لحد قرار المالك.

السيناريو التاني (تعارض المصالح والقيود والميزانية): #1374 فيه إثبات تعارض المدرسة والدكتور ولسه مفتوح. ينقصه حالة فيها ميزانية
مابتكفيش طلبين، والتست يتأكد إن الحل يقول مين اتأجل وليه.

### ٣. صفر تسليم وصفر موافقات

**الصفر ده مايثبتش إن الناس رفضت الميزة.** الأسباب بالترتيب:

| الحقيقة | الدليل |
|---|---|
| الطلب العائلي الكامل اتدمج ٢١/١٢ الساعة ١٩:٢٣، وكارت الموافقة ٢٠:٥٤، وإصدار ١.٢.٠ اتدمج ٢٢/١٢ الساعة ٥:٠٣. الجرد كان ٢٢/١٢ | `git log`: `dfa844589`، `601778452`، `fb8015367` |
| التطبيق بيرد على الطلب بس. مفيش زرار يبدأ طلب، والبداية من الشات | `errand_inbox.dart` بينادي `answer` و`done` و`approve`، ومفيهوش إنشاء |
| أدوات العيلة في الشات ورا `ZAD_FAMILY_MESH`، ومفتاحها مش في `feature-flag.yml`، فمفيش عندنا سجل بحالته | `specialists.ts` (`meshOn`) |
| موافقة الاتنين محتاجة قاعدة يحطها مسؤول، ومسؤولين اتنين في البيت | `20261233120000_house_rules_two_ok.sql` |
| `zad_family_responsibilities` مالوش أي باب في التطبيق، فصفره متوقع | `zad_responsibility_set` من غير مستدعي |

الجداول الصح: `zad_agent_handoffs` (الطلبات)، و`zad_errand_log` (الخطوات)، و`zad_purchase_approvals`. الأرقام نفسها تتاخد من
`scripts/qa/family_loop_baseline.sql` (قراية بس، ولسه ماتشغّلش).

### ٤. دورة التعلم

مفيش جدول ولا خدمة جديدة. كل خطوة ليها مكان موجود:

| الخطوة | المكان الموجود | الناقص |
|---|---|---|
| اقتراح | `zad_insights` والكروت | لينك من الكارت لسطره (P4 في `ZAD_ONE_PRODUCT_PLAN.md`) |
| موافقة | كارت التأكيد | مفيش |
| تنفيذ | `zad_commit_intent` و`zad_events` | مفيش |
| نتيجة | `zad_decision_log.outcome`، و`zad_kind_outcomes`، و`zad_saving_events` | C2 وC3 وC4 |
| تصحيح | `learned.confirm` و`learned.reject` من الشات | زرارين في «اللي زاد اتعلّمه» |
| تعلم | `loadLearnedLines` | يقرا النتايج (C2) |

القواعد: التوقع يتكتب توقع ومايدخلش الذاكرة كحقيقة. الحقيقة بتيجي من حدث متسجل أو من كلام صاحبها. نتيجة فرد ماتظهرش لفرد تاني
غير من `visibilityMatrix`. والطفل بره التجارب (`minorGuard`).

### ٥. قياس العيلات الحقيقية

الأهداف مقترحة والمالك بيعتمدها. مفيش هدف رقمي للي مالوش أساس.

| المؤشر | الأساس | الهدف المقترح | السبب |
|---|---|---|---|
| عيلات فيها فردين نشطين في الأسبوع | مجهول (الاستعلام) | ٣ عيلات في أول تجربة | أقل عدد يفرّق بين عادة بيت واحد ونمط، والمالك يقدر يكلمهم |
| طلب عائلي وصل لنتيجة | ٠ | طلب كامل لكل عيلة في أول أسبوع | بنثبت إن الطريق سالك قبل ما نقيس كميته |
| موافقة أو رفض صريح | ٠ | كل طلب بفلوس البيت ليه رد مسجل | قاعدة أمان، مش هدف نمو |
| جودة الحل | مجهول | نسبة «نفع/مانفعش» بعد أول ٢٠ نتيجة | أقل من كده النسبة بتتقلب بحالة واحدة |
| أخطاء | مجهول | صفر تسريب بين الأفراد، وصفر «تم» من غير صف | الاتنين بيكسروا الثقة من أول مرة |
| الرجوع في الأسبوع الرابع | مجهول | يتحدد بعد أول ٤ أسابيع | أي رقم دلوقتي اعتباطي |

**تنبيه على رقم الـ٣١:** `dream_metrics.sql` بيستبعد `@example.com` بس، وحسابات الـQA التانية على `@zad-qa.invalid`. الاستعلام
الجديد بيستبعد الاتنين، فالرقم ممكن يقل.

## خارطة الطريق النهائية (مستنية اعتماد المالك)

| الترتيب | الخطوة | تتقفل لما |
|---|---|---|
| ١ | قفل الحالي: #1450، والإصدار، وL3 على موبايل | صور المحاكي، و`verify` أخضر، والمالك يوافق |
| ٢ | الحلقة: C1، C0، C2 + زرار «ابدأ طلب» وزرارين التأكيد | QA حي بحسابين، ورحلة محاكي للزراير |
| ٣ | OR: `layeredSolve` قبل وبعد، وC4 | تقرير مقارنة، والمالك يقرر المفتاح |
| ٤ | C6، وبعدها السيناريوهات الذهبية بأكتر من حساب، وفيها **موقف جديد مش مكتوب في الكود** | العقل يقترح حل يحترم القيود، ويسأل لو معلومة ناقصة |
| ٥ | ٣ عيلات حقيقية | الجدول اللي فوق، كل أسبوع |

موقف جديد = المالك بيكتبه وقت الاختبار، ومابيتضافش للبرومبت ولا للتستات قبلها.

## الترتيب

C1 وC0 (سيرفر بس وصغيرين)، بعدين C2، بعدين C4، بعدين C3 (فيه مايجريشن). خطوة C5 بتتكتب مع كل صف، مش في الآخر.

## كمّل من هنا

- ٢٣/١٢: المالك وافق على الاتجاه وطلب ٥ توضيحات، واتجاوبوا فوق. مفيش كود من C0 لـC6 اتكتب: بيبدأ بعد قفل #1450 واعتماد الترتيب.

- ٢٢/١٢: المسودة اتكتبت، ومفيش كود اتغيّر. **مستنية موافقة المالك.** بعد الموافقة ابدأ بـC1: اكتب التست اللي
  يأكد إن الأداة مش معروضة على «أيوه»، ولو طلعت معروضة اقفل الصف ده بالتست بس وروح C0.
