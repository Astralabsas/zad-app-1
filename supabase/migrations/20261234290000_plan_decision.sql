-- خطة ٣: الخطة المتوافق عليها قرار محفوظ. zad_decision_log بيقبل kind = 'day_plan'، وresult بتاع الخطة لما تخلص
-- (done_all / done_part / changed؛ خطوة لاحقة هي اللي بتكتبها). مفيش عمود ولا جدول جديد، والصلاحيات زي ما هي.
-- الـCHECKs اتعملت على add column فالاسم من Postgres: بندوّر عليها بالعمود مش بالاسم.
-- الرجوع: supabase/sql/rollback/20261234290000_plan_decision.sql

do $$
declare c record;
begin
  for c in
    select con.conname
    from pg_constraint con
    join pg_attribute a on a.attrelid = con.conrelid and a.attnum = any (con.conkey)
    where con.conrelid = 'public.zad_decision_log'::regclass and con.contype = 'c' and a.attname in ('kind', 'result')
  loop
    execute format('alter table public.zad_decision_log drop constraint %I', c.conname);
  end loop;
end $$;

alter table public.zad_decision_log
  add constraint zad_decision_log_kind_check
    check (kind in ('gold', 'invest', 'save', 'other', 'day_plan')),
  add constraint zad_decision_log_result_check
    check (result in ('gained', 'lost', 'neutral', 'done_all', 'done_part', 'changed'));
