-- 9.1 دورة قرار مجلس العيلة: النصاب، الأوزان، ميزان العدل، الخصوصية، والكتابة المباشرة مقفولة.
create function pg_temp.be(p uuid) returns void language plpgsql as $$
begin perform set_config('request.jwt.claims', jsonb_build_object('sub', p, 'role', 'authenticated')::text, false); end $$;
create function pg_temp.eq(a anyelement, b anyelement, m text) returns void language plpgsql as $$
begin if a is distinct from b then raise exception '%: got % want %', m, a, b; end if; end $$;

insert into auth.users (id) select ('00000000-0000-4000-8000-00000000000' || n)::uuid from generate_series(1, 5) n;
insert into public.family_groups (id) select ('aaaaaaaa-0000-4000-8000-00000000000' || n)::uuid from generate_series(1, 3) n;
insert into public.family_members (family_id, user_id, role, member_kind) values
  ('aaaaaaaa-0000-4000-8000-000000000001', '00000000-0000-4000-8000-000000000001', 'admin', 'adult'),
  ('aaaaaaaa-0000-4000-8000-000000000001', '00000000-0000-4000-8000-000000000002', 'member', 'adult'),
  ('aaaaaaaa-0000-4000-8000-000000000001', '00000000-0000-4000-8000-000000000003', 'child', 'child'),
  ('aaaaaaaa-0000-4000-8000-000000000002', '00000000-0000-4000-8000-000000000004', 'admin', 'adult'),
  ('aaaaaaaa-0000-4000-8000-000000000003', '00000000-0000-4000-8000-000000000005', 'admin', 'adult');

do $$
declare
  dad uuid := '00000000-0000-4000-8000-000000000001'; mom uuid := '00000000-0000-4000-8000-000000000002';
  kid uuid := '00000000-0000-4000-8000-000000000003'; out uuid := '00000000-0000-4000-8000-000000000004';
  solo uuid := '00000000-0000-4000-8000-000000000005';
  s uuid; s2 uuid; r jsonb;
