-- خطة ٣.١أ: كل كتابة مباشرة من التطبيق (جدول مش من الباب) بتسجّل حدث في zad_events بتريجر، من غير أي تغيير في Flutter
-- ولا في الـOutbox. الهدف: ٣.٢ يقدر يتفاعل مع أي كتابة. نقل الكتابة للباب نفسه متابعة.
--
-- منع التكرار مع الباب: دوال الباب security definer ومملوكة لـpostgres، فجواها current_user = postgres. الكتابة المباشرة
-- من العميل current_user = authenticated. التريجر نفسه security invoker عشان يشوف ده، وبينادي دالة definer بتكتب الحدث
-- (والدالة مابتشتغلش إلا جوه تريجر: pg_trigger_depth() >= 1، فالعميل مايقدرش يزوّر حدث بنداءها).
-- الحدث: kind = <المجال>.client_upsert|client_delete، source = client_direct، والـpayload اسم الجدول ومعرّف الصف وأسماء
-- الأعمدة اللي اتغيرت بس (مفيش قيم: لا نص صحة ولا رسايل).
-- لو كتابة الحدث فشلت، كتابة العميل نفسها مابتوقعش.

alter table public.zad_events drop constraint if exists zad_events_source_check;
alter table public.zad_events add constraint zad_events_source_check
  check (source in ('manual', 'receipt', 'bank', 'model', 'cron', 'client_direct'));

create or replace function public.zad_client_write_event(p_domain text, p_op text, p_table text, p_row_id text, p_columns text[])
returns void
language plpgsql
security definer
set search_path = public
as $fn$
declare
  v_uid uuid := auth.uid();
begin
  if pg_trigger_depth() < 1 or v_uid is null or not exists (select 1 from auth.users where id = v_uid) then
    return;
  end if;
  begin
    insert into public.zad_events (user_id, member_id, client_event_id, kind, payload, occurred_at, source)
    values (v_uid, public.zad_self_member(v_uid), 'cw:' || gen_random_uuid()::text, p_domain || '.client_' || p_op,
            jsonb_strip_nulls(jsonb_build_object('table', p_table, 'row_id', p_row_id, 'columns', to_jsonb(coalesce(p_columns, '{}'::text[])))),
            now(), 'client_direct');
  exception when others then
    null; -- الحدث ثانوي: مايوقّعش كتابة المستخدم
  end;
end;
$fn$;
revoke all on function public.zad_client_write_event(text, text, text, text, text[]) from public, anon, service_role;
grant execute on function public.zad_client_write_event(text, text, text, text, text[]) to authenticated;

-- security invoker عن قصد (انظر فوق).
create or replace function public.zad_client_write_trigger()
returns trigger
language plpgsql
set search_path = public
as $fn$
declare
  v_old jsonb := case when tg_op = 'INSERT' then '{}'::jsonb else to_jsonb(old) end;
  v_new jsonb := case when tg_op = 'DELETE' then '{}'::jsonb else to_jsonb(new) end;
  v_row jsonb := case when tg_op = 'DELETE' then v_old else v_new end;
  v_cols text[];
begin
  if current_user <> 'authenticated' then
    return null;
  end if;
  select coalesce(array_agg(k order by k), '{}') into v_cols
    from (select k from jsonb_object_keys(v_old || v_new) k
           where k <> 'updated_at' and (v_old -> k) is distinct from (v_new -> k)
             and (tg_op = 'DELETE' or v_new -> k <> 'null'::jsonb)) s;
  if tg_op = 'UPDATE' and cardinality(v_cols) = 0 then
    return null;
  end if;
  perform public.zad_client_write_event(tg_argv[0], case when tg_op = 'DELETE' then 'delete' else 'upsert' end,
                                        tg_table_name, v_row ->> 'id', case when tg_op = 'DELETE' then null else v_cols end);
  return null;
end;
$fn$;
revoke all on function public.zad_client_write_trigger() from public, anon, service_role;

do $attach$
declare
  t record;
begin
  for t in select * from (values
    ('zad_pharmacy_items', 'pharmacy'), ('zad_dose_snoozes', 'pharmacy'), ('zad_inventory', 'inventory'),
    ('zad_shopping_list', 'shopping'), ('zad_broke_mode', 'broke_mode'), ('zad_savings_challenges', 'savings_challenge'),
    ('family_members', 'family_member'), ('chat_messages', 'family_chat'), ('family_tasbiha', 'family_tasbiha'),
    ('zad_place_visits', 'place_visit')) v(tbl, domain)
  loop
    if to_regclass('public.' || t.tbl) is not null then
      execute format('drop trigger if exists zad_client_write_event on public.%I', t.tbl);
      execute format('create trigger zad_client_write_event after insert or update or delete on public.%I '
                     'for each row execute function public.zad_client_write_trigger(%L)', t.tbl, t.domain);
    end if;
  end loop;
end
$attach$;
