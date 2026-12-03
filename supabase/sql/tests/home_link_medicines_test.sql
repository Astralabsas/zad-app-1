-- E29: دوا البيت التاني. بعد: سلسلة home_links، home_link_medicines_scaffold، 20261203180000.
-- كل حالة قفل متثبتة: قبل الضغطة، شخص مش متختار، قاصر، خاص، مخزون/سعر، فك المشاركة، فك الربط، الخروج من البيت.
\set ON_ERROR_STOP on
create function pg_temp.check(ok boolean, msg text) returns void language plpgsql as $$
begin if ok is not true then raise exception 'FAILED: %', msg; end if; end $$;
create function pg_temp.u(x text) returns uuid language sql immutable as $$ select ('a0000000-0000-0000-0000-0000000000' || x)::uuid $$;
create function pg_temp.f(i int) returns uuid language sql immutable as $$ select ('f0000000-0000-0000-0000-00000000000' || i)::uuid $$;
create function pg_temp.as_user(x text) returns void language sql as $$
  select set_config('request.jwt.claims', jsonb_build_object('role', 'authenticated', 'sub', pg_temp.u(x))::text, false) $$;
create sequence pg_temp.n;
create function pg_temp.door(x text, p_kind text, p_payload jsonb default '{}') returns text language plpgsql as $$
declare r jsonb;
begin
  perform pg_temp.as_user(x);
  r := public.zad_commit_my_intent(p_kind, 'med-link:' || nextval('pg_temp.n'), p_payload);
  return case when (r ->> 'ok')::boolean then 'ok' else r ->> 'reason' end;
end $$;
create function pg_temp.share(x text, p_link uuid, p_viewer text, p_on boolean default true) returns text language plpgsql as $$
declare r jsonb;
begin
  perform pg_temp.as_user(x);
  r := public.zad_home_link_meds_set(p_link, pg_temp.u(p_viewer), p_on);
  return case when (r ->> 'ok')::boolean then 'ok' else r ->> 'reason' end;
end $$;
create function pg_temp.view(x text) returns jsonb language plpgsql as $$
begin perform pg_temp.as_user(x); return public.zad_home_link_meds(); end $$;
create function pg_temp.seen(x text) returns int language sql as $$
  select coalesce(sum(jsonb_array_length(s -> 'medicines')), 0)::int from jsonb_array_elements(pg_temp.view(x) -> 'shared_with_me') s $$;

-- البيت ١: a1 أدمن، a2 بالغ، a3 قاصر. البيت ٢: b1 أدمن، b2 بالغ، b3 قاصر، b4 «عضو» متسجل طفل. البيت ٣: c1.
insert into auth.users select pg_temp.u(x) from unnest(array['a1','a2','a3','b1','b2','b3','b4','c1']) x;
insert into public.family_groups (id) select pg_temp.f(i) from generate_series(1, 3) i;
insert into public.family_members (family_id, user_id, role, alias, member_kind)
select pg_temp.f(f), pg_temp.u(x), r, 'n-' || x, k
  from (values (1, 'a1', 'admin', null), (1, 'a2', 'member', null), (1, 'a3', 'child', 'child'),
               (2, 'b1', 'admin', null), (2, 'b2', 'member', null), (2, 'b3', 'child', 'child'), (2, 'b4', 'member', 'child'),
               (3, 'c1', 'admin', null)) v(f, x, r, k);
-- أدوية a1: عادي، «لمين» فرد من غير حساب، خاص، ودوا مربوط ببالغ تاني له حساب.
insert into public.zad_pharmacy_items (user_id, name, dosage, dose_times, for_person, family_member_id, is_private, remaining_quantity, price)
values (pg_temp.u('a1'), 'med-plain', '1 pill', '09:00', null, null, false, 17, 250),
       (pg_temp.u('a1'), 'med-relative', '5 ml', '21:00', 'grandma', null, false, 3, 90),
       (pg_temp.u('a1'), 'med-private', '1', '10:00', null, null, true, 4, 10),
       (pg_temp.u('a1'), 'med-of-a2', '1', '11:00', null,
        (select id from public.family_members where user_id = pg_temp.u('a2')), false, 4, 10),
       (pg_temp.u('a2'), 'med-a2-own', '1', '12:00', null, null, false, 1, 1);

