# AGENTS_CONTEXT — ابدأ من هنا

**أول حاجة: اقرا `docs/agent/HANDOFF.md` (١٥ سطر) وماتستكشفش المشروع.**

ملخص مضغوط لأي جلسة أو عامل جديد. **حدّثه في نفس الكومِت** لما حاجة هنا تتغير.
التفاصيل والتاريخ في `docs/agent/CLAUDE_HISTORY.md` (بالـgrep) و`docs/agent/ZAD_OR_PLAN.md` و`docs/agent/SESSION_LOG.md`. افتحهم لما تحتاج تفصيلة، مش في أول الجلسة.
آخر تحديث: ٢٠٢٦-١١-٢٩ (P4.2 موصّل خلف `ZAD_LAYERED_SOLVE`، وبحث الذاكرة الهجين خلف `ZAD_HYBRID_MEMORY`).

## قاعدة التكامل (توجيه المالك ٢٠٢٦-١١-٢٩): مشروع واحد

- **أي RPC أو view أو ميجريشن جديد لازم يتوصّل بشاشة في نفس الـPR**، أو يتسجّل في `ZAD_FAMILY_PLAN.md` كـ«سيرفر بس» ومعاه اسم الصف اللي هيستهلكه. السيرفر من غير مستهلك = شغل ناقص.
- **مفيش منطق أعمال في Dart** (ميزانية، نواقص، توقعات، خصم رصيد). الشاشة بتقرا وجبة جاهزة من RPC وتعرضها بس («السندوتش»).
- طلبات المالك المفتوحة والترتيب: `docs/agent/SESSION_LOG.md` قسم «توجيه المالك — مشروع واحد» وصفوف U0–U4 في الخطة.

## المنتج والريبو

- زاد: مساعد مالي ومنزلي للعيلة، عربي (لهجة البيت)، على Google Play. Flutter بس (`zad_flutter/lib/`)، والسيرفر Supabase.
- **الدمج في `main` بينشر** المايجريشنز والـedge functions على الإنتاج (`.github/workflows/edge-functions.yml`). الـCI بيشغّل `deno check` و`deno test` وتستات SQL قبل النشر.
- الريبو اللي بيتشحن: `amirhesham957-bit/zad-app-1` (فرع من `main`، وPR، ودمج لما الـCI يخضر وبطلب المالك).

## المعمارية (٤ طبقات)

1. **الحواس:** موديل lite بيحوّل الكلام والفاتورة والإشعار لنية. مابيكتبش في أي جدول.
2. **نواة البيانات:** Postgres. `zad_events` دفتر مابيتمسحش. `zad_commit_intent(p_intent jsonb)` هو **الباب الوحيد للكتابة**.
3. **المحرك الحسابي** (م٣ وم٥، شغال جزئياً): دوال صافية في `supabase/functions/_shared/or/` (TSB، سؤال الأسبوع، ميزانية الانتباه، Hungarian، knapsack…). اتربط: تنبؤ المخزن في اللقطة (م٣.١)، والسؤال الأسبوعي في البوت (م٣.٣)، وميزانية الرسايل في المُرسِل (م٥.١).
   - التفاصيل التشغيلية لكل ميزة (P1.3 وP2.5 وP2.8 وP3.x وP4.x وم٣–م٨ وv2 والفلاجات المقفولة): **`docs/agent/ENGINE_REFERENCE.md`، بالطلب فقط** (grep على الاسم). أي ميزة جديدة تتوثق هناك مش هنا.
4. **العقل المتكلم:** `supabase/functions/zad-brain/index.ts` (حوالي ١٠٬٠٠٠ سطر، والأدوات بقت في `toolDefs.ts` و`chatTools.ts`)، بيحكي النتيجة. أي رقم في الرد لازم يكون ليه مصدر.

   - U3 (شات العيلة، ميجريشن `20261129140000`): `zad_family_chat_state(family)` قراية واحدة للشاشة (حضور من `zad_member_card` = نفس قواعد «آخر ظهور»: بموافقة أو لولي الأمر، الطفل لولي أمره بس، القاصر مايشوفش حد؛ مين بيكتب؛ إيصالات رسايلي، والأطفال في المستلمين لولي الأمر بس)، `zad_family_chat_mark(family, read)` وصلت/اتقرت، `zad_family_typing_set` هي الكتابة الوحيدة في `family_typing_status` (الجدول اتقفل على insert/update المباشر وفهرس فريد). كلهم بيتحققوا من `get_my_family_ids()`. المرفقات: دلو خاص `family-chat` (`20261129140100`، المسار `<family>/<user>/<ملف>`) ورسالة IMAGE/FILE بـ`metadata.path` والتريجر `zad_chat_attachment_guard` بيقفل المسار ومايتعدلش. Flutter: `family_chat_extras.dart` + حقل `chat` في `FamilyLifeView`، polling كل ٤ ثواني والتاب ظاهر بس.

## الباب الوحيد (م٢.٥ خلص ٢٢/١١)

