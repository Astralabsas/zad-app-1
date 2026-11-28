-- P2.5b م٢ (ج): أعمدة الميزانية بتاعة zad_users مابقتش مقروءة لـauthenticated (القاصر مايقراش أرقام ميزانية من صفه).
--
-- !!! مش في supabase/migrations عن قصد. الدمج في main بينشر المايجريشنز على الإنتاج فوراً. ينزل بعد ما:
--   1) PR #836 (Flutter بيقرا من zad_user_budget) اتوزع على المستخدمين (النسخ القديمة بتعمل select monthly_limit من zad_users وهتقع)،
--   2) 20261129070000_budget_reads_from_user_budget.sql اتنشرت (دوال الـinvoker بتقرا zad_user_budget مش zad_users)،
--   3) اتقاس على الحي إن مفيش حاجة تانية بصلاحية authenticated بتقرا الأعمدة دي من zad_users (دوال public غير security definer
--      فيها zad_users، وRLS policies على جداول تانية، وviews).
--
-- الكتابة مش متأثرة: الباب (definer) بيكتب zad_users والتريجر zad_user_budget_mirror (definer) بيعكسها. service_role مابيتأثرش.
-- أي عمود جديد يتضاف لـzad_users بعد كده لازم يتمنح select صراحة لـauthenticated (الـrevoke على مستوى الجدول).
-- الرجوع: grant select on public.zad_users to authenticated;

do $$
declare
  v_budget constant text[] := array['budget', 'monthly_limit', 'emergency_fund_balance', 'cycle_anchor', 'cycle_start_day',
                                    'limit_confirmed_at', 'balance_anchored_at', 'travel_budget'];
  v_cols text;
begin
  select string_agg(format('%I', column_name), ', ' order by ordinal_position) into v_cols
    from information_schema.columns
   where table_schema = 'public' and table_name = 'zad_users' and column_name <> all (v_budget);
  revoke select on public.zad_users from authenticated;
  execute format('grant select (%s) on public.zad_users to authenticated', v_cols);
end $$;