select pg_temp.check(pg_temp.door('a1', 'family.link_invited') = 'ok', 'invite');
create temp table k as select code, id from public.zad_family_links;
select pg_temp.check(pg_temp.share('a1', id, 'b1') = 'link_not_found', 'a pending link shares nothing') from k;
select pg_temp.check(pg_temp.door('b1', 'family.link_accepted', jsonb_build_object('code', code)) = 'ok', 'accept') from k;

-- إشعار القبول لبالغين البيت الداعي بس.
select pg_temp.check((select array_agg(user_id order by user_id) = array[pg_temp.u('a1'), pg_temp.u('a2')]
  from public.app_notifications), 'the inviting adults hear the code was accepted, minors do not');

-- مقفول افتراضياً: الربط لوحده مابيفتحش حاجة لحد.
select pg_temp.check(pg_temp.seen('b1') = 0 and pg_temp.seen('b2') = 0, 'linking alone shares no medicine');
select pg_temp.check((select count(*) = 0 from public.zad_home_link_med_shares), 'no default row');
select pg_temp.check(jsonb_array_length(pg_temp.view('a1') -> 'links' -> 0 -> 'people') = 2, 'the owner picks among adults only');
select pg_temp.check(pg_temp.view('a1') -> 'links' -> 0 -> 'people' @> '[{"name":"n-b2","shared":false}]', 'by name, closed');
select pg_temp.check(pg_temp.view('a3') = '{"links":[],"shared_with_me":[]}'::jsonb, 'a minor sees nothing');
select pg_temp.check(pg_temp.view('c1') = '{"links":[],"shared_with_me":[]}'::jsonb, 'an unlinked home sees nothing');

-- مين مايتختارش ومين مايختارش.
select pg_temp.check(pg_temp.share('a1', id, 'b3') = 'person_not_allowed', 'a minor cannot be picked') from k;
select pg_temp.check(pg_temp.share('a1', id, 'b4') = 'person_not_allowed', 'a member marked child cannot be picked') from k;
select pg_temp.check(pg_temp.share('a1', id, 'c1') = 'person_not_allowed', 'a third home cannot be picked') from k;
select pg_temp.check(pg_temp.share('a1', id, 'a2') = 'person_not_allowed', 'own home is not the other home') from k;
select pg_temp.check(pg_temp.share('a3', id, 'b1') = 'minor_not_allowed', 'a minor cannot share') from k;
select pg_temp.check(pg_temp.share('c1', id, 'b1') = 'link_not_found', 'a stranger cannot use the link') from k;
select pg_temp.check((select count(*) = 0 from public.zad_home_link_med_shares), 'refusals wrote nothing');

-- الضغطة: b1 بس، لأدوية a1 بس، ومن غير المخزون والسعر والخاص ودوا البالغ التاني.
select pg_temp.check(pg_temp.share('a1', id, 'b1') = 'ok', 'the owner shares with one person') from k;
select pg_temp.check(pg_temp.seen('b1') = 2, 'the picked person sees the two shareable medicines');
select pg_temp.check(pg_temp.view('b1')::text like '%med-plain%' and pg_temp.view('b1')::text like '%med-relative%', 'names');
select pg_temp.check(pg_temp.view('b1')::text !~ 'med-private|med-of-a2|med-a2-own', 'private, another adult''s and other owners'' stay closed');
select pg_temp.check(pg_temp.view('b1')::text !~ 'remaining|price|quantity|unit', 'no stock and no spending');
select pg_temp.check(pg_temp.view('b1') -> 'shared_with_me' -> 0 ->> 'owner_name' = 'n-a1', 'from whom');
select pg_temp.check(pg_temp.seen('b2') = 0, 'the other adult of that home sees nothing');
select pg_temp.check(pg_temp.seen('b3') = 0 and pg_temp.seen('b4') = 0, 'their minors see nothing');
select pg_temp.check(pg_temp.seen('a2') = 0, 'nothing flows back');
select pg_temp.check(pg_temp.view('a1') -> 'links' -> 0 -> 'people' @> '[{"name":"n-b1","shared":true}]', 'the owner sees who');

-- من غير definer: الجدول مقفول، وصيدلية صاحبها مقفولة على البيت التاني.
set role authenticated;
select pg_temp.as_user('b1');
select pg_temp.check((select count(*) = 0 from public.zad_pharmacy_items), 'no row of the other home through RLS');
do $$ begin
  perform 1 from public.zad_home_link_med_shares;
  raise exception 'FAILED: shares table readable';
