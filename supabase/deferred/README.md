# supabase/deferred

ملفات مايجريشن **ماتتنشرش**: الـCI بيطبّق `supabase/migrations/` بس. الملف هنا بيتنقل لـ`supabase/migrations/` بإيد المالك
(نفس الاسم، مع تحديث الـtimestamp لو لزم) لما شرطه يتحقق. ماتضيفوش لقايمة الـSQL في `.github/workflows/edge-functions.yml`.

- `20261129080000_revoke_budget_columns_select.sql` (P2.5b م٢ ج): `revoke select` على أعمدة الميزانية من `zad_users` لـauthenticated.
  **ينزل بعد توزيع نسخة Flutter اللي بتقرا من `zad_user_budget` (PR #836) على كل الأجهزة**، لأن النسخ القديمة بتعمل `select monthly_limit` على
  `zad_users` وهتاخد permission denied. تستّه: `budget_columns_revoked_test.sql` (محلياً بس، على سلسلة `budget_reads_test.sql` + الملف ده).
