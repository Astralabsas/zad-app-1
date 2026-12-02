-- E28 بنود ٥ و٦ (20261202120000): الخصوصية (افتراضي مقفول، القاصر، السؤال مرة)، «انسَ ده»، الفلوس معلّقة لحد الضغطة،
-- سجل «اتعلّمت إيه» والتراجع للسمات. بعد: household_privacy_learned_scaffold + المايجريشن.
\set ON_ERROR_STOP on

create function pg_temp.check(ok boolean, msg text) returns void language plpgsql as $$
begin if ok is not true then raise exception 'FAILED: %', msg; end if; end $$;
create function pg_temp.fails(q text) returns boolean language plpgsql as $$
begin execute q; return false; exception when others then return true; end $$;

-- أ = صاحب، ب = بالغ في نفس العيلة، ج = قاصر (role child) في نفس العيلة، د = بالغ في عيلة تانية
insert into auth.users values ('aaaaaaaa-0000-0000-0000-00000000000a'), ('aaaaaaaa-0000-0000-0000-00000000000b'),
  ('aaaaaaaa-0000-0000-0000-00000000000c'), ('aaaaaaaa-0000-0000-0000-00000000000d');
insert into public.zad_users (id, name) values ('aaaaaaaa-0000-0000-0000-00000000000a', 'أ'), ('aaaaaaaa-0000-0000-0000-00000000000b', 'ب'),
  ('aaaaaaaa-0000-0000-0000-00000000000c', 'ج'), ('aaaaaaaa-0000-0000-0000-00000000000d', 'د');
select public.zad_self_member('aaaaaaaa-0000-0000-0000-00000000000a');
select public.zad_self_member('aaaaaaaa-0000-0000-0000-00000000000b');
insert into public.family_groups (id) values ('bbbbbbbb-0000-0000-0000-000000000001'), ('bbbbbbbb-0000-0000-0000-000000000002');
insert into public.family_members (family_id, user_id, role) values
  ('bbbbbbbb-0000-0000-0000-000000000001', 'aaaaaaaa-0000-0000-0000-00000000000a', 'admin'),
  ('bbbbbbbb-0000-0000-0000-000000000001', 'aaaaaaaa-0000-0000-0000-00000000000b', 'member'),
  ('bbbbbbbb-0000-0000-0000-000000000001', 'aaaaaaaa-0000-0000-0000-00000000000c', 'child'),
  ('bbbbbbbb-0000-0000-0000-000000000002', 'aaaaaaaa-0000-0000-0000-00000000000d', 'admin');

-- مشتقات إشعارين من أ
insert into public.zad_notification_ingest_events (id, user_id, dedupe_hash, package_name, title, body, fuzzy_tokens) values
  ('cccccccc-0000-0000-0000-000000000001', 'aaaaaaaa-0000-0000-0000-00000000000a', 'h1', 'com.clinic', 'موعد', 'موعدك الخميس 5م', '{x}'),
  ('cccccccc-0000-0000-0000-000000000002', 'aaaaaaaa-0000-0000-0000-00000000000a', 'h2', 'com.clinic', 'تاني', 'نص تاني', '{y}'),
  ('cccccccc-0000-0000-0000-000000000003', 'aaaaaaaa-0000-0000-0000-00000000000a', 'h3', 'com.shop', 'عرض', 'خصم', '{z}');
insert into public.zad_life_events (user_id, ingest_event_id, title) values
  ('aaaaaaaa-0000-0000-0000-00000000000a', 'cccccccc-0000-0000-0000-000000000001', 'دكتور الخميس'),
  ('aaaaaaaa-0000-0000-0000-00000000000a', 'cccccccc-0000-0000-0000-000000000002', 'دكتور تاني'),
  ('aaaaaaaa-0000-0000-0000-00000000000a', 'cccccccc-0000-0000-0000-000000000003', 'مناسبة المحل');