- النية: `{user_id, kind, client_event_id (≤١٠٠ حرف، مفتاح التكرار), source (manual|receipt|bank|model|cron), payload, member_id?, confidence?, occurred_at?}`.
- الباب بيتأكد من صاحب الطلب والشكل والتكرار. التكرار بيرجع `duplicate:true` من غير كتابة.
- بعد كده بيندَه `zad_intent_<المجال>(p_uid, p_kind, p_payload, p_occurred)` وبيكتب الحدث في نفس الترانزاكشن. أي رفض بيتسجل في `zad_guard_events`.
- المجالات: inventory، shopping، pharmacy، money، subscription، debt، obligation، maintenance، document، appointment، settings، goal، health (السكر والأنسولين، E50: `20261215000100` بتضيف المجال للباب والغلاف بتعديل نصي على آخر تعريف؛ الجداول للمالك بس والمشاركة بالاسم؛ المواصفة `docs/agent/ZAD_E50_GLUCOSE.md`. **خطوط حمرا:** مفيش تشخيص ولا جرعة، الخطر قاعدة ثابتة على حدود المريض، ردود الموديل بتعدّي على `_shared/or/glucoseGuard.ts`، وكلام السكر للمفتاح المدفوع بس. الأنماط «ملاحظة» بحد أدنى من القراءات، والتذكيرات والـPDF على الموبايل. الحالة المعلنة (`health.context_set`) بيقراها `zad-core-intelligence/healthContext.ts` بس، للمدفوع ولصاحبها، وبتتحول لتفضيل أكل من غير اسم الحالة ومابتتسجلش في `agent_logs`). التوزيع بـ`if/elsif` (`case` بيقع لو دالة مجال لسه مش موجودة).
- مجال `suhoor` (بند ٤٨، `20261221000000`، تست `family_suhoor_test.sql`): `suhoor.time_set {time:'HH:MM'|null}` لأي عضو بالغ، في `family_suhoor`. `zad_suhoor_fit(يوم، فجر مقرّب لربع ساعة)` بترجّع أسماء مين مايناسبوش الميعاد وبس، ومايتندهش من حساب طفل. تذكيرات الدوا مابتتحركش في الصيام.
- حبس تنبيهات الصيام (بند ٤٨، `20261222000000`): الموبايل بيبعت `zad_set_alert_hold(من، إلى، آخر يوم)` بتوقيت الحساب، و`fastingHoldUntil` في `zad-brain/shared.ts` بيأجّل مبادرات `agent_tasks` للمغرب (`held_reason = fasting`). في رمضان بس النافذة بتبدأ قبل أذان الفجر بـ٩٠ دقيقة (نافذة السحور، `suhoorStartOf`)، وبرّه رمضان من الفجر. الدوا و`reminder` و`listener_gap_alert` مابيستنوش. حساب الطفل مابيبعتش. نفس النافذة (`inFastingWindow`) بتأجّل تنبيه الريستوك (`reason=fasting`) وتنبيه الشريك للمخزون؛ الكرون الجاي بعد المغرب يبعتهم. الدوا مابيتحركش (اسأل دكتورك).
- دالة المجال بترجع `{ok:true,row_id,payload:{...,before,after}}` أو `{ok:false,reason:'snake_code'}`. الصف بيتدوّر عليه بـ`id` و`user_id = p_uid` مع `for update`.
- آخر المايجريشن: `revoke all … from public, anon, authenticated, service_role`.
- في TS: `commitIntent(sb, userId, scope, tool, input, kind, payload)` في `zad-brain/commitIntent.ts`. الرفض بيرجع `refusalText(reason)`، والكود لازم يتضاف لـ`REASONS` بالعربي، **ومن غير تكرار مفاتيح**. التكرار بيرجع `DUPLICATE_REPLY`.
- المصدر من `intentSource(scope)`: لفة شات = `model`، كرون = `cron`، زرار أو تأكيد = `manual`. أدوات الفلوس (`CONFIRM_REQUIRED_TOOLS`) من كارت التأكيد بتتسجل `manual`، ومن التنفيذ الفوري في الشات `model`.
- F4 (التنفيذ الفوري): طلب العميل الصريح بـ`log/update/delete_transaction` و`set_monthly_limit` بيتنفذ في اللفة ومعاه `undo_id` (القرار من غير موديل في `zad-brain/immediateWrite.ts`؛ أي شك ⇒ كارت تأكيد). التأكيد فاضل لمسح الجملة، وإشعار البنك، والرسالة المحوّلة وإعادة المحاولة (`confirm_writes`)، وصفحة الدعم، و`mark_subscription_paid`، ومصروف بأصناف. التراجع: التطبيق `zad_agent_undo`، وتليجرام `zad_agent_undo_service` (`20261201040000`، تست `undo_service_test.sql`) بزرار `undo:<uuid>`. أداة جديدة تتضاف للفوري بس لو `previous_state` فيه كل عمود الكتابة بتغيّره.
- `recordAction(...)` لازم يفضل بنفس الجدول والـid والـprevious/next، عشان `zad_agent_undo` يعرف يرجّع.
- `member_id` إلزامي على المخزن والتفضيلات والأهداف (م٢.٦): trigger بيملاه بصف «أنا» لو مااتبعتش، و`payload.member_id` لازم يكون لنفس المستخدم وإلا `member_not_found` (بيتفحص عند إضافة صف جديد بس).
- أفراد البيت من غير حساب (v2 ١.٢، `20261231890000`، تست `household_person_test.sql`): `household.person_added {name, relation, age|birth_year}` و`household.person_removed {member_id}`. الثلاثة لازمين من العميل (مفيش تخمين)، النوع child/adult من العمر، حساب القاصر مرفوض، وصف «أنا» وصفوف مزامنة العيلة مابتتلمسش. الحدث من غير الاسم والعمر. المستهلك: `HouseholdPeopleCard` (في «عرّفني بيك» وشاشة الذاكرة) وأداة `add_household_person` (بكارت تأكيد: `CONFIRM_REQUIRED_TOOLS`). الباب والغلاف اتعدلوا بتعديل نصي على آخر تعريف.
- حقائق الذاكرة (٣.٤/٣.٧، `20261232130000`): `memory.fact_corrected {id,note}` و`memory.fact_frozen {id,frozen}` و`memory.fact_deleted {id}` على صفوف العميل نفسه بس؛ `zad_memory.changed_at`/`frozen`، والمجمّدة `zad_memory_upsert` بيرجّع لها `frozen` ومابيكتبش. تست `memory_fact_door_test.sql`. «مش صح» من الشات لسه ماتوصّلتش لأداة (متابعة).
- Flutter بيكتب من غلاف الموبايل `zad_commit_my_intent(p_kind, p_client_event_id, p_payload, p_occurred_at, p_trace_id)` (المستخدم من الـJWT، المصدر manual): مساعد `core/data/commit_my_intent.dart`. الأنواع المسموحة: المخزن، وP1.6b: `money.logged/updated/deleted/limit_set/category_budget_set` و`settings.emergency_fund_set`، و`debt.added/updated/deleted` و`obligation.added/updated/deleted` و`subscription.added/updated/deleted` (الإضافة بـ`item_id` = id الصف من الـOutbox وتكراره مابيعملش صف تاني)، وإعدادات الحساب: `money.limit_set` (بيكتب `balance_anchored_at` كمان) و`settings.cycle_start_set` (`day:null` = مسح) و`settings.market_set` و`settings.app_flag_set`، وقراءة الإشعارات `settings.notification_switch_set` وفك ربط تيليجرام `settings.telegram_unlinked` (كود الربط نفسه insert مباشر عن قصد: إثبات الهوية وماينفعش يدخل دفتر الأحداث)، والبيت: `maintenance.added/updated/deleted` (+`purchase_date`، وحقول العربية في `20261204120000`) و`document.saved/deleted` (الفنيين الموثوقين لسه مباشرة: مفيش نوع ليهم)، والمواعيد `appointment.added/updated/deleted` (الإضافة بـ`item_id` اختياري = id الصف من الـOutbox؛ تذكيرات وزيارات الأماكن `zad_place_*` لسه مباشرة، مفيش مجال ليها)؛ مراية `zad_user_budget` بتمشي لوحدها لأن الباب بيكتب `zad_users`. نوع جديد لزرار = يتضاف في قايمة الغلاف بميجريشن (انسخ تعريف الغلاف من **آخر** ميجريشن بيعرّفه، حالياً `20261209000200` (آخر أنواع: `trait.taste_set {item, liked, family_member_id?}` و`trait.taste_remove {taste_id}` لأذواق الأكل E33 7.9، الجدول `zad_member_tastes` مقفول والقراية `zad_member_tastes(p_member)` وللشيف/المنيو `zad_household_tastes` من غير أسماء، تست `member_tastes_test.sql`؛ وقبلها `family.member_profile_set {member_id, alias?, avatar_emoji?}` (اسم الفرد وإيموجي أفاتاره: هو لنفسه أو أدمن العيلة، فاضي = مسح؛ `20261231100000`، تست `member_profile_door_test.sql`، والـroster مابقاش يرجّع الاسم الافتراضي `20261231100100`)؛ وقبلها من `20261206400000`: `family.custody_delegated/…_accepted/…_declined/…_stopped`؛ وقبلها `family.custody_proposed/confirmed/declined/stopped` لجدول إقامة طفل بين بيتين مربوطين، جداول `zad_custody_children/schedules` مقفولة والقراية `zad_custody_view()` بس، تست `custody_schedule_test.sql`؛ وقبلها `trait.verdict {twin_id, verdict:right|wrong}` لسمات `zad_household_twin`، E33-1، و`clear` بيشيل «غلط»: «غلط» كتم ٣٠ يوم مش نهائية، المكتومة في `zad_my_muted_staples`، ميجريشن `20261203090000`، تست `household_twin_test.sql`؛ وقبله `family.link_invited/link_accepted/link_revoked` لربط البيتين، تست `home_links_test.sql`؛ وقبلها `purchase.received` لإتمام الطلب، manual بس ويعدّي على `money.purchase`، E13)، ومنها سمات البيت `trait.set/trait.end` (E26a: `newlywed/student_abroad/single_parent/alone` من «عرّفني بيك»، `shared/brain/data/household_traits.dart`)، وأنواع العيلة `family.chore_added/chore_pref_set/goal_added/spend_limits_set/fund_added/fund_contributed/challenge_added`) + تست `money_buttons_test.sql` أو `debts_buttons_test.sql` أو `settings_buttons_test.sql` أو `telegram_notifications_test.sql` أو `home_buttons_test.sql` أو `appointments_buttons_test.sql` أو `household_traits_test.sql`.
- **متابعة الحالات المزمنة (2.10، `20261231996000`، خلف `ZAD_CARE_PLANS`=1، مقفول افتراضياً):** `zad_health_context` اتوسّع (غدة/دهون/ربو/قلب/كلى)، و`zad_care_checks(user_id,condition,check_key,last_done,every_days)` للمتابعات (RLS للمالك + عيلة بمشاركة `medicines`). الكتالوج في `_shared/carePlans.ts` (وبيتطابق مع `care_catalog.dart`)؛ جملة «اسأل دكتورك» بس: مفيش جرعة ولا رقم مستهدف ولا تشخيص، وglucoseGuard شغال. العقل: `zad-brain/careContext.ts` (القارئ التالت المسموح له بجدول الحالة) بيحط قسم `care` في البرومبت وأداة `record_care_check`، والليل كارت `care_check` واحد في الأسبوع. **استثناء من الباب:** كتابة المتابعة من `zad_care_check_done` (التطبيق) أو الأداة (السيرفر) مباشرة، من غير حدث في الدفتر.
- E22 (الفاتورة المصوّرة ماتتحسبش مرتين، `20261130100000`): القرار في السيرفر. `zad_receipt_bank_candidates(total, spent_at, paid_with)` (والـ`_service` للبوت) بيرجّع مرشحي قناة البنك (مصروف أو تحويل إنستاباي أو سحب كاش أو إشعار مفتوح، من ٣ أيام قبل الفاتورة ليوم بعدها (`20261208000000`) و±٢٪، حتى لو الفاتورة كاش) بـ`suggested`: link/treat_as_withdrawal/separate. الكتابة من الباب: `money.logged` + `links_to` (مفيش صف تاني، التحويل بيبقى مصروف) و`money.reclassified_cash_withdrawal {item_id}` (في غلاف الموبايل). Dart مابيطابقش حاجة (`shared/scan/data/receipt_bank_door.dart`)، والبوت بيمشي على نفس الـRPC (`receiptBankMatch.ts` تحويل رد بس). تست: `receipt_twin_test.sql`.
- شرا واحد = صف فلوس واحد ودخول مخزن واحد (`20261208000100`..`000300`): إشعار البنك بعد فاتورة (`receipt`/`pharmacy`) بيتسأل عليه جوه ٣٦ ساعة؛ شطب «اتشرى» بيختم `zad_shopping_list.stocked_at` (التطبيق، و`complete_shopping_item` اللي بقى بيزوّد المخزن `tickRestock.ts`) وباب الشرا بيقفل السطر من غير تزويد تاني جوه ٣ أيام. بعد كل صرف كاش: «فاضل كام» (`cashLeft.ts` و`cash_left.dart`).
- صيانة العربية (`20261204120000`): العربية صف `is_car` في `zad_maintenance_items` وبنودها (oil/tyres/battery/insurance/licence) صفوف `car_id`+`car_task`. المستحق (تاريخ خلال ١٤ يوم، أو ٥٠٠ كم من قراءة كتبها العميل) محسوب في `zad_car_state` بس، والشاشة بتقرا `zad_my_cars`. التذكير `car_reminder` (`zad-brain/carReminder.ts`) من غير موديل. الفاضي = مش معروف.
- جدول الإقامة (E29، `20261206000000`): أدمن بالغ في بيت يقترح، وأدمن البيت التاني يوافق على `schedule_id` ده بالظبط (البيت نفسه عمره ما يوافق)، وأي طرف يوقف. فك الربط أو خروج المسؤول (اللي اقترح/وافق) أو الطفل بحسابه بيوقفه. القاصر والمتسجل طفل مايشوفش ومايكتبش. الطفل من غير حساب **مش** صف `family_members`: اسم بيكتبه كل بيت. «مين المسؤول في وقت» = `zad_custody_at` (داخلية، مش موصّلة بإشعارات ولا تصعيد). الكارت `family_custody_card.dart` تحت «بيوت مربوطة».
- التفويض المؤقت (`20261206400000`، تست `custody_delegation_test.sql`): `family.custody_delegated {child_id, until}` من أدمن البيت المسؤول دلوقتي بس، و`family.custody_delegation_accepted/declined/stopped {delegation_id}`. البيت التاني لازم يقبل، وأي طرف ينهي. الجدول وقف أو خروج اللي عرض/قبل = بيقف. **التصعيد لما يتبني: المسؤول = صاحب التفويض الشغال (`status='active' and ends_at > now()`) وإلا `zad_custody_at`.** آخر تعريف لـ`zad_commit_my_intent` و`zad_intent_family` و`zad_custody_view` و`zad_export_my_data` بقى في الميجريشن دي.
- `oneDoor_test.ts` بيفشل لو أي ملف في `zad-brain` (أو `_shared/doseDoor.ts`) كتب مباشرة في جدول من الـ١٦ اللي ورا الباب.

