# نوتس العمّال — E24 «عقل العيلة المشترك» (Family Brain Relay)

**القراية الأول (بالترتيب، وبس):** `CLAUDE.md` ← `AGENTS_CONTEXT.md` ← الملف ده. ماتستكشفش المشروع ولا تقرا `CLAUDE_HISTORY.md`/`SESSION_LOG.md` كلهم (grep على اللي محتاجه).
**الكوتة:** مفيش agents فرعية. الملفات الكبيرة (`zad-brain/index.ts` ~١٠٬٠٠٠ سطر) بـgrep ثم offset/limit.
**ممنوع:** `flutter build`، المحاكي، `flutter test` الكامل، `apply_migration`، الدمج في `main`، تغيير `config.toml`.
**التحقق:** `deno check` + `deno test -A <ملف>` / `flutter analyze` + `flutter test <ملف>` + `dart format -l 80` على الملفات المعدّلة. اقرا `EXIT=` الحقيقي.
**الفرع:** `feat/e24-family-brain` من `main` النضيف (بعد دمج #897 و#894). كومِت واحد لكل شريحة وارفع بعده.

## الهدف (قرار المالك ٢٠٢٦-١١-٣٠)
الأسرة تشتغل كعقل واحد بين التطبيق وبوت التليجرام.
**المرحلة ١:** (أ) إرسال مباشر لشريك العيلة من أي من القناتين، (ب) توجيه الطلبات والمخزون تلقائياً للشريك المناسب، (ج) سياق موحد: اللي اتقال للبوت يبان للتطبيق والعكس.
**المرحلة ٢:** تنبيهات استباقية بين أفراد العيلة بسقف يومي (cap) لكل مستخدم، من غير spam.

## فين الكود (نقطة بداية)
- بوت التليجرام: `supabase/functions/zad-telegram-bot/`
- العقل: `supabase/functions/zad-brain/` (grep، مش قراية كاملة)
- مشترك: `supabase/functions/_shared/` (`outbound.ts`، `opsAlert.ts`، `lifeEventDecide.ts`)
- ذاكرة العيلة: `supabase/migrations/20261113060000_memory_family_share.sql`
- المايجريشنز: `supabase/migrations/` (آخر واحدة `20261129200000_*`، الجديدة تتسمّى بعدها)
- Flutter: `zad_flutter/lib/` (Riverpod، الكتابة من «الباب الوحيد» حسب AGENTS_CONTEXT)

## الأدوار
| الوكيل | بيعمل | مابيعملش |
|---|---|---|
| الكشّاف (haiku-scout) | مسارات وسطور واستخدامات: فين بيتبعت للشريك؟ فين الـfamily id؟ جداول العضوية والمخزون؟ | مابيكتبش ولا يقرر |
| المشغّل (haiku-runner) | يشغّل التحقق ويرجّع `EXIT=` وأقصر سطر خطأ | مابيصلّحش |
| البنّا (sonnet-builder) | ينفّذ شريحة واحدة من مواصفة الجلسة الرئيسية + تست يقع من غير التغيير | مابيحكمش على شغله |

**الأسئلة المفتوحة للكشّاف أول حاجة:** (١) أنهي جدول بيربط المستخدم بالعيلة/الشريك وبـ`telegram_chat_id`؟ (٢) فين بيتخزن سياق المحادثة لكل قناة؟ (٣) في cap تنبيهات موجود نعيد استخدامه؟ ارجع بمسارات فقط، والجلسة الرئيسية تكتب المواصفة.

## خريطة الكشّاف (٢٠٢٦-١١-٣٠، مسارات اتأكدت بالـgrep)
- **العيلة:** `family_members(family_id,user_id,role)` و`family_groups` (`20260912220000_backfill_family_tables.sql`). الإنشاء والانضمام: `zad_create_family` / `zad_join_family` (`20260921130000_*`). **مفيش جدول شريك**: الشريك = أي عضو تاني بنفس `family_id`.
- **تليجرام:** `telegram_bindings(user_id, chat_id, bound_at)` (`20260730150000_telegram_bindings.sql`). مفيش `telegram_chat_id` في `family_members`.
- **موديل تاني:** `zad_household_members` (`20261121160000_events_ledger.sql`)، علاقته بـ`family_members` **ماتأكدتش**: لازم تتفحص قبل أي ربط.
- **السياق:** `zad_chat_turns` (سيرفر، لكل `user_id`، بيقراه العقل عبر `body.history`)، والتطبيق بيحفظ محلياً في `zad_flutter/lib/shared/chat/data/chat_repository.dart` (Hive، مش سيرفر) ← **السياق الموحد محتاج مصدر واحد على السيرفر**. شات العيلة: `chat_messages` + `zad_family_chat_consent` + `zad_family_message_receipts`.
- **السقف الموجود:** `DAILY_NOTIFICATION_PUSH_CAP = 12` في `zad-telegram-bot/notificationPush.ts` مع `decideNotificationPush` (duplicate | quiet_hours | daily_cap) وجدول `zad_bot_notification_push`. نعيد استخدامه للمرحلة ٢ بدل سقف جديد.
- **الإرسال:** `sendTelegramMessage` في `zad-telegram-bot/index.ts:301`، و`_shared/outbound.ts:recentOutbound`.
- **المخزون:** `zad_inventory` لكل `user_id`/`member_id` (مش لكل عيلة). العيلة: `shared_grocery_list`، و`zad_memory.family_id`.
- **ماتفحصش:** سقوف `zad_restock_alert_log` و`zad_family_digest_log`، و`zad-brain/index.ts`.

## الشريحة الأولى المقترحة (E24.1)
RPC على السيرفر `zad_relay_to_partner(p_text, p_kind)` تجيب الشركاء من `family_members`، تشيك الموافقة (`zad_family_chat_consent`)، وتحط الرسالة في `chat_messages` + تبعت لتليجرام عبر `telegram_bindings` لو متربط. تست SQL + تست deno. **قبل الكتابة:** الجلسة الرئيسية تأكد علاقة `zad_household_members` بـ`family_members` وتقرا `20261003120000_family_chat_by_consent.sql`.