insert into public.zad_notification_offers (user_id, ingest_event_id, package_name, item, code, link) values
  ('aaaaaaaa-0000-0000-0000-00000000000a', 'cccccccc-0000-0000-0000-000000000003', 'com.shop', 'لبن', 'SECRET', 'http://x');
insert into public.zad_transactions (id, user_id, amount) values ('dddddddd-0000-0000-0000-000000000001', 'aaaaaaaa-0000-0000-0000-00000000000a', 50);
insert into public.zad_transaction_proposals (user_id, source_event_id, status, transaction_id) values
  ('aaaaaaaa-0000-0000-0000-00000000000a', 'cccccccc-0000-0000-0000-000000000001', 'awaiting_confirmation', null),
  ('aaaaaaaa-0000-0000-0000-00000000000a', 'cccccccc-0000-0000-0000-000000000001', 'posted', 'dddddddd-0000-0000-0000-000000000001');

create function pg_temp.as_user(p text) returns void language plpgsql as $$
begin
  reset role;
  perform set_config('request.jwt.claims', json_build_object('role', 'authenticated', 'sub', p)::text, false);
  set role authenticated;
end $$;
grant execute on function pg_temp.as_user(text) to authenticated;
create function pg_temp.server() returns void language plpgsql as $$
begin reset role; perform set_config('request.jwt.claims', '{"role":"service_role"}', false); end $$;
-- من الموبايل (مصدر manual) ومن السيرفر (المصدر بيتحدد في النية)
create function pg_temp.mine(p_kind text, p_cid text, p_payload jsonb) returns jsonb language sql as $$
  select public.zad_commit_my_intent(p_kind, p_cid, p_payload) $$;
grant execute on function pg_temp.mine(text, text, jsonb) to authenticated;
create function pg_temp.srv(p_user text, p_kind text, p_cid text, p_src text, p_payload jsonb) returns jsonb language sql as $$
  select public.zad_commit_intent(jsonb_build_object('user_id', p_user, 'kind', p_kind, 'client_event_id', p_cid, 'source', p_src, 'payload', p_payload)) $$;

-- ═══ الثقة ═══
select pg_temp.check(public.zad_confidence_level('said', null) = 'high' and public.zad_confidence_level('observed', null) = 'medium'
  and public.zad_confidence_level('inferred', null) = 'low' and public.zad_confidence_level(null, null) = 'low'
  and public.zad_confidence_level(null, 0.9) = 'high' and public.zad_confidence_level(null, 0.7) = 'medium' and public.zad_confidence_level(null, 0.3) = 'low', 'confidence levels');

-- ═══ الخصوصية: المجهول = خاص ═══
select pg_temp.as_user('aaaaaaaa-0000-0000-0000-00000000000b');
select pg_temp.check(public.zad_view_notification_items('aaaaaaaa-0000-0000-0000-00000000000a') ->> 'reason' = 'private', 'unknown = private for an adult in the family');
select pg_temp.as_user('aaaaaaaa-0000-0000-0000-00000000000a');
select pg_temp.check((public.zad_view_notification_items() ->> 'ok')::boolean and jsonb_array_length(public.zad_view_notification_items() -> 'life_events') = 3, 'owner sees own');
-- السؤال مرة: ب بس (ج قاصر، د عيلة تانية) ومفيش أي افتراض عن الأدوار
select pg_temp.check(jsonb_array_length(public.zad_notification_sharing_questions() -> 'ask') = 1
  and public.zad_notification_sharing_questions() -> 'ask' -> 0 ->> 'viewer_user_id' = 'aaaaaaaa-0000-0000-0000-00000000000b', 'ask once about the adult, not the minor or outsiders');

-- القرارات: لازم بشري
select pg_temp.server();
select pg_temp.check(pg_temp.srv('aaaaaaaa-0000-0000-0000-00000000000a', 'learned.share_set', 'sh:m', 'model',
  jsonb_build_object('viewer_user_id', 'aaaaaaaa-0000-0000-0000-00000000000b', 'allow', true)) ->> 'reason' = 'needs_human', 'model cannot grant');
