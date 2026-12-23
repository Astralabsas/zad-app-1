-- E26d: ملخص مخزون العيلة + فرد بعيد. بابا (admin) وسارة (member، البعيدة) وحمزة (child) وعمو (member) وغريب (عيلة تانية).
\set ON_ERROR_STOP on

insert into public.zad_inventory (user_id, family_id, item_name, quantity, expiry_date, low_stock_threshold) values
  ('00000000-0000-0000-0000-0000000000a1', 'f0000000-0000-0000-0000-00000000000f', 'رز', 1, null, 2),
  ('00000000-0000-0000-0000-0000000000b1', 'f0000000-0000-0000-0000-00000000000f', 'زيت', 5, null, 2),
  ('00000000-0000-0000-0000-0000000000b1', 'f0000000-0000-0000-0000-00000000000f', 'لبن', 0, to_char(current_date + 2, 'YYYY-MM-DD'), 2),
  ('00000000-0000-0000-0000-0000000000b1', 'f0000000-0000-0000-0000-00000000000f', 'جبنة', 1, 'مش تاريخ', 2),
  ('00000000-0000-0000-0000-0000000000c1', 'f0000000-0000-0000-0000-00000000000f', 'سناكس حمزة', 1, null, 2),
  ('00000000-0000-0000-0000-0000000000d1', 'f0000000-0000-0000-0000-0000000000a0', 'صنف الغريب', 1, null, 2);
insert into public.zad_users (id, currency) values ('00000000-0000-0000-0000-0000000000b1', 'CAD') on conflict (id) do update set currency = 'CAD';
insert into public.zad_pharmacy_items (id, user_id, name, remaining_quantity, is_private) values
  ('11111111-0000-0000-0000-0000000000b1', '00000000-0000-0000-0000-0000000000b1', 'بنادول', 10, false),
  ('11111111-0000-0000-0000-0000000000b2', '00000000-0000-0000-0000-0000000000b1', 'دوا سري', 2, true);
insert into public.zad_pharmacy_doses (user_id, item_id, scheduled_at, status) values
  ('00000000-0000-0000-0000-0000000000b1', '11111111-0000-0000-0000-0000000000b1', now() - interval '1 day', 'missed'),
  ('00000000-0000-0000-0000-0000000000b1', '11111111-0000-0000-0000-0000000000b2', now() - interval '1 day', 'missed');
insert into public.zad_transactions (user_id, amount, category, txn_kind) values
  ('00000000-0000-0000-0000-0000000000b1', 100, 'أكل', 'expense'), ('00000000-0000-0000-0000-0000000000b1', 50, 'مواصلات', 'expense'),
  ('00000000-0000-0000-0000-0000000000b1', 999, 'مرتب', 'income'),
  ('00000000-0000-0000-0000-0000000000c1', 77, 'ألعاب', 'expense');
insert into public.zad_family_shares (family_id, owner_id, viewer_id, scope, status) values
  ('f0000000-0000-0000-0000-00000000000f', '00000000-0000-0000-0000-0000000000b1', '00000000-0000-0000-0000-0000000000a1', 'spending', 'granted'),
  ('f0000000-0000-0000-0000-00000000000f', '00000000-0000-0000-0000-0000000000c1', '00000000-0000-0000-0000-0000000000a1', 'medicines', 'granted');

set role authenticated;

-- بابا: ملخص العيلة. ٥ أصناف (من غير الغريب): منخفض = رز + جبنة + سناكس = ٣ (لبن خلص مش منخفض)، خلص ١، قرب انتهاءه ١.
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000a1","role":"authenticated"}', false);
do $$
declare r jsonb;
begin
  r := public.zad_view_family_stock();
  if not (r ->> 'ok')::boolean or (r ->> 'items')::int <> 5 then raise exception 'items: %', r; end if;
  if (r ->> 'low')::int <> 3 or (r ->> 'out')::int <> 1 or (r ->> 'expiring_7d')::int <> 1 then raise exception 'counts: %', r; end if;
  if r::text like '%الغريب%' then raise exception 'other family stock leaked'; end if;
  -- ولي الأمر شايف توزيع حمزة
  if not exists (select 1 from jsonb_array_elements(r -> 'members') m where m ->> 'user_id' = '00000000-0000-0000-0000-0000000000c1') then
    raise exception 'guardian sees the child in the breakdown';
  end if;
  if r -> 'members' -> 0 ->> 'is_me' <> 'true' then raise exception 'me first'; end if;