- **رادار الصيدليات (بند ٥١، `20261223000000`، تست `pharmacy_radar_test.sql` و`pharmacyRadar_test.ts`):** أكشن `pharmacy_radar`/`pharmacy_signal` في core-intelligence. المواعيد: مواقع السلاسل (`PHARMACY_CHAINS` فاضية لحد ما `pharmacy_chain_probe` يثبت صفحة) ← OpenStreetMap ← Google بحصة (`zad_places_quota_take`: ٣٠ يوم للمواعيد، ١٥٠ لـ`nearby_pois`). **مابيتخزنش من Google غير place_id**: لا كاش ولا إشعار باسم منه. الإشارات `zad_pharmacy_signals` من غير شخص، **مش من الباب عن قصد** (zad_events خط زمني): بموافقة `zad_set_pharmacy_sharing`، من الفاتورة (جوه `zad_record_purchase`) والزرارين ووصول الصيدلية. دوا حساس = `zad_sensitive_medicine` (القايمة تتزود هناك). **مفيش «متوفر» ولا دوا بديل.**
- **تصوير الدوا والروشتة (`20261231400000`، تست `medicine_scan_test.sql`):** أكشنز `identify_medicine_image`/`analyze_prescription_image` (رؤية Gemini بس، بالمكتوب بس، من غير logged) و`medicine_price_lookup` (بحث بنص المنتج وبلد العميل بس، كاش ٢٤ ساعة، سعر ليه مصدر وتاريخ، «رسمي» لدومين رسمي مؤكد بس: السعودية sfda، ومصر فاضية) في `zad-core-intelligence/medicineScan.ts` و`medicinePriceLookup.ts`. الموافقة (`zad_set_medicine_scan_consent`) شرط السيرفر قبل أي قراية، والطفل لأ. سعر الجيران (`zad_medicine_crowd_reports`، مقفول افتراضياً، بيتكتب من باب الشرا زي الرادار) بأرضية ٥ بيوت (`HEALTH_CROWD_MIN_HOMES`)، والـuser_id مابيرجعش. الشاشات في `features/pharmacy/presentation/medicine_*.dart`.