select pg_temp.check(pg_temp.srv('aaaaaaaa-0000-0000-0000-00000000000a', 'learned.share_set', 'sh:spoof', 'model',
  jsonb_build_object('viewer_user_id', 'aaaaaaaa-0000-0000-0000-00000000000b', 'allow', true, '_source', 'manual')) ->> 'reason' = 'needs_human', 'spoofed _source ignored');
select pg_temp.as_user('aaaaaaaa-0000-0000-0000-00000000000a');
select pg_temp.check(pg_temp.mine('learned.share_set', 'sh:c', jsonb_build_object('viewer_user_id', 'aaaaaaaa-0000-0000-0000-00000000000c', 'allow', true)) ->> 'reason' = 'viewer_is_minor', 'granting to a minor refused');
select pg_temp.check(pg_temp.mine('learned.share_set', 'sh:d', jsonb_build_object('viewer_user_id', 'aaaaaaaa-0000-0000-0000-00000000000d', 'allow', true)) ->> 'reason' = 'viewer_not_in_family', 'outsider refused');
select pg_temp.check(pg_temp.mine('learned.share_set', 'sh:bad', jsonb_build_object('viewer_user_id', 'aaaaaaaa-0000-0000-0000-00000000000b', 'allow', 'maybe')) ->> 'reason' = 'allow_invalid', 'allow must be boolean');
select pg_temp.check((pg_temp.mine('learned.share_set', 'sh:b', jsonb_build_object('viewer_user_id', 'aaaaaaaa-0000-0000-0000-00000000000b', 'allow', true)) ->> 'ok')::boolean, 'owner grants an adult');
select pg_temp.check(jsonb_array_length(public.zad_notification_sharing_questions() -> 'ask') = 0, 'answered once, never asked again');

select pg_temp.as_user('aaaaaaaa-0000-0000-0000-00000000000b');
select pg_temp.check((public.zad_view_notification_items('aaaaaaaa-0000-0000-0000-00000000000a') ->> 'ok')::boolean
  and jsonb_array_length(public.zad_view_notification_items('aaaaaaaa-0000-0000-0000-00000000000a') -> 'life_events') = 3, 'granted adult sees titles');
select pg_temp.check(public.zad_view_notification_items('aaaaaaaa-0000-0000-0000-00000000000a')::text not like '%SECRET%'
  and public.zad_view_notification_items('aaaaaaaa-0000-0000-0000-00000000000a')::text not like '%http://x%'
  and public.zad_view_notification_items('aaaaaaaa-0000-0000-0000-00000000000a')::text not like '%موعدك الخميس%', 'shared view carries no code, link or raw text');
select pg_temp.check(public.zad_view_notification_items('aaaaaaaa-0000-0000-0000-00000000000b') ->> 'ok' = 'true', 'own view works');
-- الجدول نفسه: RLS ما يفتحش لغير صاحبه
select pg_temp.check((select count(*) from public.zad_notification_sharing) = 0, 'RLS: the grantee cannot read the grant table');
select pg_temp.check(pg_temp.fails($q$insert into public.zad_notification_sharing (user_id, viewer_user_id, allowed) values ('aaaaaaaa-0000-0000-0000-00000000000b', 'aaaaaaaa-0000-0000-0000-00000000000a', true)$q$), 'client cannot write the grant table');

