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
| قرارات الـOR (ترند، ريستوك، نقص دوا، تنبيه الشريك) | مابترجعش في أي view | E15 |
| موديولات `_shared/or` من غير مستدعي | القايمة في `E25_TEAM_NOTES.md` | E15 |

## تصحيح لفحص الفجوات

`zad_guardian_scorecard` **مش سكور أفراد**: ده نسبة الرد على إشعارات الحراس، للأدمن بس. **سكور الفرد مالوش كود خالص** ومحتاج تعريف من المالك قبل E26c.

## قرار E26b: مصدر واحد لرقم «المصروف» وكارت الرصيد (٢٠٢٦-١٢-٠٢)

- **المصدر الوحيد:** `snapshot.spent` من `zad_budget_state` (السيرفر). هو نفس الرقم اللي الرصيد بيتحسب منه (`الرصيد = الافتتاحي + الدخل - المصروف`)، ومحسوب من مرساة الرصيد (`balance_anchored_at`) لو موجودة، ومن بداية الدورة لو لأ. مفيش ميجريشن جديدة لأن العرض فيه الرقم أصلاً.
- **اللي اتغيّر:** `monthly_limit_sheet.dart` كان بيجمع مصروفات الدورة من المعاملات في Dart (508.65) والكارت بيقرا `snapshot.spent` (٠) فالمستخدم يشوف رقمين. دلوقتي العنوان بيقرا `snapshot.spent` ("المصروف المحسوب في الرصيد")، والقايمة تحته اسمها «معاملات الدورة» من غير مجموع، لأنها لسه بتعرض كل مصروفات الدورة للتعديل والحذف حتى قبل المرساة.
- **كارت الرصيد:** الرقم الكبير = `snapshot.remaining` (الرصيد الفعلي، `BudgetView.balance` بعد خصم المصروف المعلّق محلياً بنفس قاعدة `spendable`)، وتحته «المتاح للصرف الحر» = `available` (الرصيد - المحجوز)، والمحجوز في الشيبس. مفيش حساب جديد في Dart.
