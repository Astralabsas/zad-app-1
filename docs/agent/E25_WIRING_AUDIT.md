# فحص ربط الواجهة بالسيرفر (٢٠٢٦-١٢-٠١، فرع `feat/f3-places-offers`)

اتعمل بالـgrep (كشّافين Haiku ومراجعة المدير). **حدود الفحص:** وجود الاسم في المايجريشنز أو الـfunctions بس؛ باراميترات الـRPC وأسماء الـactions جوه الفانكشنز مااتفحصتش كلها، ومفيش تجربة على سيرفر حي.

## الخلاصة

- **مفيش نداء من الواجهة لاسم مش موجود في السيرفر.**
- **مفيش بيانات وهمية ظاهرة كأنها حقيقية.** الموجود: اختيارات ثابتة ونصوص أمثلة. حاجة واحدة تتراجع: `kStatementSampleCurve` (`statement/presentation/statement_world_scene.dart:14`) بيتعرض كـfallback في سطر ٨٦.
- `home_shein_strip.dart` بيرجّع لستة فاضية عند الفشل بس (سليم). `brain_family_screen` بوابة تنقل بس (سليم).

## جدول الشاشات

| الشاشة | بتقرا من |
|---|---|
| الرئيسية | `zad_view_home`، `zad_budget_state`، `zad_home_state`، `zad_life_circumstances`، `zad_appointments`، `zad_users`، `zad_user_budget`، `zad_shein_picks`، `affiliate_clicks`، `amazon-creators-search` |
| بيتي (household) | `zad_view_house`، `zad_view_home` |
| فلوسي (finances) | `zad_view_money` |
| المعاملات | `transactions_repository` عبر الـcontroller (السلسلة مااتتبعتش) |
| تحليل الصرف | `zad_user_budget`، `zad-brain` (spending_behavior / debt_plan) |
| الديون / الالتزامات / الاشتراكات | `zad_debts`، `zad_obligations`، `subscriptions_controller`، `fetch_live_deals` |
| الادخار | `sinking_funds`، `seasonal_events`، `seasonal_event_windows`، `family_financial_challenges`، `financial_challenge_progress` |
| العيلة | `family_members`، `family_groups`، `zad_create/join_family`، `zad_family_my_zones`، `zad_family_chat_consent_view`، `zad_family_member_view` |
| تبويبات العيلة والشات | `chat_messages`، `zad_family_chat_state/mark/typing_set`، `zad_family_poll_vote/close`، `family_chores`، `family_chore_preferences`، `family_goals`، `family_tasbiha`، `zad_transactions`، `zad_user_budget`، `zad_view_kid_home`، دلو `family-chat` |
| وضع الطفل | `zad_view_kid_home` |
| التسبيحة | `family_tasbiha`، `family_tasbiha_challenges`، `tasbiha_challenge_progress` |
| المخزن | `zad_view_pantry`، `zad_pantry_learning`، `zad_household_members` |
| قايمة الشرا | `grocery_suggestions`، `estimate_price` |
| الصيدلية | `zad_view_pharmacy`، `zad_pharmacy_items/doses`، `zad_family_pharmacy_save/log_dose` |
| المسح / الكشف | `analyze_inventory_image/medicine_image/receipt/statement` |
| الشيف | `recipe_details` |
| الأسعار | `fetch_live_market_prices` |
| العروض / جنبك | `zad_coupons`، `zad_notification_offers`، `zad_affiliate_offers`، `deal_signal`، `home_deals` |
| أماكني | `zad_place_reminders`، `zad_place_visits` |
| المواعيد / الصيانة / المستندات | `zad_appointments`، `agent_tasks`، `booking_check`، `zad_maintenance_items`، `zad_trusted_technicians`، `zad_documents` |
| العقل والذاكرة | `zad_memory*`، `zad_customer_profile`، `user_behavior_profile`، `zad_brain_runs`، `zad_brain_queue`، `zad_insights`، `agent_actions`، `zad_agent_undo`، `zad_agent_messages`، `zad_guard_events`، `zad_my_held_messages` |
| الشات والصوت | `zad-brain agent_turn`، `zad_agent_undo`، `zad_report_reply` (مسار الصوت مااتتبعش) |
| الرفيق | `zad_companion_*`، `zad_game_reward`، `verify-purchase` |
| البروفايل / الإعدادات / التعريف | `zad_users`، `zad_user_budget`، `family_members`، دلو `avatars`، `zad_export_my_data`، `delete-account` |
| الإشعارات / البنك / تليجرام / الدعم | `app_notifications`، `zad_notification_switches/reads`، `zad_register_device_key`، `telegram_bindings`، `zad-support` |
| الإنجازات / الأهداف / التنبيهات / الأفلييت | `user_achievements`، `price_index`، `agent_goals`، `zad_seed_life_goal`، `zad_fcm_tokens`، `affiliate_products` |