-- القاصر: مفيش مفتاح، وحتى لو صف السماح اتكتب بالغلط مايشوفش
select pg_temp.as_user('aaaaaaaa-0000-0000-0000-00000000000c');
select pg_temp.check(public.zad_view_notification_items('aaaaaaaa-0000-0000-0000-00000000000a') ->> 'reason' = 'private', 'minor never sees');
select pg_temp.server();
insert into public.zad_notification_sharing (user_id, viewer_user_id, allowed) values ('aaaaaaaa-0000-0000-0000-00000000000a', 'aaaaaaaa-0000-0000-0000-00000000000c', true);
select pg_temp.as_user('aaaaaaaa-0000-0000-0000-00000000000c');
select pg_temp.check(public.zad_view_notification_items('aaaaaaaa-0000-0000-0000-00000000000a') ->> 'reason' = 'private', 'minor never sees even with a stray grant row');
select pg_temp.server();
delete from public.zad_notification_sharing where viewer_user_id = 'aaaaaaaa-0000-0000-0000-00000000000c';
-- عيلة تانية: مقفول حتى لو في صف سماح
insert into public.zad_notification_sharing (user_id, viewer_user_id, allowed) values ('aaaaaaaa-0000-0000-0000-00000000000a', 'aaaaaaaa-0000-0000-0000-00000000000d', true);
select pg_temp.as_user('aaaaaaaa-0000-0000-0000-00000000000d');
select pg_temp.check(public.zad_view_notification_items('aaaaaaaa-0000-0000-0000-00000000000a') ->> 'reason' = 'private', 'other family never sees');
select pg_temp.server();
delete from public.zad_notification_sharing where viewer_user_id = 'aaaaaaaa-0000-0000-0000-00000000000d';

-- سحب السماح بيقفل، والتراجع بيرجّع
select pg_temp.as_user('aaaaaaaa-0000-0000-0000-00000000000a');
select pg_temp.check((pg_temp.mine('learned.share_set', 'sh:b2', jsonb_build_object('viewer_user_id', 'aaaaaaaa-0000-0000-0000-00000000000b', 'allow', false)) ->> 'ok')::boolean, 'owner revokes');
select pg_temp.as_user('aaaaaaaa-0000-0000-0000-00000000000b');
select pg_temp.check(public.zad_view_notification_items('aaaaaaaa-0000-0000-0000-00000000000a') ->> 'reason' = 'private', 'revoked = private again');
select pg_temp.as_user('aaaaaaaa-0000-0000-0000-00000000000a');
select pg_temp.check((public.zad_agent_undo() ->> 'ok')::boolean, 'undo the revoke');
select pg_temp.as_user('aaaaaaaa-0000-0000-0000-00000000000b');
select pg_temp.check((public.zad_view_notification_items('aaaaaaaa-0000-0000-0000-00000000000a') ->> 'ok')::boolean, 'undo of the revoke re-opens it');
select pg_temp.as_user('aaaaaaaa-0000-0000-0000-00000000000a');