begin
  perform pg_temp.be(kid);
  perform pg_temp.eq(public.zad_council_open('قسط', 'money', '["أ","ب"]') ->> 'reason', 'minor_not_allowed', 'kid opens money');
  perform pg_temp.be(dad);
  perform pg_temp.eq(public.zad_council_open('قسط', 'money', '["أ"," أ "]') ->> 'reason', 'bad_options', 'duplicate options');
  r := public.zad_council_open('تجديد المطبخ', 'money', '["تقسيط","ادخار"]');
  s := (r ->> 'session_id')::uuid;
  perform pg_temp.eq((select count(*)::int from app_notifications where message = 'تجديد المطبخ'), 2, 'others are told');

  -- من غير أصوات أو بصوت بالغ واحد: مفيش قرار.
  perform pg_temp.eq(public.zad_council_resolve(s) ->> 'reason', 'need_votes', 'no votes');
  perform public.zad_council_vote(s, 'تقسيط', 1);
  perform pg_temp.be(kid);
  perform pg_temp.eq(public.zad_council_vote(s, 'تقسيط', -1, true) ->> 'reason', 'minor_veto', 'kid veto on money');
  perform public.zad_council_vote(s, 'تقسيط', -1);
  perform pg_temp.eq(public.zad_council_resolve(s) ->> 'reason', 'not_allowed', 'kid resolves money');
  perform pg_temp.be(dad);
  perform pg_temp.eq(public.zad_council_resolve(s) ->> 'reason', 'need_votes', 'a kid is not the second adult');
  perform pg_temp.be(out);
  perform pg_temp.eq(public.zad_council_vote(s, 'تقسيط', 1) ->> 'reason', 'not_found', 'other family votes');
  perform pg_temp.eq(public.zad_council_resolve(s) ->> 'reason', 'not_found', 'other family resolves');
  perform pg_temp.eq(jsonb_array_length(public.zad_council_state() -> 'sessions'), 0, 'other family sees nothing');
  perform pg_temp.be(mom);
  perform pg_temp.eq(public.zad_council_vote(s, 'تقسيط', 1.5) ->> 'reason', 'bad_score', 'score range');
  perform public.zad_council_vote(s, 'ادخار', 0.5);
  perform pg_temp.eq(public.zad_council_resolve(s) ->> 'reason', 'not_allowed', 'plain member resolves');
  perform pg_temp.be(dad);
  perform pg_temp.eq(public.zad_council_resolve(s) ->> 'option', 'تقسيط', 'money verdict');
  -- 2*1 + 0.5*-1
  perform pg_temp.eq((select (verdict ->> 'total')::numeric from zad_family_council_sessions where id = s), 1.5, 'weights');
  perform pg_temp.eq(public.zad_council_resolve(s) ->> 'already', 'true', 'resolve twice');
  perform pg_temp.eq(public.zad_council_vote(s, 'ادخار', 1) ->> 'reason', 'closed', 'late vote');

  -- الخصوصية: الأب مايشوفش مين اعترض، والطفل يشوف إنه اتنازل.
  perform pg_temp.eq(public.zad_council_state()::text like '%' || kid || '%', false, 'state leaks a voter');
  perform pg_temp.eq(public.zad_council_state() -> 'sessions' -> 0 ->> 'i_gave_way', 'false', 'dad did not give way');
  perform pg_temp.be(kid);
  perform pg_temp.eq(public.zad_council_state() -> 'sessions' -> 0 ->> 'i_gave_way', 'true', 'kid gave way');

  -- تعادل، وكلهم رافضين، وفيتو على الكل: مفيش قرار.
  perform pg_temp.be(mom);
  s := (public.zad_council_open('الغدا', 'general', '["سمك","فراخ"]') ->> 'session_id')::uuid;
  perform public.zad_council_vote(s, 'سمك', 0.5); perform public.zad_council_vote(s, 'فراخ', 0.5);
  perform pg_temp.be(kid);
  perform public.zad_council_vote(s, 'سمك', 0.5); perform public.zad_council_vote(s, 'فراخ', 0.5);
  perform pg_temp.be(mom);
  perform pg_temp.eq(public.zad_council_resolve(s) ->> 'reason', 'tie', 'tie');
  perform public.zad_council_vote(s, 'سمك', -1); perform public.zad_council_vote(s, 'فراخ', -1);
  perform pg_temp.eq(public.zad_council_resolve(s) ->> 'reason', 'no_agreement', 'nobody wants it');

  -- ميزان العدل: نفس الأصوات؛ الأم كسبت مرة، فالطفل المرة الجاية وزنه أعلى وبيكسب.
  perform public.zad_council_vote(s, 'سمك', 1); perform public.zad_council_vote(s, 'فراخ', 0);
  perform pg_temp.be(kid);
  perform public.zad_council_vote(s, 'سمك', -0.5); perform public.zad_council_vote(s, 'فراخ', 0);
  perform pg_temp.be(mom);
  perform pg_temp.eq(public.zad_council_resolve(s) ->> 'option', 'سمك', 'mom wins once');
  s2 := (public.zad_council_open('الخروجة', 'general', '["نادي","سينما"]') ->> 'session_id')::uuid;
  perform public.zad_council_vote(s2, 'نادي', 1);
  perform pg_temp.be(kid);
  perform public.zad_council_vote(s2, 'سينما', 1);
  perform pg_temp.be(mom);
  perform pg_temp.eq(public.zad_council_resolve(s2) ->> 'option', 'سينما', 'the one who gave way gets the next one');

  -- بيت فيه حساب واحد يقدر يحسم بصوته.
  perform pg_temp.be(solo);
  s := (public.zad_council_open('لوحدي', 'money', '["أ","ب"]') ->> 'session_id')::uuid;
  perform pg_temp.eq(public.zad_council_resolve(s) ->> 'reason', 'need_votes', 'solo without a vote');
  perform public.zad_council_vote(s, 'أ', 1);
  perform pg_temp.eq(public.zad_council_resolve(s) ->> 'option', 'أ', 'solo');

  -- الكرون: اللي ميعاده خلص من غير نصاب يتقفل من غير قرار، والمتابعة مرة واحدة.
  perform pg_temp.be(dad);
  s2 := (public.zad_council_open('متأخر', 'general', '["أ","ب"]') ->> 'session_id')::uuid;
  update zad_family_council_sessions set closes_at = now() - interval '1 minute' where id = s2;
  perform pg_temp.eq(public.zad_council_vote(s2, 'أ', 1) ->> 'reason', 'closed', 'vote after the deadline');
  update zad_family_council_sessions set resolved_at = now() - interval '8 days' where id = s;
  perform pg_temp.eq(public.zad_council_tick(), 2, 'tick');
  perform pg_temp.eq(public.zad_council_tick(), 0, 'tick again');
  perform pg_temp.eq((select status from zad_family_council_sessions where id = s2), 'cancelled', 'no quorum at the deadline');
  perform pg_temp.be(solo);
  perform pg_temp.eq(public.zad_council_state() -> 'sessions' -> 0 ->> 'can_rate', 'true', 'can rate after a week');
  perform pg_temp.eq(public.zad_council_outcome(s, true) ->> 'ok', 'true', 'rate');
  perform pg_temp.be(out);
  perform pg_temp.eq(public.zad_council_outcome(s, false) ->> 'ok', 'false', 'other family rates');
end $$;

-- مفيش كتابة ولا قراية مباشرة، ولا نداء باسم حد تاني.
select pg_temp.eq(has_table_privilege('authenticated', 'public.zad_family_council_sessions', 'select,insert,update,delete'), false, 'direct sessions');
select pg_temp.eq(has_table_privilege('authenticated', 'public.zad_family_council_votes', 'select,insert,update,delete'), false, 'direct votes');
select pg_temp.eq(has_function_privilege('authenticated', 'public.zad_council_vote_as(uuid,uuid,text,numeric,boolean)', 'execute'), false, 'vote as');
select pg_temp.eq(has_function_privilege('authenticated', 'public.zad_council_settle(uuid)', 'execute'), false, 'settle');
select pg_temp.eq(has_function_privilege('anon', 'public.zad_council_state()', 'execute'), false, 'anon state');
