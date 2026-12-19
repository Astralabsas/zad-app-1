-- 9.5 توزيع مهام الغايب مؤقتاً: التطبيق كله أو ولا حاجة، الرفض، الرجوع في ميعاده، وعدم الرجوع لو اتغيّر الحال، والرجوع بدري، والصلاحيات.
-- بعد المايجريشن. بابا (admin a1)، سارة (member b1)، حمزة (child c1)، عمو (member e1). غريب (d1) في عيلة تانية.
\set ON_ERROR_STOP on

create function pg_temp.eq(a anyelement, b anyelement, m text) returns void language plpgsql as $$
begin if a is distinct from b then raise exception '%: got % want %', m, a, b; end if; end $$;

insert into public.family_chores (id, family_id, assigned_to, title, is_completed, reward_amount) values
  ('c2000000-0000-0000-0000-000000000001', 'f0000000-0000-0000-0000-00000000000f', 'a0000000-0000-0000-0000-0000000000a1', 'غسيل المواعين', false, 0),
  ('c2000000-0000-0000-0000-000000000002', 'f0000000-0000-0000-0000-00000000000f', 'a0000000-0000-0000-0000-0000000000a1', 'كنس الصالة', false, 0),
  ('c2000000-0000-0000-0000-000000000003', 'f0000000-0000-0000-0000-00000000000f', 'a0000000-0000-0000-0000-0000000000a1', 'خلصت', true, 0),
  ('c2000000-0000-0000-0000-000000000004', 'f0000000-0000-0000-0000-00000000000f', 'a0000000-0000-0000-0000-0000000000a1', 'مهمة بمكافأة', false, 5),
  ('c2000000-0000-0000-0000-000000000005', 'f0000000-0000-0000-0000-00000000000f', 'b0000000-0000-0000-0000-0000000000b1', 'مهمة سارة', false, 0),
  ('c2000000-0000-0000-0000-000000000006', 'f0000000-0000-0000-0000-0000000000a0', 'd0000000-0000-0000-0000-0000000000d1', 'مهمة غريب', false, 0);

do $$
declare
  dad uuid := '00000000-0000-0000-0000-0000000000a1'; sara uuid := '00000000-0000-0000-0000-0000000000b1';
  m_dad uuid := 'a0000000-0000-0000-0000-0000000000a1'; m_sara uuid := 'b0000000-0000-0000-0000-0000000000b1';
  m_kid uuid := 'c0000000-0000-0000-0000-0000000000c1'; m_uncle uuid := 'e0000000-0000-0000-0000-0000000000e1';
  m_out uuid := 'd0000000-0000-0000-0000-0000000000d1';
  k1 text := 'c2000000-0000-0000-0000-000000000001'; k2 text := 'c2000000-0000-0000-0000-000000000002';
  k3 text := 'c2000000-0000-0000-0000-000000000003'; k4 text := 'c2000000-0000-0000-0000-000000000004';
  k5 text := 'c2000000-0000-0000-0000-000000000005'; k6 text := 'c2000000-0000-0000-0000-000000000006';
  until timestamptz := now() + interval '7 days';
  r jsonb; big jsonb;