-- ═══ انسَ ده ═══
select pg_temp.server();
select pg_temp.check(pg_temp.srv('aaaaaaaa-0000-0000-0000-00000000000a', 'learned.forget', 'fg:m', 'model', jsonb_build_object('ingest_event_id', 'cccccccc-0000-0000-0000-000000000001')) ->> 'reason' = 'needs_human', 'model cannot forget');
select pg_temp.as_user('aaaaaaaa-0000-0000-0000-00000000000a');
select pg_temp.check(pg_temp.mine('learned.forget', 'fg:0', '{}') ->> 'reason' = 'forget_scope_missing', 'forget needs a scope');
select pg_temp.check(pg_temp.mine('learned.forget', 'fg:bad', '{"ingest_event_id":"nope"}') ->> 'reason' = 'forget_scope_missing', 'bad id refused');
-- مش بتاعي: ما يمسحش ويقول مفيش حاجة
select pg_temp.as_user('aaaaaaaa-0000-0000-0000-00000000000b');
select pg_temp.check(pg_temp.mine('learned.forget', 'fg:other', '{"ingest_event_id":"cccccccc-0000-0000-0000-000000000001"}') ->> 'reason' = 'nothing_to_forget', 'cannot forget someone else notification');
select pg_temp.as_user('aaaaaaaa-0000-0000-0000-00000000000a');
select pg_temp.check((pg_temp.mine('learned.forget', 'fg:1', '{"ingest_event_id":"cccccccc-0000-0000-0000-000000000001"}') ->> 'ok')::boolean, 'forget one notification');
reset role;
select pg_temp.check((select count(*) = 0 from public.zad_life_events where title = 'دكتور الخميس'), 'its life event is gone');
select pg_temp.check((select count(*) = 2 from public.zad_life_events), 'the other life events stay');
select pg_temp.check((select count(*) = 0 from public.zad_transaction_proposals where status = 'awaiting_confirmation'), 'unconfirmed proposal gone');
select pg_temp.check((select count(*) = 1 from public.zad_transaction_proposals where status = 'posted') and (select count(*) = 1 from public.zad_transactions), 'the money the customer confirmed stays');
select pg_temp.check((select body = '' and title is null and fuzzy_tokens is null and dedupe_hash = 'h1' from public.zad_notification_ingest_events where id = 'cccccccc-0000-0000-0000-000000000001'), 'raw text scrubbed, dedupe hash kept');
select pg_temp.check((select body = 'نص تاني' from public.zad_notification_ingest_events where id = 'cccccccc-0000-0000-0000-000000000002'), 'other notification untouched');
select pg_temp.check((select (payload -> 'forgotten' ->> 'life_events')::int = 1 and payload::text not like '%موعدك%' from public.zad_events where client_event_id = 'fg:1'), 'event keeps counts only');
-- المرسل كله
select pg_temp.as_user('aaaaaaaa-0000-0000-0000-00000000000a');
select pg_temp.check((pg_temp.mine('learned.forget', 'fg:2', '{"package_name":"com.shop"}') ->> 'ok')::boolean, 'forget a whole sender');
reset role;
select pg_temp.check((select count(*) = 0 from public.zad_notification_offers) and (select count(*) = 1 from public.zad_life_events), 'sender derived rows gone');
select pg_temp.as_user('aaaaaaaa-0000-0000-0000-00000000000a');
select pg_temp.check(pg_temp.mine('learned.forget', 'fg:3', '{"package_name":"com.nobody"}') ->> 'reason' = 'nothing_to_forget', 'unknown sender: nothing to forget');

-- ═══ الفلوس: معلّقة لحد الضغطة ═══
select pg_temp.server();
select pg_temp.check(pg_temp.srv('aaaaaaaa-0000-0000-0000-00000000000a', 'learned.propose', 'lp:x', 'model', jsonb_build_object('intent_kind', 'inventory.added', 'intent_payload', '{}'::jsonb, 'summary', 'لبن')) ->> 'reason' = 'not_money_kind', 'only money kinds are proposed here');
select pg_temp.check(pg_temp.srv('aaaaaaaa-0000-0000-0000-00000000000a', 'learned.propose', 'lp:y', 'model', jsonb_build_object('intent_kind', 'money.logged', 'intent_payload', '{"amount":120}'::jsonb, 'summary', 'x', 'confidence', 3)) ->> 'reason' in ('summary_invalid', 'bad_confidence'), 'bad shape refused');
create temp table prop as select pg_temp.srv('aaaaaaaa-0000-0000-0000-00000000000a', 'learned.propose', 'lp:1', 'model',
  jsonb_build_object('intent_kind', 'money.logged', 'intent_payload', '{"amount":120,"title":"تابي"}'::jsonb, 'summary', 'قسط تابي ١٢٠', 'confidence', 0.7, 'source_ref', 'cccccccc-0000-0000-0000-000000000003')) as r;
