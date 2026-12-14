-- خطة ٣.٢: مهمة تتقفل ⇒ حدث واحد ⇒ صف طابور واحد ⇒ إشعار للأب مرة واحدة، والفلاج مقفول افتراضياً.
\set ON_ERROR_STOP on
create or replace function pg_temp.check(cond boolean, what text) returns void language plpgsql as $$
begin if not coalesce(cond, false) then raise exception 'FAILED: %', what; end if; end $$;
insert into public.family_members (family_id, user_id, role) values
  ('aaaaaaaa-0000-0000-0000-000000000001', '11111111-1111-1111-1111-111111111111', 'admin'),
  ('aaaaaaaa-0000-0000-0000-000000000001', '33333333-3333-3333-3333-333333333333', 'child');
insert into public.family_chores (id, family_id, title) values ('bbbbbbbb-0000-0000-0000-000000000001', 'aaaaaaaa-0000-0000-0000-000000000001', 'ترتيب الأوضة');

-- ١) إقفال المهمة = حدث واحد + صف طابور واحد، حتى لو الـupdate اتكرر.
update public.family_chores set is_completed = true, completed_by = '33333333-3333-3333-3333-333333333333';
update public.family_chores set title = title || '!';
select pg_temp.check((select count(*) from public.zad_events where kind = 'chore.completed') = 1, 'one event');
select pg_temp.check((select count(*) from public.zad_reaction_queue) = 1, 'one queue row');
-- نفس الحدث تاني (نفس client_event_id) ⇒ ولا صف.
insert into public.zad_events (user_id, member_id, client_event_id, kind, occurred_at, source)
  select user_id, member_id, client_event_id, kind, now(), 'manual' from public.zad_events where kind = 'chore.completed'
  on conflict do nothing;
select pg_temp.check((select count(*) from public.zad_reaction_queue) = 1, 'same event twice = one queue row');

-- ٢) الفلاج مقفول: مفيش تنفيذ.
select pg_temp.check(public.zad_reactions_run() = 0 and (select count(*) from public.app_notifications) = 0, 'flag off = nothing runs');

-- ٣) الفلاج مفتوح: الأب يتبلّغ مرة واحدة، والابن لأ، والتشغيل التاني مايعملش حاجة.
insert into public.zad_kill_switches (key, enabled) values ('reactions', true);
select pg_temp.check(public.zad_reactions_run() = 1, 'first run does one');
select pg_temp.check(public.zad_reactions_run() = 0, 'second run does none');
select pg_temp.check((select count(*) from public.app_notifications where user_id = '11111111-1111-1111-1111-111111111111') = 1, 'parent told once');
select pg_temp.check((select count(*) from public.app_notifications where user_id = '33333333-3333-3333-3333-333333333333') = 0, 'child not told');
select pg_temp.check((select status from public.zad_reaction_queue) = 'done', 'row done');

-- ٤) فشل: كل محاولة تأجّل بالمضاعفة، وبعد ٥ الصف dead ومفيش إشعار.
insert into public.zad_events (user_id, member_id, client_event_id, kind, payload, occurred_at, source)
  values ('33333333-3333-3333-3333-333333333333', public.zad_self_member('33333333-3333-3333-3333-333333333333'), 'bad-1', 'chore.completed', '{"family_id":"oops"}', now(), 'manual');
select public.zad_reactions_run();
select pg_temp.check((select attempts from public.zad_reaction_queue where status = 'pending') = 1, 'failed once');
select pg_temp.check((select next_at from public.zad_reaction_queue where status = 'pending') > now() + interval '20 seconds', 'backoff');
select pg_temp.check(public.zad_reactions_run() = 0, 'not due yet');
do $$ begin
  for i in 1..5 loop
    update public.zad_reaction_queue set next_at = now() where status = 'pending';
    perform public.zad_reactions_run();
  end loop;
end $$;
select pg_temp.check((select status from public.zad_reaction_queue where last_error is not null) = 'dead', 'dead after 5');
select pg_temp.check((select count(*) from public.app_notifications) = 1, 'nothing extra sent');
