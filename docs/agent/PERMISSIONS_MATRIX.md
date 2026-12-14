# مصفوفة الصلاحيات (خطة ٢.٥، R10)

مين يشوف إيه ويكتب إيه، وكل خانة وراها تست بأدوار حقيقية (`set role anon/authenticated/service_role` + `request.jwt.claims`).
التست الرئيسي: `supabase/sql/tests/rls_matrix_test.sql` (**M**، ~١٧٩ تأكيد، سطره في `sql-tests` بـ`edge-functions.yml`).
أي سياسة تتغير: حدّث الخانة هنا والتست في نفس الكومِت.

**الأدوار:** أدمن = ولي الأمر (`family_members.role = admin`). بالغ = عضو بالغ تاني في نفس العيلة من غير موافقة. طفل = `role = child`.
غريب = عضو في عيلة تانية. anon = من غير تسجيل. service = `service_role` (الباب والـedge functions).
**الرموز:** `R` قراية، `W` كتابة مباشرة من العميل، `-` لا قراية ولا كتابة. «لنفسه» = صفوفه هو بس.

| المجال (الجدول) | أدمن | بالغ تاني | طفل | غريب | anon | service | التست |
|---|---|---|---|---|---|---|---|
| فلوس: `zad_transactions` | R W لنفسه، R للطفل (مصروفه) | R W لنفسه | - (حتى صفوفه هو، قراية وكتابة) | R W لنفسه، العيلة التانية - | - | R W الكل | M |
| فلوس: `zad_debts` `zad_subscriptions` `zad_obligations` | R W لنفسه، الطفل - | R W لنفسه | - | R W لنفسه | - | R W الكل | M |
| الميزانية: `zad_users` (الحد الشهري) | R W لنفسه، R للطفل | R W لنفسه | R W لنفسه | R W لنفسه | - | R W الكل | M |
| نظرة الأب للعيلة: `zad_family_money_view()` | R (اللي شاركوا مصروفهم بس، من غير الأطفال) | مرفوض | مرفوض | عيلته هو | مرفوضة | - | `family_money_view_test.sql` |
| صحة: `zad_pharmacy_items` (والجرعات) | R W لنفسه، R للمفتوح عند البالغين، الطفل - | R W لنفسه، R للمفتوح (مش `is_private`) | - (قراية وكتابة) | - | - | R W الكل | M + `visibility_matrix_test.sql` (الموافقة الصريحة والخاص) |
| صحة: السكر والأنسولين (`zad_glucose_*`، `zad_insulin_*`، `zad_health_context`) | R لنفسه، لغيره عن طريق `zad_glucose_overview` للمسمّى بالاسم بس | نفس الأدمن | R لنفسه | - | بلا سياسة (مقفول) | R W الكل | `glucose_tables_test.sql` (RLS للمالك، الكتابة من الباب) |
| مكان: `zad_family_zones` و`zad_family_zone_events` | R لو الطفل وافق (`location` granted) والموافقة قايمة؛ مفيش W | - من غير موافقة | R اللي عنه، مفيش W | - | - | R | M + `family_zones_test.sql` (الدوال) |
| شات العيلة: `chat_messages` و`family_messages` | R W في عيلته | R W في عيلته | R W في عيلته | R W في عيلته هو بس | - | R W | M |
| الدعم: `zad_support_tickets` | R W (insert) لنفسه، تذاكر غيره - | نفس الأدمن | نفس الأدمن (لنفسه) | لنفسه | - | R الكل | M |
| دفتر الاستهلاك: `zad_usage_ledger` | - | - | - | - | - | R W | M |
| حالة مزودي الصوت: `zad_voice_provider_state` | - | - | - | - | - | R W | M |
| سجل الأشخاص: `zad_persons` والعلاقات والاقتراحات | R للبالغين (كل أشخاص البيت)، الاقتراحات للأدمن؛ مفيش W | R اللي كتبه هو + الحسابات | R نفسه بس | - | - | R W | `person_registry_test.sql` (قسم «who can read what») |
| كارت الطوارئ (٢.٨) | مفيش جدول سيرفر: على الموبايل بس | | | | | | لا يتغطّى هنا |

## فجوات معروفة (بدون تست في المصفوفة)

- السكر وسجل الأشخاص: خانات anon والغريب من غير تست مباشر (السياسات `to authenticated` والصلاحيات مسحوبة من anon في الميجريشن).
- أي جدول جديد لازم يتضاف هنا وفي M (قاعدة «RLS على أي جدول جديد»).

## اللي لقاه التست وانصلح

- الطفل كان يقدر يعمل `INSERT` مباشر في جداول الميزانية (`zad_transactions` `zad_debts` `zad_subscriptions` `zad_obligations`):
  سياسة `minor_blind_budget` كانت `for select` بس. الإصلاح `20261232040000_rls_matrix_fixes.sql` (سياسة restrictive للـinsert). الباب (security definer) ماتأثرش، والتطبيق مابيكتبش في الجداول دي مباشرة.