select pg_temp.check((select (r ->> 'ok')::boolean from prop), 'money proposal accepted');
select pg_temp.check((select count(*) = 1 from public.zad_transactions), 'proposal wrote NO money (only the earlier fixture row)');
select pg_temp.check((select count(*) = 1 and max(status) = 'pending' from public.zad_learned_pending), 'proposal is pending');
select pg_temp.check((select r -> 'payload' ->> 'confidence_level' = 'medium' from prop), 'confidence visible');
create function pg_temp.pid() returns text language sql as $$ select id::text from public.zad_learned_pending limit 1 $$;
-- لا النموذج ولا البنك ولا الـcron يأكّدوا
select pg_temp.check(pg_temp.srv('aaaaaaaa-0000-0000-0000-00000000000a', 'learned.confirm', 'lc:m', 'model', jsonb_build_object('pending_id', pg_temp.pid())) ->> 'reason' = 'needs_human', 'model cannot confirm');
select pg_temp.check(pg_temp.srv('aaaaaaaa-0000-0000-0000-00000000000a', 'learned.confirm', 'lc:b', 'bank', jsonb_build_object('pending_id', pg_temp.pid())) ->> 'reason' = 'needs_human', 'bank cannot confirm');
select pg_temp.check(pg_temp.srv('aaaaaaaa-0000-0000-0000-00000000000a', 'learned.confirm', 'lc:c', 'cron', jsonb_build_object('pending_id', pg_temp.pid())) ->> 'reason' = 'needs_human', 'cron cannot confirm');
select pg_temp.check((select count(*) = 1 from public.zad_transactions), 'still no money written');
-- المعلّق ظاهر في «اتعلّمت إيه» بثقته
select pg_temp.as_user('aaaaaaaa-0000-0000-0000-00000000000a');
select pg_temp.check(jsonb_array_length(public.zad_what_i_learned() -> 'pending') = 1
  and public.zad_what_i_learned() -> 'pending' -> 0 ->> 'confidence_level' = 'medium'
  and (public.zad_what_i_learned() -> 'pending' -> 0 ->> 'needs_confirmation')::boolean, 'pending shows with confidence and needs_confirmation');
-- واحد تاني مايأكدش بتاعي
select pg_temp.as_user('aaaaaaaa-0000-0000-0000-00000000000b');
select pg_temp.check(pg_temp.mine('learned.confirm', 'lc:o', jsonb_build_object('pending_id', pg_temp.pid())) ->> 'reason' = 'pending_not_found', 'others cannot confirm mine');
-- الضغطة
select pg_temp.as_user('aaaaaaaa-0000-0000-0000-00000000000a');
select pg_temp.check(pg_temp.mine('learned.confirm', 'lc:bad', '{"pending_id":"zz"}') ->> 'reason' = 'pending_not_found', 'bad pending id');
select pg_temp.check((pg_temp.mine('learned.confirm', 'lc:1', jsonb_build_object('pending_id', pg_temp.pid())) ->> 'ok')::boolean, 'human confirms');
reset role;
select pg_temp.check((select count(*) = 2 and bool_or(amount = 120 and title = 'تابي') from public.zad_transactions), 'money written only after the tap');
select pg_temp.check((select status = 'confirmed' and decided_at is not null from public.zad_learned_pending), 'pending is confirmed');
select pg_temp.check((select count(*) = 1 from public.zad_events where kind = 'money.logged' and client_event_id like 'learned:%' and source = 'manual'), 'executed through the door, on the ledger');
select pg_temp.as_user('aaaaaaaa-0000-0000-0000-00000000000a');
select pg_temp.check(pg_temp.mine('learned.confirm', 'lc:2', jsonb_build_object('pending_id', pg_temp.pid())) ->> 'reason' = 'already_decided', 'cannot confirm twice');
select pg_temp.check(pg_temp.mine('learned.reject', 'lr:2', jsonb_build_object('pending_id', pg_temp.pid())) ->> 'reason' = 'already_decided', 'cannot reject a confirmed one');
-- السجل + التراجع على الصف المالي
select pg_temp.check(jsonb_array_length(public.zad_what_i_learned() -> 'pending') = 0, 'nothing pending now');
select pg_temp.check((select x ->> 'tool' = 'learned_confirmed' and (x ->> 'undoable')::boolean and x ->> 'confidence_level' = 'medium'
  from jsonb_array_elements(public.zad_what_i_learned() -> 'log') x where x ->> 'tool' = 'learned_confirmed'), 'log lists the confirmation, undoable, with confidence');