begin
  -- الصلاحيات: العميل مالوش باب، والخدمة بس بتنادي apply وend.
  perform pg_temp.eq(has_function_privilege('authenticated', 'public.zad_away_cover_apply(uuid,uuid,timestamptz,jsonb)', 'execute'), false, 'auth apply');
  perform pg_temp.eq(has_function_privilege('anon', 'public.zad_away_cover_end(uuid,uuid)', 'execute'), false, 'anon end');
  perform pg_temp.eq(has_function_privilege('authenticated', 'public.zad_away_cover_return()', 'execute'), false, 'auth return');
  perform pg_temp.eq(has_function_privilege('authenticated', 'public.zad_away_cover_release(uuid,boolean)', 'execute'), false, 'auth release');
  perform pg_temp.eq(has_function_privilege('service_role', 'public.zad_away_cover_apply(uuid,uuid,timestamptz,jsonb)', 'execute'), true, 'svc apply');
  perform pg_temp.eq(has_function_privilege('service_role', 'public.zad_away_cover_end(uuid,uuid)', 'execute'), true, 'svc end');
  perform pg_temp.eq(has_table_privilege('authenticated', 'public.zad_away_cover', 'select'), false, 'table select');
  perform pg_temp.eq((select relrowsecurity from pg_class where oid = 'public.zad_away_cover'::regclass), true, 'rls');

  -- رفض: مش في عيلة، فرد من عيلة تانية، فرد مش أدمن بيغطي لغيره، مهمة بمكافأة لغير الأدمن.
  r := public.zad_away_cover_apply('99999999-9999-9999-9999-999999999999', m_dad, until, jsonb_build_array(jsonb_build_object('chore_id', k1, 'to_member', m_sara)));
  perform pg_temp.eq(r ->> 'reason', 'not_in_family', 'stranger');
  r := public.zad_away_cover_apply(dad, m_out, until, jsonb_build_array(jsonb_build_object('chore_id', k1, 'to_member', m_sara)));
  perform pg_temp.eq(r ->> 'reason', 'not_in_family', 'foreign member');
  r := public.zad_away_cover_apply(sara, m_dad, until, jsonb_build_array(jsonb_build_object('chore_id', k1, 'to_member', m_sara)));
  perform pg_temp.eq(r ->> 'reason', 'not_allowed', 'member covering another');
  -- التواريخ.
  r := public.zad_away_cover_apply(dad, m_dad, now() - interval '1 hour', jsonb_build_array(jsonb_build_object('chore_id', k1, 'to_member', m_sara)));
  perform pg_temp.eq(r ->> 'reason', 'bad_until', 'past');
  r := public.zad_away_cover_apply(dad, m_dad, now() + interval '61 days', jsonb_build_array(jsonb_build_object('chore_id', k1, 'to_member', m_sara)));
  perform pg_temp.eq(r ->> 'reason', 'bad_until', 'too far');
  r := public.zad_away_cover_apply(dad, m_dad, null, jsonb_build_array(jsonb_build_object('chore_id', k1, 'to_member', m_sara)));
  perform pg_temp.eq(r ->> 'reason', 'bad_until', 'null until');
  -- التحويلات.
  r := public.zad_away_cover_apply(dad, m_dad, until, '[]');
  perform pg_temp.eq(r ->> 'reason', 'bad_moves', 'empty');
  select jsonb_agg(jsonb_build_object('chore_id', k1, 'to_member', m_sara)) into big from generate_series(1, 51);
  r := public.zad_away_cover_apply(dad, m_dad, until, big);
  perform pg_temp.eq(r ->> 'reason', 'bad_moves', 'over 50');
  r := public.zad_away_cover_apply(dad, m_dad, until, jsonb_build_array(jsonb_build_object('chore_id', k1, 'to_member', m_sara), jsonb_build_object('chore_id', k1, 'to_member', m_uncle)));
  perform pg_temp.eq(r ->> 'reason', 'bad_moves', 'duplicate');
  r := public.zad_away_cover_apply(dad, m_dad, until, jsonb_build_array(jsonb_build_object('chore_id', 'x', 'to_member', m_sara)));
  perform pg_temp.eq(r ->> 'reason', 'bad_moves', 'bad uuid');
  -- قديم: مهمة خلصت، من عيلة تانية، مش على الفرد، هدف برا العيلة، هدف = الفرد. السطر الأول سليم: ولا حاجة تتغير.
  r := public.zad_away_cover_apply(dad, m_dad, until, jsonb_build_array(jsonb_build_object('chore_id', k1, 'to_member', m_sara), jsonb_build_object('chore_id', k3, 'to_member', m_sara)));
  perform pg_temp.eq(r ->> 'reason', 'stale', 'completed');
  r := public.zad_away_cover_apply(dad, m_dad, until, jsonb_build_array(jsonb_build_object('chore_id', k6, 'to_member', m_sara)));
  perform pg_temp.eq(r ->> 'reason', 'stale', 'other family');
  r := public.zad_away_cover_apply(dad, m_dad, until, jsonb_build_array(jsonb_build_object('chore_id', k5, 'to_member', m_uncle)));
  perform pg_temp.eq(r ->> 'reason', 'stale', 'not assigned to member');
  r := public.zad_away_cover_apply(dad, m_dad, until, jsonb_build_array(jsonb_build_object('chore_id', k1, 'to_member', m_out)));
  perform pg_temp.eq(r ->> 'reason', 'stale', 'target outside family');
  r := public.zad_away_cover_apply(dad, m_dad, until, jsonb_build_array(jsonb_build_object('chore_id', k1, 'to_member', m_dad)));
  perform pg_temp.eq(r ->> 'reason', 'stale', 'target is member');
  perform pg_temp.eq((select count(*) from public.zad_away_cover)::int, 0, 'refusals left rows');
  perform pg_temp.eq((select count(*) from public.app_notifications)::int, 0, 'refusals notified');
  perform pg_temp.eq((select assigned_to from public.family_chores where id = k1::uuid), m_dad, 'refusal moved a chore');

  -- التطبيق: بابا (أدمن) بيغطي لنفسه، ومعاه مهمة بمكافأة.
  r := public.zad_away_cover_apply(dad, m_dad, until, jsonb_build_array(
    jsonb_build_object('chore_id', k1, 'to_member', m_sara), jsonb_build_object('chore_id', k2, 'to_member', m_sara),
    jsonb_build_object('chore_id', k4, 'to_member', m_uncle)));
  perform pg_temp.eq((r ->> 'ok')::boolean, true, 'apply ok');
  perform pg_temp.eq((r ->> 'moved')::int, 3, 'moved');
  perform pg_temp.eq((select assigned_to from public.family_chores where id = k2::uuid), m_sara, 'k2 moved');
  perform pg_temp.eq((select assigned_to from public.family_chores where id = k4::uuid), m_uncle, 'k4 moved');
  perform pg_temp.eq((select count(*) from public.zad_away_cover where from_member = m_dad)::int, 3, 'rows');
  perform pg_temp.eq((select count(*) from public.app_notifications where bot_push)::int, 2, 'one notification per helper');
  perform pg_temp.eq((select count(*) from public.app_notifications where user_id = sara and message like '2 مهمة لحد %' and message like '%' || to_char(until at time zone 'UTC', 'YYYY-MM-DD') || '%')::int, 1, 'sara message');
  perform pg_temp.eq((select count(*) from public.app_notifications where user_id = dad)::int, 0, 'dad not notified');

  -- فرد مش أدمن بيغطي لنفسه: ماشي؛ ومهمة بمكافأة لا.
  r := public.zad_away_cover_apply(sara, m_sara, until, jsonb_build_array(jsonb_build_object('chore_id', k5, 'to_member', m_uncle)));
  perform pg_temp.eq((r ->> 'ok')::boolean, true, 'member covers self');

  -- الرجوع: اللي ميعادها جه بس.
  update public.zad_away_cover set returns_at = now() - interval '1 minute' where chore_id in (k1::uuid, k5::uuid);
  perform pg_temp.eq(public.zad_away_cover_return(), 2, 'returned count');
  perform pg_temp.eq((select assigned_to from public.family_chores where id = k1::uuid), m_dad, 'k1 back');
  perform pg_temp.eq((select assigned_to from public.family_chores where id = k5::uuid), m_sara, 'k5 back');
  perform pg_temp.eq((select assigned_to from public.family_chores where id = k2::uuid), m_sara, 'k2 stays until due');
  perform pg_temp.eq((select count(*) from public.zad_away_cover)::int, 2, 'rows left');
  perform pg_temp.eq(public.zad_away_cover_return(), 0, 'idempotent');

  -- مش بترجع لو خلصت أو اتحوّلت لحد تاني في النص؛ والصف بيتمسح في الحالتين.
  update public.family_chores set is_completed = true where id = k2::uuid;
  update public.family_chores set assigned_to = m_kid where id = k4::uuid;
  update public.zad_away_cover set returns_at = now() - interval '1 minute';
  perform pg_temp.eq(public.zad_away_cover_return(), 0, 'nothing returns');
  perform pg_temp.eq((select assigned_to from public.family_chores where id = k2::uuid), m_sara, 'completed stays');
  perform pg_temp.eq((select assigned_to from public.family_chores where id = k4::uuid), m_kid, 'reassigned stays');
  perform pg_temp.eq((select count(*) from public.zad_away_cover)::int, 0, 'rows deleted anyway');

  -- البديل نفسه غاب مدة أطول: المهمة ترجع لصاحبها الأول في ميعاده هو.
  update public.family_chores set is_completed = false, assigned_to = m_dad where id = k1::uuid;
  r := public.zad_away_cover_apply(dad, m_dad, now() + interval '2 days', jsonb_build_array(jsonb_build_object('chore_id', k1, 'to_member', m_sara)));
  r := public.zad_away_cover_apply(sara, m_sara, now() + interval '20 days', jsonb_build_array(jsonb_build_object('chore_id', k1, 'to_member', m_uncle)));
  perform pg_temp.eq((r ->> 'ok')::boolean, true, 'helper away too');
  perform pg_temp.eq((select from_member = m_dad and to_member = m_uncle and returns_at < now() + interval '3 days' from public.zad_away_cover where chore_id = k1::uuid), true, 'chain keeps first owner and date');
  update public.zad_away_cover set returns_at = now() - interval '1 minute';
  perform pg_temp.eq(public.zad_away_cover_return(), 1, 'chain returns');
  perform pg_temp.eq((select assigned_to from public.family_chores where id = k1::uuid), m_dad, 'chain back to first owner');

  -- الرجوع بدري: مش أدمن ومش نفسه ⇒ لا؛ الأدمن ونفسه ⇒ ماشي.
  update public.family_chores set is_completed = false, assigned_to = m_dad where id in (k1::uuid, k2::uuid);
  r := public.zad_away_cover_apply(dad, m_dad, until, jsonb_build_array(jsonb_build_object('chore_id', k1, 'to_member', m_sara), jsonb_build_object('chore_id', k2, 'to_member', m_uncle)));
  perform pg_temp.eq((r ->> 'ok')::boolean, true, 're-apply');
  r := public.zad_away_cover_end(sara, m_dad);
  perform pg_temp.eq(r ->> 'reason', 'not_allowed', 'member ends another');
  r := public.zad_away_cover_end(dad, m_dad);
  perform pg_temp.eq((r ->> 'returned')::int, 2, 'early end');
  perform pg_temp.eq((select assigned_to from public.family_chores where id = k2::uuid), m_dad, 'k2 back early');
  perform pg_temp.eq((select count(*) from public.zad_away_cover)::int, 0, 'end deletes rows');
  r := public.zad_away_cover_end(dad, m_out);
  perform pg_temp.eq(r ->> 'reason', 'not_in_family', 'end foreign');

  -- صاحب المهمة خرج من العيلة: المهمة ماترجعلوش والصف يتمسح.
  r := public.zad_away_cover_apply(dad, m_dad, until, jsonb_build_array(jsonb_build_object('chore_id', k1, 'to_member', m_sara)));
  delete from public.family_members where id = m_dad;
  update public.zad_away_cover set returns_at = now() - interval '1 minute';
  perform pg_temp.eq(public.zad_away_cover_return(), 0, 'owner left');
  perform pg_temp.eq((select assigned_to from public.family_chores where id = k1::uuid), m_sara, 'stays with helper');
  perform pg_temp.eq((select count(*) from public.zad_away_cover)::int, 0, 'owner left rows');
end $$;
