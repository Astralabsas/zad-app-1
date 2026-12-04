# E24 عقل العيلة المشترك (Family Brain Relay): المواصفة وما اتنفّذ

**الثوابت (قرار المالك ٢٠٢٦-١١-٣٠):** (١) السيرفر هو الباب الوحيد: التوجيه وفحص المخزون (available/missing) والكوتا كلها في Edge Functions/SQL؛ Flutter والبوت واجهات عرض بس. (٢) جداول موجودة فعلاً بس، من غير جداول جديدة تتعارض. (٣) الخصوصية والسقف زي ما هم في السيرفر. المرحلة ٢ (الاستباقية، ١–٢ تنبيه يومي للشريك) مش هنا.

## الجداول والدوال الحقيقية (مؤكدة بالـgrep)
| الغرض | الاسم | المرجع |
|---|---|---|
| العضوية/الشريك | `family_members(id, family_id, user_id, role, alias)` — الشريك = عضو تاني بنفس `family_id` | `20260912220000_backfill_family_tables.sql` |
| شات العيلة | `chat_messages` (`sender_id` نص = `family_members.id` أو `'zad_ai'`) | نفس الملف + guard في `20261003120000_family_chat_by_consent.sql` |
| الكتابة من السيرفر | trigger `zad_chat_messages_guard` بيعدّي لما `auth.uid()` فاضي (service role) أو `zad_family_ledger_open()` | `20261003120000_*`، `20260921150000_*` |
| الموافقات | `zad_family_shares(owner_id, viewer_id, scope, status)` ودالة `zad_family_share_granted(viewer, owner, scope)` | `20261001130000_family_shares_by_consent.sql`، `_shared/familyMembers.ts` |
| موافقة قراءة العقل للشات | `zad_family_chat_consent` | `20261003120000_*` |
| تليجرام | `telegram_bindings(user_id, chat_id, bound_at)` | `20260730150000_telegram_bindings.sql` |
| الإرسال | `sendTelegramMessage` (`zad-telegram-bot/index.ts:301`)، `_shared/outbound.ts` | |
| المخزون | `zad_inventory(user_id, member_id, item_name, quantity)` (لكل مستخدم، مش عيلة) | `20261122230000_member_id_required.sql` |

**غير موجود:** `family_facts` (ماتخترعش اسمه)، جدول شريك، مخزون على مستوى العيلة. `zad_household_members` بيت الفرد نفسه (self/adult/child/elder) مش العيلة، **ماتستخدمهوش للتوجيه**.

## القرار الوحيد المطلوب (متوافق مع النمط الموجود)
المخزون مالوش scope في `zad_family_shares` (الموجود: medicines/spending/tasks). فحص مخزون الشريك لازم موافقة صاحبه: **أضف scope `pantry`** لـ`zad_family_shares_scope_check` (مايجرتش على جدول جديد) واستعمل `zad_family_share_granted(viewer, owner, 'pantry')`. من غير موافقة: الرد «مش مسموح» ومفيش تسريب لوجود الصنف.

## المطلوب (شريحتين، كومِت لكل واحدة)
**E24.1a — منطق خالص + SQL (من غير توصيل):**
1. migration جديدة بعد `20261130100000_receipt_bank_twin_rpc.sql` (آخر واحدة، والاسم يبدأ بتاريخ أكبر): توسيع `scope` بـ`pantry` (drop/add constraint، idempotent) ودالة SQL `zad_family_partners(p_user uuid)` (security definer، `revoke` من public/anon، grant لـservice_role بس) ترجّع شركاء نفس العيلة (`user_id`, `member_id`, `alias`, `chat_id` من `telegram_bindings` لو `bound_at` مش null).
2. `supabase/functions/_shared/familyRelay.ts` (دوال خالصة): `resolvePartner(partners, hint)` (اسم/alias/role؛ لو أكتر من واحد يطابق ⇒ `ambiguous` مايخمنش، زي `pickKinMember`)، `decideRelay({partner, pantryGranted, dailyCount, cap})` ⇒ `send | not_allowed | capped | no_partner | ambiguous`، `pantryAnswer(rows, item)` ⇒ `available | missing` بالمطابقة الموجودة في المشروع (`groceryLexicon.ts`).
3. تستات: `_shared/familyRelay_test.ts` (deno) + `supabase/sql/tests/family_partners_test.sql` (شريك من عيلة تانية ما يظهرش؛ غير الموافق مايتسألش). وضيف سطر الـSQL test في `.github/workflows/edge-functions.yml` بعد آخر سطر مشابه.
**E24.1b — التوصيل (بعد مراجعة 1a):** دالة Edge على السيرفر تستعمل 1a: تكتب في `chat_messages` بـservice role (`sender_id` = member id للمرسل، أو `'zad_ai'`)، وتبعت لتليجرام الشريك لو متربط، وتعدّ الإرسال لسقف اليوم (نعيد استخدام نمط `decideNotificationPush`/`zad_bot_notification_push`، **سقف التوجيه المباشر مستقل** ومقترح ١٢ زي الموجود). التطبيق والبوت بيستدعوا نفس الدالة؛ مفيش منطق توجيه في Flutter.