## قاعدة العمّال والتحقق (توجيه المالك ٢٠٢٦-١١-٢٩)

- **٢ عمّال بالكتير في نفس الوقت.** مراقبة الانتظار بخلفية واحدة من غير تكرار تقارير.
- **التحقق المحلي = ملف التست المستهدف بس.** ممنوع `flutter test` الكامل محلياً (الـCI بيعمله). ينطبق على `flutter test <ملف>` / `deno test <ملف>`.

## التستات (محلي، قبل أي كومِت)

```bash
cd supabase/functions && ~/.deno/bin/deno check zad-brain/index.ts zad-telegram-bot/index.ts && ~/.deno/bin/deno test -A zad-brain/ _shared/ _schema/
# SQL: حاوية Postgres اسمها zadpg. كل سطر في LIST بتاع edge-functions.yml = داتابيز جديدة والملفات بالترتيب، والأخير هو التست
db=t_x_$RANDOM; docker exec zadpg createdb -U postgres $db; for f in <chain>; do docker exec -i zadpg psql -U postgres -d $db -v ON_ERROR_STOP=1 -q < "$f"; done
# e2e (Postgres + PostgREST + كود العقل الحقيقي، مش الحي أبداً):
E2E_DB=t_e2e_x E2E_PORT=39xx E2E_REST=zad-e2e-rest-x bash supabase/sql/e2e/run_commit_intent_e2e.sh   # آخر سطر: e2e: all checks passed (بيشغّل كمان ساندوتش الزرار P1.6a: button_manifest.json + button_e2e.ts؛ حارسه في _schema/button_manifest_test.ts؛ job button-e2e في الـCI)
```
- السقالة (`supabase/sql/tests/*_scaffold.sql`) بتعيد شكل الجداول **زي الحي**: اقرا `information_schema` و`pg_constraint` بـSELECT بس.
- Mutation check: التست الجديد لازم يوقع لو الميجريشن بتاعته اتشالت.
- Flutter: `flutter analyze` (لازم «No issues found!») و`flutter test`. **ممنوع `flutter build` والمحاكي والـSDK داخل الكودسبيس** (المساحة): البناء والسكرين شوتس في `emulator-visual-check.yml` بالسحابة. اقرا `EXIT=` الحقيقي، مش آخر سطر في `| tail`.
- رحلات العميل (ضغط وكتابة وتأكيد النتيجة): `zad_flutter/test/support/journeys.dart`. محلياً `flutter test test/app/journeys_test.dart`، ونفسها بتتصوّر على المحاكي في `emulator-visual-check.yml` (سطور `ZADJOURNEY` في artifact الـdiagnostics).
- فحص السيرفر الحقيقي (يدوي، مش في الـCI): `scripts/qa/live_e2e.py` بأربع حسابات `qa-test-*@zad-qa.invalid` بس (المتغيرات وإزاي في رأس الملف). بيكتب صفوف على الإنتاج تحت الحسابات دي: امسحها بعد الفحص.

