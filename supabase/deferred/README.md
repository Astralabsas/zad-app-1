# supabase/deferred

ملفات مايجريشن **ماتتنشرش**: الـCI بيطبّق `supabase/migrations/` بس. الملف هنا بيتنقل لـ`supabase/migrations/` بإيد المالك
(نفس الاسم، مع تحديث الـtimestamp لو لزم) لما شرطه يتحقق. ماتضيفوش لقايمة الـSQL في `.github/workflows/edge-functions.yml`.

- `20261129080000_revoke_budget_columns_select.sql` (P2.5b م٢ ج): `revoke select` على أعمدة الميزانية من `zad_users` لـauthenticated.
  **ينزل بعد توزيع نسخة Flutter اللي بتقرا من `zad_user_budget` (PR #836) على كل الأجهزة**، لأن النسخ القديمة بتعمل `select monthly_limit` على
  `zad_users` وهتاخد permission denied. تستّه: `budget_columns_revoked_test.sql` (محلياً بس، على سلسلة `budget_reads_test.sql` + الملف ده).

**فحص الحي (المالك، ٢٠٢٦-١١-٢٨):** ١٣ دالة invoker/definer تقرا `zad_users`، صفر views. الـ٩ definer ماتتأثرش، والـ٤ invoker: `zad_budget_period` و`zad_budget_state_legacy` (اتعدّلوا في #839 لقراية `zad_user_budget`)، و`zad_intent_settings` و`zad_intent_money_core`. الاتنين الأخيرين بيعملوا `select ... for update` على صف `zad_users` (بما فيه أعمدة الميزانية) بس بيتنادوا من `zad_commit_intent` (definer) وصلاحية التنفيذ عليهم مسحوبة من `authenticated`، فبيشتغلوا بصلاحية مالك الدالة والـrevoke مايأثرش عليهم. الـrevoke **select فقط** (الـupdate ماتلمسش)، والكتابة بتفضل شغالة.
