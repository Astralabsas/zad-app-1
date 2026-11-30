# E24 المرحلة ١ — المواصفة (E24.1: إرسال مباشر للشريك + سؤال المخزون)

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