end $$;

-- بابا ← سارة (البعيدة): مخزن + دوا مفتوح (adults together: العلني بس) + صرف بموافقة. من غير معاملات.
do $$
declare r jsonb;
begin
  r := public.zad_view_remote_member('00000000-0000-0000-0000-0000000000b1');
  if not (r ->> 'ok')::boolean or r ->> 'kind' <> 'adult' then raise exception 'shape: %', r; end if;
  if r -> 'sections' <> '["stock","medicines","spending"]'::jsonb then raise exception 'sections: %', r -> 'sections'; end if;
  if (r -> 'stock' ->> 'items')::int <> 3 or (r -> 'stock' ->> 'low')::int <> 2 then raise exception 'stock: %', r -> 'stock'; end if;
  if (r -> 'medicines' ->> 'active')::int <> 1 or (r -> 'medicines' ->> 'missed_7d')::int <> 1 then raise exception 'private medicine leaked: %', r -> 'medicines'; end if;
  if r ->> 'currency' is distinct from 'CAD' then raise exception 'subject currency: %', r; end if;
  if (r -> 'spending' ->> 'spent_30d')::numeric <> 150 then raise exception 'spend: %', r -> 'spending'; end if;
  -- amount is double precision in production: the per-category rounding is what failed there (20261233800000).
  if r -> 'spending' -> 'top' -> 0 <> '{"category":"أكل","amount":100.00}'::jsonb then raise exception 'top: %', r -> 'spending'; end if;
  if r::text like '%999%' or r::text like '%مرتب%' then raise exception 'income leaked'; end if;
  if r -> 'spending' ? 'transactions' then raise exception 'no transactions'; end if;
  -- حمزة: ولي أمره: مخزن + دوا بالموافقة التلقائية، من غير أي صرف (ولا حتى «محتاج موافقة»)
  r := public.zad_view_remote_member('00000000-0000-0000-0000-0000000000c1');
  if not (r ->> 'ok')::boolean or r ->> 'kind' <> 'child' then raise exception 'child shape: %', r; end if;
  if r -> 'sections' <> '["stock","medicines"]'::jsonb or r -> 'locked' <> '[]'::jsonb or jsonb_typeof(r -> 'spending') <> 'null'
     or r::text like '%ألعاب%' or r::text like '%77%' then raise exception 'child money hidden: %', r; end if;
  -- غريب وعيلة تانية ونفسي وnull: نفس الرد
  if public.zad_view_remote_member('00000000-0000-0000-0000-0000000000d1') ->> 'reason' is distinct from 'member_not_found'
     or public.zad_view_remote_member('00000000-0000-0000-0000-0000000000a1') ->> 'reason' is distinct from 'member_not_found'
     or public.zad_view_remote_member(null) ->> 'reason' is distinct from 'member_not_found' then raise exception 'not found'; end if;
end $$;

-- تكملة: remote من السمة المفتوحة بس. من غير سمة: false. سمة student_abroad على بيت سارة نفسه: true. سمة مقفولة أو لسه ماجتش: false.
-- (postgres يكتب الصفوف: الجداول دي مقفولة للتطبيق)
reset role;
insert into public.zad_household_members (id, user_id, display_name, kind, linked_user_id) values
  ('aaaaaaaa-0000-0000-0000-0000000000b1', '00000000-0000-0000-0000-0000000000b1', 'سارة', 'self', null),
  ('aaaaaaaa-0000-0000-0000-0000000000a2', '00000000-0000-0000-0000-0000000000a1', 'سارة عند بابا', 'adult', '00000000-0000-0000-0000-0000000000b1');
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000a1","role":"authenticated"}', false);
do $$ begin
  if (public.zad_view_remote_member('00000000-0000-0000-0000-0000000000b1') ->> 'remote')::boolean then raise exception 'no trait, not remote'; end if;
