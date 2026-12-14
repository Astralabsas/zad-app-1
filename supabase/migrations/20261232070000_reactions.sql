-- خطة ٣.٢: الأحداث تحرّك ردود أفعال. حدث في zad_events ⇒ صف في طابور ⇒ كرون كل دقيقة ينفّذ رد الفعل.
-- اخترنا جدول طابور عادي مش pgmq: pgmq في 20261123150000 اتفعّل جوه do-block بيبلع الفشل ومش مضمون إنه شغال في الإنتاج،
-- ورد الفعل هنا SQL فينفّذ ويعلّم «تم» في نفس الترانزاكشن (مرة واحدة فعلاً، مش «مرة على الأقل»).
-- مفتاح منع التكرار: event_id unique (حدث واحد = صف واحد مهما اتسجّل تاني). الفلاج: صف 'reactions' مفعّل في zad_kill_switches
-- (الافتراضي مقفول لأن مفيش صف). الرجوع: update zad_kill_switches set enabled=false where key='reactions'
-- أو cron.unschedule('zad-reactions'); drop table zad_reaction_queue كمان آمن (مفيش حد بيقرا منه غير الدالة).
-- أول رد فعل: مهمة اتنجزت ⇒ المسؤولون التانيين في العيلة يتبلّغوا. (طلب الشرا: الـRPC بيبلّغ صاحبه بنفسه، والصيدلية: كرون zad-pharmacy-shortage.)

create table if not exists public.zad_kill_switches (
  key text primary key check (length(key) between 1 and 80),
  enabled boolean not null default true,
  reason text,
  updated_at timestamptz not null default now()
);

create table if not exists public.zad_reaction_queue (
  id bigint generated always as identity primary key,
  event_id uuid not null unique references public.zad_events(id) on delete cascade,
  kind text not null,
  status text not null default 'pending' check (status in ('pending', 'done', 'dead')),
  attempts integer not null default 0,
  next_at timestamptz not null default now(),
  last_error text,
  created_at timestamptz not null default now(),
  done_at timestamptz
);
create index if not exists zad_reaction_queue_due on public.zad_reaction_queue (next_at) where status = 'pending';
alter table public.zad_reaction_queue enable row level security;
revoke all on public.zad_reaction_queue from public, anon, authenticated;
grant select, insert, update on public.zad_reaction_queue to service_role;

-- الأنواع اللي ليها رد فعل. نوع جديد = سطر هنا + فرع في zad_reaction_apply.
create or replace function public.zad_reaction_enqueue()
returns trigger language plpgsql security definer set search_path = public as $fn$
begin
  if new.kind in ('chore.completed') then
    insert into public.zad_reaction_queue (event_id, kind) values (new.id, new.kind) on conflict (event_id) do nothing;
  end if;
  return null;
exception when others then
  return null; -- الطابور ثانوي: مايوقّعش كتابة الحدث
end $fn$;
revoke all on function public.zad_reaction_enqueue() from public, anon, authenticated, service_role;
drop trigger if exists zad_events_reaction on public.zad_events;
create trigger zad_events_reaction after insert on public.zad_events
  for each row execute function public.zad_reaction_enqueue();

-- إقفال مهمة = حدث chore.completed (client_event_id ثابت للمهمة فالتكرار مستحيل). من تريجر على الجدول
-- عشان يغطي كل الطرق (zad_complete_chore وسلسلة مهام الدوا) من غير ما ننسخ الـRPC.
create or replace function public.zad_chore_completed_event()
returns trigger language plpgsql security definer set search_path = public as $fn$
begin
  if new.is_completed and not coalesce(old.is_completed, false) and new.completed_by is not null then
    insert into public.zad_events (user_id, member_id, client_event_id, kind, payload, occurred_at, source)
    values (new.completed_by, public.zad_self_member(new.completed_by), 'chore.completed:' || new.id::text, 'chore.completed',
            jsonb_strip_nulls(jsonb_build_object('chore_id', new.id, 'family_id', new.family_id)), now(), 'manual')
    on conflict (user_id, client_event_id) do nothing;
  end if;
  return null;
exception when others then
  return null; -- الحدث ثانوي: إقفال المهمة نفسه مايقعش
end $fn$;
revoke all on function public.zad_chore_completed_event() from public, anon, authenticated, service_role;
drop trigger if exists family_chores_completed_event on public.family_chores;
create trigger family_chores_completed_event after update on public.family_chores
  for each row execute function public.zad_chore_completed_event();

create or replace function public.zad_reaction_apply(p_kind text, p_user uuid, p_payload jsonb)
returns void language plpgsql security definer set search_path = public as $fn$
declare v_title text;
begin
  if p_kind = 'chore.completed' then
    select title into v_title from public.family_chores where id = (p_payload ->> 'chore_id')::uuid;
    insert into public.app_notifications (user_id, title, message)
    select distinct m.user_id, 'مهمة اتنجزت ✅', 'اتنجزت المهمة: ' || coalesce(v_title, '')
      from public.family_members m
     where m.family_id = (p_payload ->> 'family_id')::uuid and m.role = 'admin' and m.user_id is not null and m.user_id <> p_user;
  end if;
end $fn$;
revoke all on function public.zad_reaction_apply(text, uuid, jsonb) from public, anon, authenticated, service_role;

-- المنفّذ: بيستلم المستحق بـ SKIP LOCKED (نسختين متوازيتين مايتخانقوش)، رد الفعل + «تم» في نفس الترانزاكشن الفرعي،
-- والفشل = محاولة زيادة وتأخير مضاعف (٣٠ث، ١ د، ٢ د…) وبعد ٥ محاولات dead. أحداث أقدم من يوم بتتجاهل (فتح الفلاج مايغرقش الناس بقديم).
create or replace function public.zad_reactions_run(p_limit integer default 20)
returns integer language plpgsql security definer set search_path = public as $fn$
declare
  r record;
  v_done integer := 0;
begin
  if not exists (select 1 from public.zad_kill_switches where key = 'reactions' and enabled) then
    return 0;
  end if;
  for r in
    select q.id, q.kind, q.attempts, e.user_id, e.payload
      from public.zad_reaction_queue q join public.zad_events e on e.id = q.event_id
     where q.status = 'pending' and q.next_at <= now() and q.created_at > now() - interval '1 day'
     order by q.next_at limit least(greatest(coalesce(p_limit, 20), 1), 100)
       for update of q skip locked
  loop
    begin
      perform public.zad_reaction_apply(r.kind, r.user_id, r.payload);
      update public.zad_reaction_queue set status = 'done', done_at = now(), attempts = attempts + 1 where id = r.id;
      v_done := v_done + 1;
    exception when others then
      update public.zad_reaction_queue
         set attempts = attempts + 1, last_error = left(sqlerrm, 300),
             status = case when attempts + 1 >= 5 then 'dead' else 'pending' end,
             next_at = now() + make_interval(secs => 30 * power(2, attempts))
       where id = r.id;
    end;
  end loop;
  return v_done;
end $fn$;
revoke all on function public.zad_reactions_run(integer) from public, anon, authenticated;
grant execute on function public.zad_reactions_run(integer) to service_role;

do $do$
begin
  if to_regnamespace('cron') is not null then
    perform cron.unschedule(jobid) from cron.job where jobname = 'zad-reactions';
    perform cron.schedule('zad-reactions', '* * * * *', 'select public.zad_reactions_run()');
  end if;
end
$do$;
