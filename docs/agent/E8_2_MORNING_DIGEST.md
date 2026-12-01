# E8.2 — موجز العيلة الصباحي جوه التطبيق

الفجوة: نص الموجز بيتبعت push بس ومابيتخزنش (`zad_family_digest_log` فيه `item_ids` و`status` بس، ومقفول على service_role).

## السيرفر
- ميجريشن جديد `supabase/migrations/20261201020000_family_digest_text.sql` (idempotent، ماتعدّلش ميجريشن متطبقة):
  عمودين `title text` و`body text` على `zad_family_digest_log`؛ سياسة SELECT: `user_id = (select auth.uid())` للـ`authenticated`؛
  `grant select` على أعمدة العرض بس (`user_id, digest_date, title, body, created_at`). مفيش insert/update/delete للعميل، وanon مقفول.
  لازم المستخدم مايشوفش غير صفه (نص كل فرد متفلتر له أصلاً بمصفوفة الرؤية).
- `familyDigestWiring.ts`: نفس الـupsert (claim) يكتب `title` و`body`. من غير تغيير في الفلاج `ZAD_FAMILY_DIGEST` ولا في الإرسال.
- حدّث `supabase/sql/tests/family_digest_log_test.sql` (اللي بيتأكد دلوقتي إن authenticated مايقراش) + سطر `edge-functions.yml`، وتست deno للـwiring.
- حدّث `docs/agent/ENGINE_REFERENCE.md` (سطر «service-role only»).

## Flutter
- قارئ وprovider على نمط `shared/family/data/parent_digest_remote.dart` و`parent_digest_provider.dart`: آخر صف للمستخدم له `body`.
- كارت «موجز الصبح» في شاشة العيلة لأي فرد (مش الأب/الأم بس)، يظهر بس لو موجز النهارده أو امبارح موجود. من غير صف أو خطأ قراية = مفيش كارت (من غير مساحة فاضية).
- `ZadSpacing/ZadType/ZadColors`، النصوص في ARB (ar/en، ومتابعة نمط اللهجات الموجود)، من غير إيموجي ومن غير إعلان.

## القبول
- تستات widget: فيه موجز / مفيش / خطأ. `flutter analyze` + التستات المتأثرة و`test/architecture` `EXIT=0`. `deno check` + `deno test -A` للملفات المتأثرة `EXIT=0`.
- صف E8 في `ZAD_EXPERIENCE_PLAN.md` و`E8_FAMILY_WORLD.md` يتحدّثوا.