## قواعد مابتتكسرش

- شريحة واحدة = كومِت واحد = تحقق كامل. ماتقولش «خلص» من غير نتيجة تست اتشغّل **بعد** التغيير.
- الداتابيز الحية: SELECT بس للقياس. أي تغيير يبقى ميجريشن في الريبو والـCI ينشره. ممنوع `apply_migration` بإيدك، وممنوع `repair --status reverted`.
- RLS على أي جدول جديد. `family_id` اللي جاي من العميل مايتصدقش (`get_my_family_ids()`).
- النصوص العربي اللي **بتتطابق أو بتتخزن** (پارسر البنك، الفئات، الوحدات، البرومبتات) ماتتترجمش.
- الفلوس `Double` بـ`asMoney()`. مفيش DI framework.
- البرومبت: البيانات اللي جاية من العميل أو من الـOCR تفضل جوه بلوكات `=== SECTION ===`، والقواعد فوقها.
- Flutter: `ZadSpacing` و`ZadType` و`ZadColors`، وحالة فاضي حقيقية لكل لستة، والأهداف اللي بتتلمس ≥ ٤٤dp، و`showFieldDialog` للحقول. والـfeature مابيستوردش feature تانية (`feature_boundaries_test`).
- لغات الواجهة: `app_ar.arb` (القالب) و`app_en.arb` و`app_tr.arb` (+`app_ar_SA` للسعودي). **أي مفتاح جديد يتضاف للتلاتة** (`turkish_test.dart` بيقع). لغة كل فرد على جهازه وحسابه (`auth` user_metadata `app_language`، `shared/auth/application/account_language.dart`). السيرفر لسه بيرد بلهجة البيت العربي.
- الوقت المدني = منطقة السوق بتاعة الحساب (`accountTimeZoneProvider`)، مش الجهاز.
- **خصوصية العيلة (من غير فلاج):** رصيد أو هدف أو تسبيحة فرد تاني مابتتقراش في اللقطة (`zad-brain/snapshotFamily.ts`). `query_family`: رصيد السائل، ولو `admin` أرصدة الأطفال بس. صرف فرد تاني من أدوات المشاركة (`zad_family_shares`).
- **تليجرام خاص بس:** أي تحديث من جروب/قناة بيترمي في صمت، إلا شات الأدمن (`isAdminUpdate`) وجواه وظايف الأدمن بس (`adminRoute`، أول middleware). أي إرسال أو ربط لعميل بيعدّي على `isCustomerChatId` (`_shared/telegramChat.ts`، `zad-telegram-bot/boundChats.ts`).
- **الدعم والموظف (ميجريشن `20261206100000`، تست `support_replies_test.sql`):** كل تذكرة بتوصل `ZAD_ADMIN_CHAT_ID`، والأدمن يرد بـReply (أول سطر «تذكرة دعم <id>»). «موظف دلوقتي» (صفحة الدعم، `/human`، `open_support_ticket` بـ`live:true`) = تذكرة live: الرسايل في `zad_support_messages` والمساعد ساكت (من تليجرام: البوت؛ من التطبيق: صفحة الدعم)، وبتتقفل من أي طرف أو بعد ٣ ساعات خمول (`zad_support_close_stale`).
- `supabase/config.toml` فيه `verify_jwt` لكل فانكشن، ماتشيلوش (بوت التليجرام هيقع).
- الموديلات: Gemini (٥ مفاتيح `ZAD_API_KEY_1..5`) وبعده Groq `openai/gpt-oss-120b`. الـsecret بيغلب الـdefault اللي في الكود. الرؤية (قرار المالك ٢٠٢٦-١٢-٠٦، ZDR على الـ٢١ حساب Groq): Groq هو الحارة الأساسية لكل الصور (`ZAD_GROQ_VISION_MODEL`، الافتراضي `qwen/qwen3.8-27b`)، و`ZAD_PAID_KEY_n` **اختياري** (مش هيتضاف قبل ~٢٠٠٠ عميل؛ لو موجود ياخد أولوية للحساس: سكر، دوا، روشتة، كشف، جدول)، ومسبح جيميناي المجاني آخر حل للثلاجة والفاتورة والجدول بس. صور السكر والدوا والروشتة والكشف مابتروحش للمجاني أبداً: لو الحارات فشلت بيرجع ٢٠٠ و`ok:false` والعميل يكتب بإيده، ومفيش ٥٠٣ بسبب غياب المفتاح المدفوع. الفاتورة على Groq لازم مجموع أصنافها يطابق الإجمالي وإلا بتنزل للي بعده. التفاصيل في `zad-core-intelligence/visionLanes.ts`.
- الخصم مرة واحدة لكل طلب (`20261206200000`، تست `charge_once_test.sql`): `zad_charge_once` للمسح والصوت (المفتاح = بصمة المحتوى، `_shared/requestKey.ts`) وللشات (`request_id` = معرف رسالة التطبيق، ثابت مع «جرّب تاني»، + بصمة النص). الإعادة مابتخصمش (حد ١٠)، وفشلها مابيرجّعش خصم الأولى. أي طلب جديد بيخصم من الرصيد لازم يعدّي بمفتاح. **بوت تليجرام لسه من غير مفتاح.** سقف اليوم (W4) بيخصم للروتينية بس: غيرها بتتخصم من البوابة التجارية.
- العمولة (F1): مفيش لينك أمازون أو SHEIN يوصل للعميل من غيرها. السيرفر `_shared/commissionLinks.ts`، التطبيق `commissionUrl` (`shared/affiliate/domain/affiliate.dart`)، وروابط `zad_shein_picks` بـ`sheinPickLink` من نفس الملف (صفحة shein.com العادية بتتشال). SHEIN بس لو اللينك جه من القاعدة في نفس اللفة؛ ماتخترعش باراميترات أفلييت. حارس الباب: `_shared/commissionDoor_test.ts` (ماتبنيش رابط `amazon.*`/`shein` بإيدك، عدّي على الباب). وحارس التطبيق: `test/architecture/commission_door_test.dart` (أي ملف جديد بينادي `launchUrl` يتسجل بسببه). لينكات DCM بـ`commissionTrackedUrl` (تحويل تتبع من طرف تالت مابيتلمسش، ودومين أمازون/SHEIN المباشر بيعدّي على الباب)، وملخصات أدوات بوت تليجرام بـ`commerceSummary`/`commerceTurn` (`zad-telegram-bot/telegram.ts`).
- متاجر مشهورة وصفحات رائجة (بند ٥٢، `20261231820000`، تست `popular_stores_test.sql` و`_shared/popularStores_test.ts`): `zad_popular_stores` (EG/SA، صفحات رئيسية من غير باراميترات) و`zad_trending_pages` (هاشتاجات عامة بفئة). القراية مخصصة لكل عميل في `loadPopular` (chatDeals): سماته الشخصية من `zad_my_all_traits` (دليل ≥ ٣) ونواقص بيته، من غير سمات = ترتيب البلد. اللينكات بـcommissionUrl وSHEIN من `zad_affiliate_offers`. الكرون الأسبوعي `zad-trending-pages` (Apify عبر `_shared/apifyPool.ts`، نفس سر `ZAD_TREND_CRON_SECRET`) مقفول لحد `ZAD_TRENDING_SCRAPE=1`، ومابيبعتش أي بيانات عميل. الجزء ٢ (`20261231830000`): AE/KW/QA/BH/OM/TR، والتطبيق بيعرضها في صفحة العروض حسب بلد الحساب (`popularStoresProvider`، `PopularStoresSection`) وبيفتحها في المتصفح الخارجي بعد `commissionUrl`.
- العروض الذكية (٤٩/٥٢): `find_deals` (`chatDeals.ts` + `chatShop.ts`) لينك الشرا بالعمولة الأول وعمره ما يتقال «الأرخص»؛ «أرخص بكذا» بس لنفس العبوة من فواتير الحساب نفسه (`paidBefore`). وضع الأطفال (`family_members.role=child`) من غير ترشيح شرا. تركيا: متاجر محلية من غير تاج ولا SHEIN. السينما والخروجات والمطاعم والسفر جوه `find_deals` (`outings.ts`): بحث حقيقي بمصدره وصرف الحساب نفسه.
- مين في البيت (٧٫٨): `zad_home_presence` (بالغ + مشاركة مقفولة افتراضياً، قديم ١٤ ساعة = مش معروف)، `shared/presence/` (واي فاي البيت بصمة مملّحة، وإلا موقع foreground)، الخلفية `zad_geofence/Presence.kt` بتشوف «مفيش واي فاي» بس. توجيه الطوارئ بيزوّد بس ومابيقراش جداول الصحة.
- مفيش Mem0 ولا Graphiti ولا LangGraph (قرار م٩.٤). الذاكرة بتتبني جوه Postgres.
- بحث الذاكرة الهجين (P3.2، `20261129100000`): `zad_memory_hybrid_search(user, text, embedding?, limit, member?)` = رجل نص (`zad_arabic_norm`) + رجل cosine بـRRF، service_role بس، موصّل في zad-brain خلف `ZAD_HYBRID_MEMORY` (مقفول افتراضياً، الرجوع للبحث الدلالي القديم؛ `hybridMemoryWiring.ts`). الـCI (`sql-tests` و`button-e2e`) على `pgvector/pgvector:pg17` فتستات الـembedding (`vector_schema_test` و`memory_heals_test` و`memory_time_entities_test` و`memory_occasions_test` و`memory_hybrid_search_test`) بتشتغل في كل PR.

