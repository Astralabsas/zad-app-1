-- One purchase, five places. An adult says «اشتريت دوا الضغط لماما بـ 120»; what goes through the door is exactly what
-- zad-brain's log_transaction sends (execTransactions.ts: money.purchase with a pharmacy line, then money.updated for
-- «لمين»). Every place prints PASS or FAIL with what was found; the file fails at the end if any place failed.
-- Run order: see one_purchase_story_scaffold.sql.
\set ON_ERROR_STOP on
set client_min_messages = notice;

create temp table story (n serial, scenario text, place text, ok boolean, seen text);
create or replace function pg_temp.say(s text, p text, ok boolean, seen text) returns void language plpgsql as $$
begin
  insert into story (scenario, place, ok, seen) values (s, p, coalesce(ok, false), seen);
  raise notice '% | % | % | %', case when coalesce(ok, false) then 'PASS' else 'FAIL' end, s, p, seen;
end $$;

-- A: the son (a1) and mum (a2), both with accounts in one family, mum consented.  B: a son (b1) whose mum has no account.
insert into auth.users values ('a1000000-0000-0000-0000-000000000001'), ('a2000000-0000-0000-0000-000000000002'),
                              ('b1000000-0000-0000-0000-000000000001'), ('c1000000-0000-0000-0000-000000000001'),
                              ('c2000000-0000-0000-0000-000000000002');
insert into family_groups values ('f0000000-0000-0000-0000-00000000000a'), ('f0000000-0000-0000-0000-00000000000b'),
                                 ('f0000000-0000-0000-0000-00000000000c');
insert into family_members (user_id, family_id) values
  ('a1000000-0000-0000-0000-000000000001', 'f0000000-0000-0000-0000-00000000000a'),
  ('a2000000-0000-0000-0000-000000000002', 'f0000000-0000-0000-0000-00000000000a'),
  ('b1000000-0000-0000-0000-000000000001', 'f0000000-0000-0000-0000-00000000000b'),
  ('c1000000-0000-0000-0000-000000000001', 'f0000000-0000-0000-0000-00000000000c'),
  ('c2000000-0000-0000-0000-000000000002', 'f0000000-0000-0000-0000-00000000000c');
insert into scratch_medicine_grants values
  ('a1000000-0000-0000-0000-000000000001', 'a2000000-0000-0000-0000-000000000002'),
  ('c1000000-0000-0000-0000-000000000001', 'c2000000-0000-0000-0000-000000000002');

-- The medicine is low (4 tablets, 2 a day), its shopping line and its refill task are open.
insert into zad_pharmacy_items (id, user_id, name, remaining_quantity, dose_times, daily_dose_count, for_person) values
  ('aa000000-0000-0000-0000-000000000001', 'a2000000-0000-0000-0000-000000000002', 'دوا الضغط', 4, '08:00,20:00', 2, null),
  ('bb000000-0000-0000-0000-000000000001', 'b1000000-0000-0000-0000-000000000001', 'دوا الضغط', 4, '08:00,20:00', 2, 'ماما'),
  ('cc000000-0000-0000-0000-000000000001', 'c2000000-0000-0000-0000-000000000002', 'كونكور', 4, '08:00,20:00', 2, null);
insert into zad_shopping_list (user_id, item_name) values
  ('a2000000-0000-0000-0000-000000000002', 'دوا الضغط'), ('b1000000-0000-0000-0000-000000000001', 'دوا الضغط'),
  ('c2000000-0000-0000-0000-000000000002', 'كونكور');
insert into family_chores (family_id, title, source_kind, source_ref)
select m.family_id, 'جيب ' || i.name, 'medicine_refill', i.id
  from zad_pharmacy_items i join family_members m on m.user_id = i.user_id;

create or replace function pg_temp.buy(u uuid, k text) returns jsonb language plpgsql as $$
declare r jsonb; w jsonb;
begin
  r := public.zad_commit_intent(jsonb_build_object('user_id', u, 'kind', 'money.purchase', 'client_event_id', k, 'source', 'model',
    'payload', jsonb_build_object('purchase', jsonb_build_object('id', md5(k)::uuid, 'amount', 120, 'title', 'دوا الضغط لماما',
      'category', 'الرعاية الصحية', 'wallet', 'card', 'allow_duplicate', false,
      'lines', jsonb_build_array(jsonb_build_object('name', 'دوا الضغط', 'quantity', 1, 'to', 'pharmacy'))))));
  if (r ->> 'ok')::boolean and not coalesce((r ->> 'duplicate')::boolean, false) then
    w := public.zad_commit_intent(jsonb_build_object('user_id', u, 'kind', 'money.updated', 'client_event_id', k || ':for',
      'source', 'model', 'payload', jsonb_build_object('item_id', r ->> 'row_id', 'patch', jsonb_build_object('for_person', 'ماما'))));
    if not (w ->> 'ok')::boolean then raise exception 'for_person refused: %', w; end if;
  end if;
  return r;