select pg_temp.check((select (public.zad_agent_undo((x ->> 'action_id')::uuid) ->> 'ok')::boolean
  from jsonb_array_elements(public.zad_what_i_learned() -> 'log') x where x ->> 'tool' = 'learned_confirmed'), 'undo the confirmed money item');
reset role;
select pg_temp.check((select count(*) = 1 from public.zad_transactions where amount = 120) = false, 'the money row is gone after undo');
-- الرفض
select pg_temp.server();
select pg_temp.srv('aaaaaaaa-0000-0000-0000-00000000000a', 'learned.propose', 'lp:2', 'bank', jsonb_build_object('intent_kind', 'money.logged', 'intent_payload', '{"amount":9}'::jsonb, 'summary', 'عملية ٩'));
select pg_temp.as_user('aaaaaaaa-0000-0000-0000-00000000000a');
select pg_temp.check((pg_temp.mine('learned.reject', 'lr:1', jsonb_build_object('pending_id', (select id::text from public.zad_learned_pending where status = 'pending'))) ->> 'ok')::boolean, 'reject');
reset role;
select pg_temp.check((select count(*) = 0 from public.zad_transactions where amount = 9), 'rejected money never written');
select pg_temp.check((public.zad_what_i_learned() -> 'pending') = '[]'::jsonb, 'rejected is not pending');
-- أنوّي مرفوضة من الباب: النية الأصلية لو اترفضت ما بتتأكدش (المعلّق بيفضل)
select pg_temp.server();
select pg_temp.srv('aaaaaaaa-0000-0000-0000-00000000000a', 'learned.propose', 'lp:3', 'model', jsonb_build_object('intent_kind', 'money.logged', 'intent_payload', '{}'::jsonb, 'summary', 'من غير مبلغ'));
select pg_temp.as_user('aaaaaaaa-0000-0000-0000-00000000000a');
select pg_temp.check(pg_temp.mine('learned.confirm', 'lc:3', jsonb_build_object('pending_id', (select id::text from public.zad_learned_pending where status = 'pending'))) ->> 'reason' = 'intent_refused', 'refused inner intent surfaces');
select pg_temp.check((select count(*) = 1 from public.zad_learned_pending where status = 'pending'), 'refused confirm leaves it pending');
-- المعلّق ما يتفتحش لحد تاني
select pg_temp.as_user('aaaaaaaa-0000-0000-0000-00000000000b');
select pg_temp.check((select count(*) = 0 from public.zad_learned_pending), 'RLS: pending is the owner only');
select pg_temp.check(pg_temp.fails($q$insert into public.zad_learned_pending (user_id, intent_kind, intent_payload, summary) values ('aaaaaaaa-0000-0000-0000-00000000000b', 'money.logged', '{}', 'xx')$q$), 'client cannot write pending');
-- نسيان معلّق بالـid
select pg_temp.as_user('aaaaaaaa-0000-0000-0000-00000000000a');
select pg_temp.check((pg_temp.mine('learned.forget', 'fg:p', jsonb_build_object('pending_id', (select id::text from public.zad_learned_pending where status = 'pending'))) ->> 'ok')::boolean, 'forget a pending item');
select pg_temp.check((select count(*) = 0 from public.zad_learned_pending where status = 'pending'), 'pending item deleted');

-- ═══ السمات: السجل والتراجع ═══
select pg_temp.server();
create function pg_temp.tr(p_cid text, p_kind text, p_src text, p_extra jsonb default '{}') returns jsonb language sql as $$
  select public.zad_commit_intent(jsonb_build_object('user_id', 'aaaaaaaa-0000-0000-0000-00000000000a', 'kind', p_kind, 'client_event_id', p_cid, 'source', 'model',
    'payload', jsonb_build_object('member_id', public.zad_self_member('aaaaaaaa-0000-0000-0000-00000000000a'), 'trait', 'travelling') || case when p_kind = 'trait.set' then jsonb_build_object('source', p_src) else '{}'::jsonb end || p_extra)) $$;