## الجاهز في السيرفر ومحتاج توصيل

| الحاجة | الحالة | الشريحة |
|---|---|---|
| `zad_view_family_home` (مخزن، أدوية، مهام، ميزانية العيلة، الأفراد) | من غير قارئ | E26c صالة البيت |
| الأفراد وحضورهم | `zad_view_family_roster` وليه قارئ | يتستعمل في E26c |
| `zad_household_traits` | بيتكتب من الباب بس، من غير قارئ في الواجهة ولا الفانكشنز | E26a/b |
| قرارات الـOR (ترند، ريستوك، نقص دوا، تنبيه الشريك) | **اتوصلت (E15، ٢٠٢٦-١٢-٠٢):** `stock_signals` على `zad-core-intelligence` + شاشة «أرقام بيتك» في صفحة العقل. تنبيه الشريك (`partnerPantryAlert`) لسه مااتعرضش (تحت) | E15 |
| موديولات `_shared/or` من غير مستدعي | القايمة في `E25_TEAM_NOTES.md` | E15 |

## تصحيح لفحص الفجوات

`zad_guardian_scorecard` **مش سكور أفراد**: ده نسبة الرد على إشعارات الحراس، للأدمن بس. **سكور الفرد مالوش كود خالص** ومحتاج تعريف من المالك قبل E26c.

## قرار E26b: مصدر واحد لرقم «المصروف» وكارت الرصيد (٢٠٢٦-١٢-٠٢)

- **المصدر الوحيد:** `snapshot.spent` من `zad_budget_state` (السيرفر). هو نفس الرقم اللي الرصيد بيتحسب منه (`الرصيد = الافتتاحي + الدخل - المصروف`)، ومحسوب من مرساة الرصيد (`balance_anchored_at`) لو موجودة، ومن بداية الدورة لو لأ. مفيش ميجريشن جديدة لأن العرض فيه الرقم أصلاً.
- **اللي اتغيّر:** `monthly_limit_sheet.dart` كان بيجمع مصروفات الدورة من المعاملات في Dart (508.65) والكارت بيقرا `snapshot.spent` (٠) فالمستخدم يشوف رقمين. دلوقتي العنوان بيقرا `snapshot.spent` ("المصروف المحسوب في الرصيد")، والقايمة تحته اسمها «معاملات الدورة» من غير مجموع، لأنها لسه بتعرض كل مصروفات الدورة للتعديل والحذف حتى قبل المرساة.
- **كارت الرصيد:** الرقم الكبير = `snapshot.remaining` (الرصيد الفعلي، `BudgetView.balance` بعد خصم المصروف المعلّق محلياً بنفس قاعدة `spendable`)، وتحته «المتاح للصرف الحر» = `available` (الرصيد - المحجوز)، والمحجوز في الشيبس. مفيش حساب جديد في Dart.

## E15 (٢٠٢٦-١٢-٠٢): أرقام السيرفر في الواجهة