end $$;

create or replace function pg_temp.places(s text, buyer uuid, holder uuid, item uuid) returns void language plpgsql as $$
declare
  k text := 'story:' || s; first jsonb; replay jsonb; again jsonb;
  n int; good int; qty numeric; rows_found text; shop_open int; task_open int; told int; buyer_told int; times text; pday int;
begin
  perform set_config('request.jwt.claims', '{"role":"service_role"}', true);
  first := pg_temp.buy(buyer, k);
  replay := pg_temp.buy(buyer, k);        -- the same request sent twice (retry)
  again := pg_temp.buy(buyer, k || ':2'); -- the same sentence said again

  select count(*), count(*) filter (where category = 'الرعاية الصحية' and for_person = 'ماما' and txn_kind = 'expense')
    into n, good from zad_transactions where user_id = buyer and amount = 120;
  perform pg_temp.say(s, '1 money', n = 1 and good = 1,
    format('%s expense row(s) of 120, %s with health category and for ماما; door ok=%s; retry duplicate=%s; said again: %s',
           n, good, first ->> 'ok', replay ->> 'duplicate', coalesce(again ->> 'reason', 'WRITTEN AGAIN')));

  select remaining_quantity, dose_times, daily_dose_count into qty, times, pday from zad_pharmacy_items where id = item;
  select string_agg(format('[%s of %s: «%s» qty=%s times=%s]', case when id = item then 'the medicine' else 'OTHER ROW' end,
                           case user_id when buyer then 'buyer' else 'mum' end, name, remaining_quantity, coalesce(dose_times, 'none')), ' '),
         count(*) filter (where id <> item)
    into rows_found, n from zad_pharmacy_items where user_id in (buyer, holder);
  perform pg_temp.say(s, '2 pharmacy', qty > 4 and n = 0, rows_found);

  select count(*) into shop_open from zad_shopping_list where user_id = holder and not is_purchased;
  select count(*) into task_open from family_chores where source_ref = item and not is_completed;
  perform pg_temp.say(s, '3 reminder', shop_open = 0 and task_open = 0 and times is not null and qty > pday * 5,
    format('open shopping lines=%s, open refill tasks=%s, dose times on the medicine=%s, stock=%s (still low at <= %s)',
           shop_open, task_open, coalesce(times, 'none'), qty, pday * 5));

  select count(*) filter (where user_id = holder), count(*) filter (where user_id = buyer) into told, buyer_told from app_notifications;
  if holder <> buyer then
    perform pg_temp.say(s, '4 family', told > 0 and qty > 4,
      format('notices to mum=%s; stock she sees on her medicine=%s', told, qty));
  else
    perform pg_temp.say(s, '4 family', not exists (select 1 from app_notifications a join family_members m on m.user_id = a.user_id
      where m.family_id = (select family_id from family_members where user_id = buyer) and a.user_id <> buyer),
      'mum has no account: nobody else in the family is written to');
  end if;
  perform pg_temp.say(s, '5 outbound', buyer_told > 0,
    format('rows queued for the linked buyer (app_notifications, what the bot forwards)=%s', buyer_told));
end $$;

select pg_temp.places('A mum has an account', 'a1000000-0000-0000-0000-000000000001', 'a2000000-0000-0000-0000-000000000002', 'aa000000-0000-0000-0000-000000000001');
select pg_temp.places('B mum has no account', 'b1000000-0000-0000-0000-000000000001', 'b1000000-0000-0000-0000-000000000001', 'bb000000-0000-0000-0000-000000000001');
select pg_temp.places('C stored by brand name', 'c1000000-0000-0000-0000-000000000001', 'c2000000-0000-0000-0000-000000000002', 'cc000000-0000-0000-0000-000000000001');

-- The app's own confirmed «delivered and paid» button kind, run with the customer's session.
do $$
declare r jsonb; msg text;
begin
  perform set_config('request.jwt.claims', '{"sub":"b1000000-0000-0000-0000-000000000001","role":"authenticated"}', true);
  begin
    r := public.zad_record_purchase_service('b1000000-0000-0000-0000-000000000001', jsonb_build_object('id', md5('x')::uuid, 'amount', 7, 'title', 'x'));
    msg := r::text;
  exception when insufficient_privilege then msg := 'forbidden';
  end;
  raise notice 'NOTE | zad_record_purchase_service under a customer session (the path zad_commit_my_intent purchase.received takes): %', msg;
end $$;

do $$
declare bad int; total int;
begin
  select count(*) filter (where not ok), count(*) into bad, total from story;
  raise notice 'SUMMARY: % of % checks pass', total - bad, total;
  if bad > 0 then raise exception 'one purchase story: % of % checks FAIL (see the lines above)', bad, total; end if;
end $$;