end $$;
reset role;
insert into public.zad_household_traits (user_id, member_id, trait, starts_on, ends_on) values
  ('00000000-0000-0000-0000-0000000000b1', 'aaaaaaaa-0000-0000-0000-0000000000b1', 'student_abroad', current_date - 30, current_date - 1),
  ('00000000-0000-0000-0000-0000000000b1', 'aaaaaaaa-0000-0000-0000-0000000000b1', 'alone', current_date - 30, null),
  ('00000000-0000-0000-0000-0000000000b1', 'aaaaaaaa-0000-0000-0000-0000000000b1', 'travelling', current_date + 5, null);
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000a1","role":"authenticated"}', false);
do $$ begin
  if (public.zad_view_remote_member('00000000-0000-0000-0000-0000000000b1') ->> 'remote')::boolean then
    raise exception 'ended, other-kind and future traits do not make a member remote';
  end if;
end $$;
reset role;
insert into public.zad_household_traits (user_id, member_id, trait, starts_on) values
  ('00000000-0000-0000-0000-0000000000b1', 'aaaaaaaa-0000-0000-0000-0000000000b1', 'student_abroad', current_date - 3);
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000a1","role":"authenticated"}', false);
do $$ declare r jsonb; begin
  r := public.zad_view_remote_member('00000000-0000-0000-0000-0000000000b1');
  if not (r ->> 'remote')::boolean then raise exception 'open student_abroad on self = remote: %', r; end if;
  -- حمزة والغريب: مش بعيدين
  if (public.zad_view_remote_member('00000000-0000-0000-0000-0000000000c1') ->> 'remote')::boolean then raise exception 'child not remote'; end if;
end $$;
-- مربوط بحساب سارة من بيت بابا (linked_user_id): بعيد برضه (بعد ما نقفل سمة سارة نفسها)
reset role;
update public.zad_household_traits set ends_on = current_date - 1 where member_id = 'aaaaaaaa-0000-0000-0000-0000000000b1';
insert into public.zad_household_traits (user_id, member_id, trait, starts_on) values
  ('00000000-0000-0000-0000-0000000000a1', 'aaaaaaaa-0000-0000-0000-0000000000a2', 'travelling', current_date);
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000a1","role":"authenticated"}', false);
do $$ begin
  if not (public.zad_view_remote_member('00000000-0000-0000-0000-0000000000b1') ->> 'remote')::boolean then
    raise exception 'linked household member with an open trait = remote';
  end if;
end $$;
-- بيت غريب بيربط سارة بسمة مفتوحة: مايأثرش على بابا (البيت مش من عيلته)
reset role;
update public.zad_household_traits set ends_on = current_date - 1 where member_id = 'aaaaaaaa-0000-0000-0000-0000000000a2';
insert into public.zad_household_members (id, user_id, display_name, kind, linked_user_id) values
  ('aaaaaaaa-0000-0000-0000-0000000000d1', '00000000-0000-0000-0000-0000000000d1', 'سارة عند الغريب', 'adult', '00000000-0000-0000-0000-0000000000b1');
insert into public.zad_household_traits (user_id, member_id, trait, starts_on) values
  ('00000000-0000-0000-0000-0000000000d1', 'aaaaaaaa-0000-0000-0000-0000000000d1', 'student_abroad', current_date);
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000a1","role":"authenticated"}', false);
do $$ begin
  if (public.zad_view_remote_member('00000000-0000-0000-0000-0000000000b1') ->> 'remote')::boolean then
    raise exception 'a stranger household must not flag a member remote';
  end if;
end $$;

