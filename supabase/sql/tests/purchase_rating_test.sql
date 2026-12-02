-- E28 بند ١١ (20261202100000): تصنيف تجربة الشراء من الباب الوحيد، التحديث، الرفض، العزل، RLS، والتراجع.
-- بعد: purchase_rating_scaffold + المايجريشن.
\set ON_ERROR_STOP on

create function pg_temp.check(ok boolean, msg text) returns void language plpgsql as $$
begin if ok is not true then raise exception 'FAILED: %', msg; end if; end $$;

insert into auth.users values ('aaaaaaaa-0000-0000-0000-00000000000a'), ('aaaaaaaa-0000-0000-0000-00000000000b');
insert into public.zad_users (id, name) values ('aaaaaaaa-0000-0000-0000-00000000000a', 'أ'), ('aaaaaaaa-0000-0000-0000-00000000000b', 'ب');
select public.zad_self_member('aaaaaaaa-0000-0000-0000-00000000000a');
select public.zad_self_member('aaaaaaaa-0000-0000-0000-00000000000b');

select set_config('request.jwt.claims', '{"role":"service_role"}', false);

create function pg_temp.rate(p_cid text, p_item text, p_rating text, p_user text default 'aaaaaaaa-0000-0000-0000-00000000000a', p_extra jsonb default '{}')
returns jsonb language sql as $$
  select public.zad_commit_intent(jsonb_build_object('user_id', p_user, 'kind', 'purchase.rated', 'client_event_id', p_cid, 'source', 'manual',
    'payload', jsonb_build_object('item_name', p_item, 'rating', p_rating) || p_extra));
$$;

-- ١) تصنيف جديد
select pg_temp.check((pg_temp.rate('pr:1', 'رز', 'necessary') ->> 'ok')::boolean, 'new rating accepted');
select pg_temp.check((select count(*) = 1 and max(rating) = 'necessary' and max(item_key) = 'رز' from public.zad_purchase_ratings), 'row written');
select pg_temp.check((select count(*) = 1 from public.zad_events where kind = 'purchase.rated' and client_event_id = 'pr:1'), 'event on the ledger');
select pg_temp.check((pg_temp.rate('pr:1', 'رز', 'impulse') ->> 'duplicate')::boolean, 'replay is duplicate');
select pg_temp.check((select rating = 'necessary' from public.zad_purchase_ratings), 'replay wrote nothing');

-- ٢) نفس الصنف بحروف مختلفة = تحديث، مش صف تاني
select pg_temp.check((pg_temp.rate('pr:2', '  Milk ', 'impulse') ->> 'ok')::boolean, 'second item');
select pg_temp.check((pg_temp.rate('pr:3', 'milk', 'disliked') ->> 'ok')::boolean, 'same item changed case-insensitively');
select pg_temp.check((select count(*) = 1 and max(rating) = 'disliked' from public.zad_purchase_ratings where item_key = 'milk'), 'updated in place');
select pg_temp.check((pg_temp.rate('pr:4', 'milk', 'disliked') -> 'payload' ->> 'unchanged')::boolean, 'same rating again = unchanged');
select pg_temp.check((select count(*) = 2 from public.agent_actions where tool_name = 'purchase_rated' and target_id = (select id from public.zad_purchase_ratings where item_key = 'milk')), 'unchanged made no extra action');

-- ٣) الرفض
select pg_temp.check(pg_temp.rate('pr:5', 'رز', 'love') ->> 'reason' = 'rating_unknown', 'bad rating refused');
select pg_temp.check(pg_temp.rate('pr:6', 'ر', 'impulse') ->> 'reason' = 'name_invalid', 'short name refused');
select pg_temp.check(pg_temp.rate('pr:7', 'رز', 'impulse', 'aaaaaaaa-0000-0000-0000-00000000000a', jsonb_build_object('member_id', gen_random_uuid())) ->> 'reason' = 'member_not_found', 'unknown member refused');
select pg_temp.check(pg_temp.rate('pr:7b', 'رز', 'impulse', 'aaaaaaaa-0000-0000-0000-00000000000a',
  jsonb_build_object('member_id', public.zad_self_member('aaaaaaaa-0000-0000-0000-00000000000b'))) ->> 'reason' = 'member_not_found', 'other household member refused');
select pg_temp.check((select count(*) = 2 from public.zad_purchase_ratings), 'refusals wrote nothing');

-- ٤) العزل بين الحسابات، وRLS
select pg_temp.check((pg_temp.rate('pr:8', 'رز', 'disliked', 'aaaaaaaa-0000-0000-0000-00000000000b') ->> 'ok')::boolean, 'other user rates the same item');
select pg_temp.check((select rating = 'necessary' from public.zad_purchase_ratings where user_id = 'aaaaaaaa-0000-0000-0000-00000000000a' and item_key = 'رز'), 'first user rating untouched');
set role authenticated;
select set_config('request.jwt.claims', '{"role":"authenticated","sub":"aaaaaaaa-0000-0000-0000-00000000000b"}', false);
select pg_temp.check((select count(*) = 1 and max(user_id::text) = 'aaaaaaaa-0000-0000-0000-00000000000b' from public.zad_purchase_ratings), 'RLS: own rows only');
do $$ begin
  begin
    insert into public.zad_purchase_ratings (user_id, member_id, item_key, item_name, rating)
    values ('aaaaaaaa-0000-0000-0000-00000000000b', public.zad_self_member('aaaaaaaa-0000-0000-0000-00000000000b'), 'xx', 'xx', 'impulse');
    raise exception 'FAILED: client insert allowed';
  exception when insufficient_privilege then null; end;
end $$;

-- ٥) التراجع: التحديث بيرجّع التصنيف القديم، والجديد بيتمسح
reset role;
create temp table act_ids as
  select (select id from public.agent_actions where tool_name = 'purchase_rated' and input ->> 'item_name' = 'milk' and status = 'applied' order by seq desc limit 1) as upd,
         (select id from public.agent_actions where tool_name = 'purchase_rated' and input ->> 'item_name' = 'رز' and user_id = 'aaaaaaaa-0000-0000-0000-00000000000a' and status = 'applied') as new_row;
grant select on act_ids to authenticated;
set role authenticated;
select set_config('request.jwt.claims', '{"role":"authenticated","sub":"aaaaaaaa-0000-0000-0000-00000000000a"}', false);
do $$
declare v_act uuid; r jsonb;
begin
  select upd into v_act from act_ids;
  r := public.zad_agent_undo(v_act);
  if (r ->> 'ok')::boolean is not true then raise exception 'FAILED: undo update %', r; end if;
  if (select rating from public.zad_purchase_ratings where item_key = 'milk') <> 'impulse' then raise exception 'FAILED: rating not restored'; end if;

  select new_row into v_act from act_ids;
  r := public.zad_agent_undo(v_act);
  if (r ->> 'ok')::boolean is not true then raise exception 'FAILED: undo create %', r; end if;
  if exists (select 1 from public.zad_purchase_ratings where user_id = 'aaaaaaaa-0000-0000-0000-00000000000a' and item_key = 'رز') then
    raise exception 'FAILED: new rating not removed';
  end if;
  if (public.zad_agent_undo(v_act) ->> 'error') <> 'already_undone' then raise exception 'FAILED: double undo'; end if;
end $$;

select 'purchase_rating: all checks passed';