- أسئلة البداية (مصدر الدخل + يوم القبض): **الموديل مابيسألش عنهم أبداً** (`NEVER_ASK_PAY_RULE`). السيرفر بيلزق نص ثابت لكل لهجة (`zad-brain/coldStartAsk.ts`) ويسجّل `zad_cold_start_asks (user_id,key)` قبل الإرسال: كل مفتاح مرة للأبد، من الشات ولحظات السؤال. لو التسجيل فشل مفيش سؤال.

## فين إيه

| الحاجة | المكان |
|---|---|
| تسليم سريع للجلسة | `docs/agent/HANDOFF.md` |
| تفاصيل المحرك P1–P4 والفلاجات (بالطلب) | `docs/agent/ENGINE_REFERENCE.md` |
| **الخطة الشغالة: خطة الحلم** (المالك وافق ١٢/١٢: حالة كل PR، و«كمّل من هنا»، وأماكن الكود) | `docs/agent/ZAD_ECOSYSTEM_PLAN.md` |
| **الخطة القديمة** (شرايح P0…P4، القرارات، المرفوض، الحقائق المقاسة، فريق التنفيذ) | `docs/agent/ZAD_FAMILY_PLAN.md`: للتاريخ |
| الخطة القديمة (م١…م٩، اتقفلت ٢٧/١١) | `docs/agent/ZAD_OR_PLAN.md` (مرجع) |
| آخر جلسة وفخاخها | آخر قيد في `docs/agent/SESSION_LOG.md` |
| مسح الحساب بعد المهلة | `zad_purge_account_data` (ميجريشن `20261203080000`) + الفانكشن `account-storage-purge` للملفات (Storage API، سر `ZAD_PROACTIVE_CRON_SECRET`). جدول أو عمود جديد بيشاور على شخص: cascade على `auth.users`، أو يتعالج في الدالة، أو يتسجل بسبب في `_schema/account_purge_test.ts`. تست `account_purge_test.sql` |
| شغل الواجهة | `docs/agent/UI_OVERHAUL_STATUS.md` (حدّثه في نفس الكومِت) |
| Flutter: الاتفاقات والفجوات | `docs/agent/FLUTTER_MIGRATION.md` |
| قناة البنك (ماتشددش الفلترة من غير قياس) | `docs/agent/BANK_NOTIFICATION_CHANNEL.md` |
| توزيع الشغل على عمّال | `.claude/skills/orchestrate-workers/SKILL.md` (المراجعة والدمج) و`.claude/skills/external-workers/SKILL.md` (NVIDIA وGemini وGroq عبر opencode) |
| مواصفات شرايح م٣ الجاهزة للعمّال | `.claude/tasks/<slice>/TASK_WORKER.md` (مش متتبعة في git) |
| الترندز / تيك توك / العروض مابتوصلش | `docs/agent/SEARCH_HEALTH_RUNBOOK.md` |
| دورة الصنف (خلص ⇒ قايمة ⇒ اتشرى) | خلص: صفه بيفضل بتاريخه ويختفي من «بيتي» وينزل القايمة (التطبيق `addShortages`، والشات `zad-brain/ranOut.ts`). قرب يخلص: شارة على الصنف وسطر واحد. شطب السطر من التطبيق (`ShoppingController.buy`) بيزوّد صف المخزن من الباب (`inventory.added` + قراية `purchase`)، وإلغاء الشطب بيرجّعه. مكان واحد لـ«هشتري إيه»: قايمة التسوق |
| «نفس المنتج؟» (نوع + صنف + ماركة) | `supabase/functions/_shared/productKind.ts` ونسختها `zad_flutter/lib/shared/inventory/domain/product_identity.dart`، وأمثلة مشتركة `zad_flutter/test/fixtures/product_identity_cases.json`. المية والملح والسكر والبيض مخزون واحد بأي ماركة، والباقي كل صنف لوحده، وكلمة مش معروفة = الاسم لوحده. السؤال للملتبس بس (`unclearPair`). `STAPLE_GROUPS` لمطابقة العروض بس |
| عرض قديم أو من غير مصدر (بوابة الحداثة) | `supabase/functions/_shared/dealFreshness.ts` ونسختها SQL `zad_deal_fresh` (ميجريشن `20261202190000`)؛ أي تغيير في القاعدة يتعمل في الاتنين |