## ممنوع على البنّا
`apply_migration`، `flutter build`، الدمج، تغيير `config.toml`، لمس `zad-brain/index.ts` في 1a، أي جدول جديد، أي منطق في Flutter. شغّل `deno check` و`deno test -A` للملفات بتاعتك وارجع بالـ`EXIT=` الحقيقي.

---
## E24.1b — التوصيل (تحديث ٢٠٢٦-١١-٣٠ بعد خريطة الكشّاف الثانية)

**الباب الوحيد الفعلي = `zad-brain`:** التطبيق والبوت الاتنين بيبعتوا النص لـ`agent_turn` والموديل بيختار أداة من `CHAT_TOOLS` (`zad-brain/chatTools.ts:9`). فالتوصيل = **أداتين جداد في العقل**، ومفيش منطق في Flutter ولا في البوت، وSنفس الدالة بتخدم القناتين.

### الأدوات
- `relay_to_partner { to: string, text: string }`: يبعت رسالة لشريك العيلة.
- `ask_partner_pantry { to: string, item: string }`: يسأل «عند <الشريك> <الصنف>؟»، والرد available/missing بس.

### التنفيذ (ملف جديد `zad-brain/execFamilyRelay.ts` + case في `execStoresPlans.ts` على نمط `start_family_poll` سطر ~274)
1. `zad_family_partners(userId)` (service role) ← `resolvePartner` من `_shared/familyRelay.ts`. `none/ambiguous` ⇒ رد واضح للموديل («ماعرفتش مين»/«أكتر من واحد: …») من غير تخمين.
2. `pantry`: `zad_family_share_granted(viewer = المرسل, owner = الشريك, 'pantry')`، وبعدين `zad_inventory` للشريك + `pantryAnswer`. غير مسموح ⇒ `not_allowed` بنفس صيغة الرد في حالة الصنف الموجود والمفقود (مفيش تسريب).
3. **السقف من غير جدول جديد:** `dailyCount` = عدد صفوف `chat_messages` بـ`sender_id` = member id للمرسل و`metadata` فيها `"relay": true` في آخر ٢٤ ساعة. السقف ثابت `RELAY_DAILY_CAP = 12` في `familyRelay.ts`. `decideRelay` يقرر.
4. `send` ⇒ insert في `chat_messages` (`family_id`, `sender_id` = member id المرسل، `message`, `message_type` عادي، `metadata` = `{"relay":true,"to":<member id>}`). الـtrigger الموجود (`20260929100000_family_chat_push.sql`) هو اللي بيدفع الإشعار؛ **قبل ما تضيف إرسال تليجرام بنفسك** اقرا الـtrigger وتأكد هل بيغطي تليجرام. لو لأ: ابعت عبر `sendTelegramMessage` المتصدّر في مسار البوت من غير ازدواج.
5. الرد للموديل نتيجة مختصرة (`sent` | سبب الرفض)، والموديل يصيغ الرد للمستخدم.
6. سجّل الأداتين في `toolDomains.ts` و`specialists.ts` و`validators.ts` (الأماكن اللي `start_family_poll` فيها).
7. **migration جديدة** (بعد `20261130110000`): اعمل `create or replace` لـ`zad_family_request_share` بنسخة `20261121090000_family_follow_any_adult.sql` حرفياً مع تغيير سطر ٤٨ بس: إضافة `'pantry'` لقايمة النطاقات. لا تغيير تاني.
8. تستات deno للـexec (partners وهمي): غير مسموح، سقف، ambiguous، إرسال. تست إن أداة الـpantry ما بتكشفش الفرق.

### مش في 1b
الاستباقية والسقف ١–٢ للتنبيهات التلقائية (المرحلة ٢)، مطابقة «ماما/بابا» بالـ`household_role`، أي واجهة Flutter جديدة.

