-- One purchase, every place it touches. An adult says «اشتريت دوا الضغط لماما بـ 120»; what goes through the door is what
-- zad-brain sends after medicinePurchase.ts found the medicine (the registered name, 30 tablets, its item_id). Telling mum
-- and the reply are the TypeScript half: functions/zad-brain/onePurchaseStory_test.ts.
\set ON_ERROR_STOP on

create function pg_temp.must(ok boolean, what text, seen text) returns void language plpgsql as $$
begin
  if ok is not true then raise exception 'one purchase: % — found: %', what, seen; end if;
end $$;

-- a: mum has an account and lets her son follow her medicines.  b: the medicine sits on the son's account, for mum.
-- c: like a, stored by its brand name.  d: mum has an account and never agreed.  e: she agreed and keeps this one private.
create temp table home (s text primary key, buyer uuid, holder uuid, item uuid, name text, for_person text, private boolean, agreed boolean);
insert into home
select s, md5(s || 'son')::uuid, case when s = 'b' then md5(s || 'son') else md5(s || 'mum') end::uuid, md5(s || 'item')::uuid,
       case when s = 'c' then 'كونكور' else 'دوا الضغط' end, case when s = 'b' then 'ماما' end, s = 'e', s in ('a', 'c', 'e')
  from unnest(array['a', 'b', 'c', 'd', 'e']) s;
insert into auth.users select buyer from home union select holder from home;
insert into family_groups select md5(s)::uuid from home;
insert into family_members (user_id, family_id) select buyer, md5(s)::uuid from home union select holder, md5(s)::uuid from home;
insert into scratch_medicine_grants select buyer, holder from home where agreed;

-- Four tablets left, two a day; its shopping line and its refill task are open.
insert into zad_pharmacy_items (id, user_id, name, remaining_quantity, dose_times, daily_dose_count, for_person, is_private)
select item, holder, name, 4, '08:00,20:00', 2, for_person, private from home;
insert into zad_shopping_list (user_id, item_name) select holder, name from home;
insert into family_chores (id, family_id, title, source_kind, source_ref)
select md5(s || 'task')::uuid, md5(s)::uuid, 'جيب ' || name, 'medicine_refill', item from home;

create function pg_temp.buy(p_s text, p_key text) returns jsonb language sql as $$
  select public.zad_commit_intent(jsonb_build_object('user_id', buyer, 'kind', 'money.purchase', 'client_event_id', p_key, 'source', 'model',
    'payload', jsonb_build_object('purchase', jsonb_build_object('id', md5(p_key)::uuid, 'amount', 120, 'title', 'دوا الضغط لماما',
      'category', 'الرعاية الصحية', 'wallet', 'card', 'allow_duplicate', false,
      'lines', jsonb_build_array(jsonb_build_object('name', name, 'quantity', 30, 'unit', 'قرص', 'to', 'pharmacy', 'item_id', item))))))
    from home where s = p_s $$;
create function pg_temp.seen(p_s text) returns jsonb language sql as $$
  select jsonb_build_object('stock', i.remaining_quantity, 'times', i.dose_times,
    'lines_open', (select count(*) from zad_shopping_list l where l.user_id = h.holder and not l.is_purchased),
    'tasks_open', (select count(*) from family_chores c where c.source_ref = h.item and not c.is_completed),
    'expenses', (select count(*) from zad_transactions t where t.user_id = h.buyer and t.amount = 120),
    'other_medicines', (select count(*) from zad_pharmacy_items o where o.user_id in (h.buyer, h.holder) and o.id <> h.item))
    from home h join zad_pharmacy_items i on i.id = h.item where h.s = p_s $$;

select set_config('request.jwt.claims', '{"role":"service_role"}', false);

-- Bought once, sent twice, then said again: the money once, her medicine 4 + 30, nothing left open, no second medicine row.
do $$
declare v text; r jsonb;
begin
  foreach v in array array['a', 'b', 'c'] loop
    r := pg_temp.buy(v, 'story:' || v);
    perform pg_temp.must((r ->> 'ok')::boolean, v || ': the purchase is written', r::text);
    perform pg_temp.buy(v, 'story:' || v);
    r := pg_temp.buy(v, 'again:' || v);
    perform pg_temp.must(not (r ->> 'ok')::boolean, v || ': the same sentence again is not a second purchase', r::text);
    perform pg_temp.must(pg_temp.seen(v) = '{"stock":34,"times":"08:00,20:00","lines_open":0,"tasks_open":0,"expenses":1,"other_medicines":0}',
                         v || ': money, stock, shopping line and task', pg_temp.seen(v)::text);
  end loop;
end $$;

-- No consent, or a medicine she keeps private: nothing of hers moves.
do $$
declare v text;
begin
  foreach v in array array['d', 'e'] loop
    perform pg_temp.buy(v, 'story:' || v);
    perform pg_temp.must(pg_temp.seen(v) @> '{"stock":4,"lines_open":1,"tasks_open":1}', v || ': hers is untouched', pg_temp.seen(v)::text);
  end loop;
end $$;

-- The app's own restock button, in mum's session: the same loop closes past the guards on family tasks.
do $$
declare v home%rowtype;
begin
  select * into v from home where s = 'd';
  perform set_config('request.jwt.claims', json_build_object('sub', v.holder, 'role', 'authenticated')::text, true);
  perform public.zad_pharmacy_restock(v.holder, gen_random_uuid(), v.item, 20);
  perform pg_temp.must(pg_temp.seen('d') @> '{"stock":24,"lines_open":0,"tasks_open":0}', 'the restock button closes the loop', pg_temp.seen('d')::text);
end $$;

-- zad_medicine_task_done writes its restock under the task's own id and closes the task itself: not closed under its feet.
do $$
begin
  insert into zad_pharmacy_restocks (id, user_id, item_id, quantity) select md5('etask')::uuid, holder, item, 10 from home where s = 'e';
  perform pg_temp.must(pg_temp.seen('e') @> '{"lines_open":0,"tasks_open":1}', 'the refill task closes itself', pg_temp.seen('e')::text);
end $$;

-- Telegram's confirm card keeps the whole proposal, and only an object.
do $$
begin
  insert into telegram_pending_writes (user_id, chat_id, txn_kind, amount, title, input)
  select buyer, 1, 'expense', 120, 'دوا الضغط لماما', '{"for_person":"ماما","wallet":"cash"}' from home where s = 'a';
  begin
    insert into telegram_pending_writes (user_id, chat_id, txn_kind, amount, title, input) select buyer, 1, 'expense', 1, 'x', '[]' from home where s = 'a';
    raise exception 'an array was accepted as a proposal';
  exception when check_violation then null;
  end;
end $$;