## آخر الجلسة

علّم مربع الخطة في الكومِت اللي بيقفله، وضيف قيد في `SESSION_LOG.md` (اتعمل إيه، واتقاس إيه، والمالك قال إيه، وفاضل إيه، والفخاخ)، وحدّث الملف ده لو حاجة فيه اتغيرت.

## «حاجتي أنا» والدورة (بند ٩ + ٥٧)
- `zad_private_rows` (`20261224000000`، تست `private_space_test.sql`): صفوف مشفرة على الموبايل (XChaCha20-Poly1305، `cryptography`)، المفتاح في keystore الموبايل ومفتاح استرجاع هو المفتاح نفسه؛ السيرفر مايقدرش يقراها. RLS للمالك بس. **استثناء من الباب:** التطبيق بيكتب في الجدول مباشرة (الباب بيسجل في دفتر الأحداث). ممنوع أي فانكشن أو ميجريشن تانية تقراه (`_schema/private_space_test.ts`). النوع جوه المشفر.
- التطبيق `features/private_space/`: مخفية عن حساب الطفل ووضع الأطفال وقبل ما العيلة تتقرا (`privateSpaceAllowedProvider`)، قفل برقم سري، تقدير الدورة على الموبايل بمدى، وتذكير محلي كلامه عام. مصاريفها مابتدخلش الميزانية. مش مبني: بصمة، مشاركة بالاسم، قاصر، ترشيحات متاجر.

## E33 7.5 و7.11
- أقول ولا أسكت: `_shared/or/speakDecision.ts` (أهمية × ثقة × تكلفة المقاطعة) جوه `attentionDecisions` قبل `planMessages`؛ أولوية ٠–١ والحرج مابيتسكتوش؛ السكوت `held_reason=low_value`.
- بصمة الصرف: نوع `spend_pattern` في `zad_household_twin` (`traits.ts`). التطبيق الجديد بيقرا `zad_my_all_traits`/`zad_my_all_muted_traits`؛ القديمين من غير النوع عشان النسخ القديمة.