select pg_temp.check((pg_temp.tr('tr:1', 'trait.set', 'inferred') ->> 'ok')::boolean, 'trait set');
select pg_temp.check((select count(*) = 1 from public.agent_actions where tool_name = 'trait_set' and target_table = 'zad_household_traits' and input ->> 'source' = 'inferred'), 'trait_set logged');
-- تجديد جديد (أقل من يوم) مايتسجّلش
select pg_temp.check((pg_temp.tr('tr:2', 'trait.set', 'observed') -> 'payload' ->> 'reinforced')::boolean, 'fresh reinforce works');
select pg_temp.check((select count(*) = 0 from public.agent_actions where tool_name = 'trait_reinforced'), 'fresh reinforcement is not logged (noise)');
-- تجديد بعد ٣٠ يوم يتسجّل ويتراجع
update public.zad_household_traits set last_seen_at = now() - interval '30 days';
select pg_temp.check((pg_temp.tr('tr:3', 'trait.set', 'inferred') -> 'payload' ->> 'reinforced')::boolean, 'old reinforce works');
select pg_temp.check((select count(*) = 1 from public.agent_actions where tool_name = 'trait_reinforced'), 'old reinforcement logged');
select pg_temp.as_user('aaaaaaaa-0000-0000-0000-00000000000a');
select pg_temp.check((public.zad_agent_undo() ->> 'ok')::boolean, 'undo reinforcement');
reset role;
select pg_temp.check((select last_seen_at < now() - interval '29 days' and source = 'observed' from public.zad_household_traits), 'last_seen_at restored (source change from tr:2 stays)');
-- إنهاء السمة
select pg_temp.server();
select pg_temp.check((pg_temp.tr('tr:4', 'trait.end', null) ->> 'ok')::boolean, 'trait end');
select pg_temp.check((select ends_on is not null from public.zad_household_traits), 'trait closed');
select pg_temp.as_user('aaaaaaaa-0000-0000-0000-00000000000a');
select pg_temp.check((select (x ->> 'confidence_level') = 'medium' from jsonb_array_elements(public.zad_what_i_learned() -> 'log') x where x ->> 'tool' = 'trait_end'), 'trait_end shows the trait source as confidence');
select pg_temp.check((public.zad_agent_undo() ->> 'ok')::boolean, 'undo the end');
reset role;
select pg_temp.check((select ends_on is null from public.zad_household_traits), 'trait reopened by undo');
-- إنهاء ثم فتح جديد: تراجع الإنهاء القديم مرفوض (مايبقاش اتنين مفتوحين)
select pg_temp.server();
select pg_temp.tr('tr:5', 'trait.end', null);
select pg_temp.tr('tr:6', 'trait.set', 'said');
create temp table old_end as select id from public.agent_actions where tool_name = 'trait_end' and status = 'applied' order by seq desc limit 1;
grant select on old_end to authenticated;
select pg_temp.as_user('aaaaaaaa-0000-0000-0000-00000000000a');
select pg_temp.check(public.zad_agent_undo((select id from old_end)) ->> 'error' = 'trait_reopened', 'undo of an end is refused when the trait was reopened');
reset role;
select pg_temp.check((select count(*) = 1 from public.zad_household_traits where ends_on is null), 'still exactly one open');
select pg_temp.as_user('aaaaaaaa-0000-0000-0000-00000000000a');
-- تراجع فتح جديد = مسح الصف
select pg_temp.check((public.zad_agent_undo() ->> 'ok')::boolean, 'undo the new set deletes the row');
reset role;
select pg_temp.check((select count(*) = 0 from public.zad_household_traits where ends_on is null), 'new trait row removed');
select pg_temp.as_user('aaaaaaaa-0000-0000-0000-00000000000b');
select pg_temp.check(jsonb_array_length(public.zad_what_i_learned() -> 'log') = 0, 'log is per user');
reset role;