---
## E24.1c — السياق الموحد: متنفّذ فعلاً (لا شغل)
التطبيق (`agent_turn_stream`) بيكتب أدواره في `zad_chat_turns` عبر `recordSharedTurn` (`zad-brain/sharedConversation.ts`، `index.ts:5194,5455`)، والبوت بيكتب أدواره بنفسه (`zad-telegram-bot/index.ts:998`) ومابيكتبوش العقل لما `source = "telegram"`، والعقل بيحمّل التاريخ المشترك قبل `body.history` (`pickHistory`). فالقناتين على سياق واحد من السيرفر. حفظ Hive في التطبيق للعرض بس.

## E24.1d + E24.2 — للبنّاء (شريحة واحدة، كومِت واحد)
**1d مطابقة الأدوار:** `zad_family_partners` ترجّع كمان `household_role` من `zad_customer_profile` (ابحث عن العمود والمفتاح الصح بالـgrep؛ لو مش مضمون وجود الصف، left join). `resolvePartner` يطابق `KIN_ROLES` (ماما/بابا/مراتي/جوزي) على `household_role` مش على `family_members.role` بس. التوقيع القديم لازم يفضل شغال (تستات 1a تفضل خضرا). migration جديدة بعد `20261130120000` (تعمل `create or replace` للدالة، مع `drop function` لو الـreturn type اتغير).
**2 التنبيه الاستباقي للشريك (نقص مخزون صاحب البيت):**
- في `zad-restock-alerts/index.ts` (43 سطر) بعد ما `planRestockAlert` يقرر لصاحب المخزون (owner) وبعد نجاحه: لكل شريك (viewer) من `zad_family_partners(owner)` بـ`zad_family_share_granted(viewer, owner, 'pantry')` = true، ابعت `app_notifications` للشريك (`bot_push: true`) بنص قصير «<alias> ناقص عنده: <أصناف>» (أقصى ٣ أصناف).
- القرار في دالة خالصة جديدة `decidePartnerAlert({granted, sentLast24h, quiet, muted, cap})` في `_shared/familyRelay.ts` ⇒ `send | not_allowed | capped | quiet | muted`. السقف `PARTNER_ALERT_DAILY_CAP = 2` لكل شريك في ٢٤ ساعة (بدل ١٢)، ويتعدّ من `app_notifications` (اكتشف عمود/نوع يميّز تنبيه الشريك، وإلا ضيف مفتاح في `metadata` لو موجود؛ **من غير جدول جديد**). نفس مساعدات الهدوء `quietWindowOf/isQuietHourIn/localHourIn` من `zad-brain/shared.ts` بتوقيت الشريك.
- الخصوصية: من غير موافقة `pantry` ما يتبعتش ولا يتسرّب أي صنف. الصنف الواحد مايتبعتش للشريك أكتر من مرة في ٣ أيام (نفس dedupe الموجود).
- تستات deno للقرار (كل فروعه) ولإنشاء النص. السطر في `edge-functions.yml` للتستات الجداد لو الملفات الجديدة مش متغطية بـglob.
**ممنوع:** جدول جديد، `apply_migration`، لمس Flutter، تغيير جدول `zad_restock_alert_log` بدون تقرير.

---
## E24.7 — المناسبات قبلها بـ٣ أيام (متنفّذ، المواصفة: `E24_7_OCCASIONS.md`)
- **هدية أو خروجة:** في تحية الصبح، قبل المناسبة بـ٣ أيام، لعيد ميلاد حد تاني وبعده ذكرى الجواز (`giftOccasion` في `zad-brain/occasions.ts`). المبلغ = `giftSuggestion(zad_budget_state.available)` والميزانية مؤكدة؛ مفيش متاح أو صفر/سالب = تذكير بس من غير مبلغ. مش في ظرف.
- **رمضان:** قبله بـ٣ أيام سطر `ramadan_prep` (`eventAhead.ts`، التاريخ من `seasonFor` أم القرى): بالمتاح لو مؤكد وأكبر من صفر، وإلا من غير رقم. سؤال الـ١٤ يوم زي ما هو.
- **الخصوصية:** المناسبة بتظهر لصاحب الذاكرة بس زي الأول، ومفيش إرسال لحد تاني. عيد ميلاد العميل نفسه (فاضي أو باسمه) مالوش عرض هدية.
- من غير ميجريشن، ولا إشعار أو كرون جديد.
