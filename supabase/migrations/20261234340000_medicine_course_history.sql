-- مدة الدوا وتاريخه المرضي: course_ends_on، وأي دوا بيتمسح من الصيدلية (من أي مسار) بيتنسخ في zad_medicine_history
-- ويفضل سنين. زي zad_trash: من غير عمود stopped_at كل قارئ لازم يفتكره (التطبيق بيقرا ويمسح الجدول مباشرة).
-- مسح الحساب مابيسيبش حاجة. رجوع الصف (restore/undo) أو التراجع عن إضافته بيشيل نسخته.

alter table public.zad_pharmacy_items add column if not exists course_ends_on date;

create table if not exists public.zad_medicine_history (
  row_id      uuid primary key,
  user_id     uuid not null references auth.users(id) on delete cascade,
  name        text not null,
  row_data    jsonb not null,
  stopped_at  timestamptz not null default now(),
  stop_reason text not null check (stop_reason in ('stopped', 'course_ended', 'deleted_by_user'))
);
create index if not exists zad_medicine_history_user on public.zad_medicine_history (user_id, stopped_at desc);
alter table public.zad_medicine_history enable row level security;
drop policy if exists zad_medicine_history_read_own on public.zad_medicine_history;
create policy zad_medicine_history_read_own on public.zad_medicine_history for select using ((select auth.uid()) = user_id);
revoke all on public.zad_medicine_history from public, anon, authenticated;
grant select on public.zad_medicine_history to authenticated;
grant all on public.zad_medicine_history to service_role;

create or replace function public.zad_medicine_history_sync()
returns trigger
language plpgsql
security definer
set search_path = public
as $fn$
begin
  if tg_op = 'INSERT' then
    delete from public.zad_medicine_history where row_id = new.id;
    return new;
  end if;
  if coalesce(current_setting('zad.delete_context', true), '') = 'account_purge'
     or not exists (select 1 from auth.users u where u.id = old.user_id) then
    return old;
  end if;
  insert into public.zad_medicine_history (row_id, user_id, name, row_data, stop_reason)
  values (old.id, old.user_id, old.name, to_jsonb(old),
          coalesce(nullif(current_setting('zad.stop_reason', true), ''),
                   case when auth.uid() is null then 'stopped' else 'deleted_by_user' end))
  on conflict (row_id) do update
    set row_data = excluded.row_data, stopped_at = now(), stop_reason = excluded.stop_reason;
  return old;
end;
$fn$;
revoke all on function public.zad_medicine_history_sync() from public, anon, authenticated;
drop trigger if exists zad_pharmacy_items_history on public.zad_pharmacy_items;
create trigger zad_pharmacy_items_history after insert or delete on public.zad_pharmacy_items
  for each row execute function public.zad_medicine_history_sync();

-- التراجع عن إضافة = الدوا ماكانش موجود أصلاً، وبيانات الحساب المتمسوح تختفي حتى لو auth.users فاضل.
create or replace function public.zad_medicine_history_forget()
returns trigger
language plpgsql
security definer
set search_path = public
as $fn$
begin
  if tg_table_name = 'zad_account_deletions' then
    delete from public.zad_medicine_history where user_id = new.user_id;
  else
    delete from public.zad_medicine_history where row_id::text = new.target_id::text;
  end if;
  return new;
end;
$fn$;
revoke all on function public.zad_medicine_history_forget() from public, anon, authenticated;
do $t$
begin
  if to_regclass('public.zad_account_deletions') is not null then
    drop trigger if exists zad_account_deletions_medicine_history on public.zad_account_deletions;
    create trigger zad_account_deletions_medicine_history after update of status on public.zad_account_deletions
      for each row when (new.status = 'purged') execute function public.zad_medicine_history_forget();
  end if;
  if to_regclass('public.agent_actions') is not null then
    drop trigger if exists agent_actions_medicine_history on public.agent_actions;
    create trigger agent_actions_medicine_history after update of undone_at on public.agent_actions
      for each row when (new.undone_at is not null and new.target_table = 'zad_pharmacy_items')
      execute function public.zad_medicine_history_forget();
  end if;
end
$t$;

-- الكورس خلص (اليوم في منطقة صاحب الدوا بعد course_ends_on) ⇒ يتشال من الصيدلية بسبب course_ended.
create or replace function public.zad_end_medicine_courses()
returns integer
language plpgsql
security definer
set search_path = public
as $fn$
declare
  v_count integer;
begin
  perform set_config('zad.stop_reason', 'course_ended', true);
  delete from public.zad_pharmacy_items p
   where p.course_ends_on is not null and not coalesce(p.is_recurring, false)
     and p.course_ends_on < (now() at time zone public.zad_account_timezone(p.user_id))::date;
  get diagnostics v_count = row_count;
  perform set_config('zad.stop_reason', '', true);
  return v_count;
end;
$fn$;
revoke all on function public.zad_end_medicine_courses() from public, anon, authenticated;
grant execute on function public.zad_end_medicine_courses() to service_role;

-- الباب: pharmacy.updated بيقبل course_ends_on (تعديل نصي على آخر تعريف).
do $patch$
declare
  v_def text := pg_get_functiondef('public.zad_intent_pharmacy(uuid, text, jsonb, timestamptz)'::regprocedure);
  v_new text;
begin
  if position('course_ends_on' in v_def) > 0 then
    return;
  end if;
  v_new := replace(v_def, '''is_recurring'', ''is_private''', '''is_recurring'', ''is_private'', ''course_ends_on''');
  if v_new = v_def then
    v_new := replace(v_def, '''remaining_quantity'', ''is_recurring''', '''remaining_quantity'', ''is_recurring'', ''course_ends_on''');
  end if;
  if v_new = v_def or position('set dosage = case' in v_new) = 0 then
    raise exception 'zad_intent_pharmacy: course_ends_on anchor not found';
  end if;
  execute replace(v_new, 'set dosage = case',
    'set course_ends_on = case when v_patch ? ''course_ends_on'' then (v_patch ->> ''course_ends_on'')::date else course_ends_on end,'
    || chr(10) || '           dosage = case');
end
$patch$;

do $cron$
begin
  if to_regnamespace('cron') is null then
    return; -- قاعدة سكراتش للاختبار
  end if;
  perform cron.schedule('end-medicine-courses-hourly', '20 * * * *', 'select public.zad_end_medicine_courses();');
end
$cron$;

-- الرجوع: cron.unschedule('end-medicine-courses-hourly')؛ drop التريجرات التلاتة والدوال والجدول؛ العمود nullable.