exception when insufficient_privilege then null; end $$;
do $$ begin
  insert into public.zad_home_link_med_shares select * from public.zad_home_link_med_shares;
  raise exception 'FAILED: direct write allowed';
exception when insufficient_privilege then null; end $$;
reset role;

-- شيل المشاركة = القفل فوراً.
select pg_temp.check(pg_temp.share('a1', id, 'b1', false) = 'ok', 'owner withdraws') from k;
select pg_temp.check(pg_temp.seen('b1') = 0 and (select count(*) = 0 from public.zad_home_link_med_shares), 'closed at once');

-- بقى قاصر بعد المشاركة = مقفول.
select pg_temp.check(pg_temp.share('a1', id, 'b2') = 'ok', 'share with b2') from k;
select pg_temp.check(pg_temp.seen('b2') = 2, 'b2 sees');
update public.family_members set member_kind = 'child' where user_id = pg_temp.u('b2');
select pg_temp.check(pg_temp.seen('b2') = 0, 'a viewer marked as a child sees nothing');
update public.family_members set member_kind = null where user_id = pg_temp.u('b2');
update public.family_members set member_kind = 'child' where user_id = pg_temp.u('a1');
select pg_temp.check(pg_temp.seen('b2') = 0, 'an owner marked as a child shares nothing');
update public.family_members set member_kind = null where user_id = pg_temp.u('a1');

-- خرج من بيته = الصف بيتمسح، ورجوعه محتاج ضغطة جديدة.
delete from public.family_members where user_id = pg_temp.u('b2');
select pg_temp.check((select count(*) = 0 from public.zad_home_link_med_shares), 'leaving removes the share');
insert into public.family_members (family_id, user_id, role, alias) values (pg_temp.f(2), pg_temp.u('b2'), 'member', 'n-b2');
select pg_temp.check(pg_temp.seen('b2') = 0, 'rejoining reopens nothing');

-- فك الربط = القفل فوراً + إشعار البيت التاني.
select pg_temp.check(pg_temp.share('a1', id, 'b1') = 'ok', 'share again') from k;
delete from public.app_notifications;
select pg_temp.check(pg_temp.door('b1', 'family.link_revoked', jsonb_build_object('link_id', id)) = 'ok', 'unlink') from k;
select pg_temp.check(pg_temp.seen('b1') = 0 and (select count(*) = 0 from public.zad_home_link_med_shares), 'unlink closes access');
select pg_temp.check((select array_agg(user_id order by user_id) = array[pg_temp.u('a1'), pg_temp.u('a2')]
  from public.app_notifications), 'only the other home''s adults hear of the unlink');
select pg_temp.check(pg_temp.share('a1', id, 'b1') = 'link_not_found', 'a revoked link shares nothing') from k;

-- إشعار واقع مايوقفش الفك.
select pg_temp.check(pg_temp.door('a1', 'family.link_invited') = 'ok', 'invite again');
select pg_temp.check(pg_temp.door('b1', 'family.link_accepted',
  jsonb_build_object('code', (select code from public.zad_family_links where status = 'pending'))) = 'ok', 'accept again');
create temp table k2 as select id from public.zad_family_links where status = 'active';
select pg_temp.check(pg_temp.share('a1', id, 'b1') = 'ok', 'share on the new link') from k2;
alter table public.app_notifications rename to app_notifications_gone;
select pg_temp.check(pg_temp.door('a1', 'family.link_revoked', jsonb_build_object('link_id', id)) = 'ok', 'unlink without notify') from k2;
select pg_temp.check(pg_temp.seen('b1') = 0, 'closed even when the notification fails');
alter table public.app_notifications_gone rename to app_notifications;

-- مسح الحساب بيشيل صفوفه (cascade على auth.users).
select pg_temp.check(pg_temp.door('a1', 'family.link_invited') = 'ok', 'third invite');
select pg_temp.check(pg_temp.door('b1', 'family.link_accepted',
  jsonb_build_object('code', (select code from public.zad_family_links where status = 'pending'))) = 'ok', 'third accept');
select pg_temp.check(pg_temp.share('a1', id, 'b1') = 'ok', 'share before deletion') from public.zad_family_links where status = 'active';
delete from auth.users where id = pg_temp.u('b1');
select pg_temp.check((select count(*) = 0 from public.zad_home_link_med_shares), 'account deletion removes the share');
select 'home_link_medicines: all checks passed';