-- سارة (member): مش admin فمش بتشوف مخزن حمزة في التوزيع ولا ملفه. ومن غير موافقة: الصرف locked، وكل أدويته العلنية بس.
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000b1","role":"authenticated"}', false);
do $$
declare r jsonb;
begin
  r := public.zad_view_family_stock();
  if exists (select 1 from jsonb_array_elements(r -> 'members') m where m ->> 'user_id' = '00000000-0000-0000-0000-0000000000c1') then
    raise exception 'non-guardian must not see the child breakdown';
  end if;
  if public.zad_view_remote_member('00000000-0000-0000-0000-0000000000c1') ->> 'reason' is distinct from 'member_not_found' then
    raise exception 'non-guardian cannot open a child';
  end if;
  r := public.zad_view_remote_member('00000000-0000-0000-0000-0000000000a1');
  if r -> 'locked' <> '["spending"]'::jsonb or jsonb_typeof(r -> 'spending') <> 'null' then raise exception 'locked: %', r; end if;
end $$;

-- طلب الإذن: askable = المقفول اللي لسه ماتطلبش (سارة ← بابا: spending)، والمطلوب بيتحول لـpending، والطفل مالوش askable.
do $$ declare r jsonb; begin
  r := public.zad_view_remote_member('00000000-0000-0000-0000-0000000000a1');
  if r -> 'askable' <> '["spending"]'::jsonb or r -> 'pending' <> '[]'::jsonb then raise exception 'askable: %', r; end if;
  -- zad_family_request_share الحقيقية (20261130120000) بتدخل صف pending بالشكل ده؛ مش في سلسلة السكافولد، فبنحط الصف نفسه.
  insert into public.zad_family_shares (family_id, owner_id, viewer_id, scope, status)
  values ('f0000000-0000-0000-0000-00000000000f', '00000000-0000-0000-0000-0000000000a1', '00000000-0000-0000-0000-0000000000b1', 'spending', 'pending');
  r := public.zad_view_remote_member('00000000-0000-0000-0000-0000000000a1');
  if r -> 'askable' <> '[]'::jsonb or r -> 'pending' <> '["spending"]'::jsonb then raise exception 'pending after ask: %', r; end if;
end $$;
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000a1","role":"authenticated"}', false);
do $$ begin
  if public.zad_view_remote_member('00000000-0000-0000-0000-0000000000c1') -> 'askable' <> '[]'::jsonb then raise exception 'a child is never askable'; end if;
end $$;
-- حتى لو دوا الطفل مقفول (من غير موافقة)، مالوش askable
reset role;
delete from public.zad_family_shares where owner_id = '00000000-0000-0000-0000-0000000000c1';
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000a1","role":"authenticated"}', false);
do $$ declare r jsonb; begin
  r := public.zad_view_remote_member('00000000-0000-0000-0000-0000000000c1');
  if r -> 'locked' <> '["medicines"]'::jsonb or r -> 'askable' <> '[]'::jsonb then raise exception 'locked child medicines not askable: %', r; end if;
end $$;
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000b1","role":"authenticated"}', false);

-- حمزة (قاصر): مفيش حاجة عن حد.
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000c1","role":"authenticated"}', false);
do $$ begin
  if public.zad_view_family_stock() ->> 'reason' is distinct from 'minor_no_access'
     or public.zad_view_remote_member('00000000-0000-0000-0000-0000000000b1') ->> 'reason' is distinct from 'minor_no_access' then
    raise exception 'minor sees nothing';
  end if;
end $$;

-- من غير تسجيل دخول
select set_config('request.jwt.claims', '{"role":"anon"}', false);
do $$ begin
  begin perform public.zad_view_family_stock(); raise exception 'anon stock allowed';
  exception when sqlstate '42501' then null; end;
  begin perform public.zad_view_remote_member('00000000-0000-0000-0000-0000000000b1'); raise exception 'anon member allowed';
  exception when sqlstate '42501' then null; end;
end $$;
select 'family_stock_remote_member ok' as result;