- **الباب:** `action: stock_signals` على `zad-core-intelligence` (`stockSignals.ts`، قراية بس، القاصر 403 ويقفل لو الفحص فشل). Dart: `brain/data/stock_signals_remote.dart` ← `brain/presentation/stock_signals_screen.dart` (كارت «أرقام بيتك» في صفحة العقل). مفيش منطق في Dart: بيقرا ويعرض ومعاه `source` لكل رقم.
- **اتعرض:** حالة المخزن «خلص / قرب يخلص» بالدورة (`restockVerdict`) وضروري/عادي (`isEssential`، أو اختيار البيت `staple`)؛ الدوا بالجرعة (`medicineRunOut`، والدوا عند الطلب مكتوب «من غير توقع»)؛ ترند الجمهور (`zad_trend_surges_read`، ≥٥ بيوت)؛ توفر الجمهور للأصناف الناقصة (`rankStoresForItem`)؛ ارتفاع الأسعار (`price_index`، وسيط ١٤ يوم مقابل ١٥–٦٠، ٣ ملاحظات في كل جهة، ≥١٠٪)؛ الفواتير مقابل نفس الشهر السنة اللي فاتت (أرقام فعلية).
- **قنوات مقفولة/ناقصة بوضوح:** `ZAD_SEASONAL_BILLS` مقفول فمفيش «المتوقع» (الشاشة بتقول إنه مقفول لحد ما يتقاس)؛ `ZAD_CALIBRATED_TSB` مقفول بالأرقام (`E15_FORECAST_MEASUREMENT.md`). قناة اتعذّرت بتتقال «ماتقراش» مش «مفيش».
- **ميزانية الانتباه + التراجع:** الاقتراحات («ضيفه للقايمة») بتتختار بـ`planMessages` (٣ وحدات في اليوم، والدوا الخالص حرج ومابيصرفش منها) والمؤجل بيتقال. الضغطة بتنده `zad_stock_suggestion_add` (`20261202060000`) اللي بيسجّل `agent_actions` فـ`zad_agent_undo` بيمسح السطر (SnackBar «تراجع»، وصفحة «اتعلّمت الأسبوع ده» بتعرضه).
- **اللي لسه من غير شاشة (وليه):** `partnerPantryAlert` وتنبيه الشريك: مفيش قرار محسوب بيتخزن، بيتحسب وقت التنبيه بس؛ يحتاج view لو المالك عايزه كارت. `basketMilp` ظاهر في معمل زاد من E27d. ميزانية الانتباه للرسايل (`memberMorningDigest`، `voiceMoments`) شغالة في السيرفر من قبل ومالهاش شاشة (مش قرار رقم).
- **حدود:** تست SQL اتشغّل محلياً على Postgres 17 (zadpg)، واتعمل mutation check (٤ تعديلات اتمسكوا)؛ الـCI هو الحكم الأخير. قياس الدقة على بيانات مُحاكاة مش حية.

## سلسلة الدوا ← المسؤول الواحد ← الصيدلية (٢٠٢٦-١٢-٠٢، تجريبية)

- **الرابط الكامل:** `zad_pharmacy_items` (رصيد وجرعات) ← `zad_medicine_task_candidates` ← `planMedicineTasks` (TS، `medicineRunOut` + `planMessages` + ساعات الهدوء) ← `zad_medicine_task_open` (مهمة `family_chores` + فعل `agent_actions` + رسالة `CHORE_ASSIGN`) ← كارت `MedicineTaskPanel` في الشات وفي `MedicineTasksStrip` ← `zad_family_chore_respond` (قبول/رفض) ← `zad_medicine_task_done` (تسجيل التوريد عبر الـoutbox) ← `zad_pharmacy_restocks` والرصيد. كل RPC له مستهلك في نفس الفرع؛ لا RPC يتيم.
- **الباب الوحيد:** الكتابة كلها من RPC سيرفر (`zad_family_chore_respond` الموجود، والتلاتة الجداد)، مفيش كتابة مباشرة من Flutter ولا من TS غير `app_notifications` (زي E10). `oneDoor_test.ts` EXIT=0. التوريد مش مجال في `zad_commit_intent` (مفيش `pharmacy.restocked` في الباب ولا في غلاف الموبايل): `zad_pharmacy_restock` الموجود بيدخل بالمثل مباشرة، فالمهمة بتكتب نفس صف التوريد جوه RPC وبتتسجّل وبتتراجع بـ`zad_agent_undo`. لو المالك عايز التوريد كمان يدخل دفتر `zad_events`: يتضاف نوع `pharmacy.restocked` للباب (شريحة E14).
- **Realtime:** `family_chores` اتضافت لـ`supabase_realtime` ولـ`kHouseholdTables`؛ تغيّر الحالة (فتح، قبول، إنجاز) بيوصل للكارت وشريط الصيدلية بالـ`family_id`. التست بيغطي الطريق من الحدث لحد الحالة على الشاشة بقناة مزيفة؛ القناة الحية نفسها مش مختبرة هنا.
- **أوفلاين:** التوريد في الـoutbox (`medicine_task_done:<chore>`)، تست بيثبت إنه يتحط في الطابور من غير نداء للسيرفر، وإن الضغط مرتين مدخل واحد، وإنه يتبعت مرة واحدة لما النت يرجع، وإن الرفض بالكلام dead letter. القبول والرفض (`zad_family_chore_respond`) لسه أونلاين بس زي باقي E27c (مفيش outbox لشات/مهام العيلة).
- **فجوات معروفة:** كرون E10 محتاج السر اليدوي في الـVault؛ دوا بالغ لنفسه ماله مهمة (قرار خصوصية)؛ قبول/رفض المهمة أوفلاين مش مدعوم.
