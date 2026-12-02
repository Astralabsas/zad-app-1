-- E27c: مسؤولية مرنة. بعد family_responsibility_scaffold.sql والمايجريشن.
\set ON_ERROR_STOP on

-- يطبع الرد الحقيقي لما التأكيد يفشل (CI round-trip غالي).
create function public.zad_t_expect(r jsonb, k text, want text, msg text) returns void language plpgsql as $$
begin
  if coalesce(r ->> k, '<null>') <> want then
    raise exception '%: expected %=% but got %', msg, k, want, r;
  end if;
end $$;

-- سارة وحمزة اتدعوا من بابا. عمو مجهول. (الانضمام الحقيقي بيتجرب تحت.)
update public.family_members set invited_by = '00000000-0000-0000-0000-0000000000a1'
 where id in ('b0000000-0000-0000-0000-0000000000b1', 'c0000000-0000-0000-0000-0000000000c1');
insert into public.family_chores (id, family_id, assigned_to, title, minutes) values
  ('c0000000-0000-0000-0000-000000000001', 'f0000000-0000-0000-0000-00000000000f', 'a0000000-0000-0000-0000-0000000000a1', 'غسيل المواعين', 60);
do $$ begin
  if (select response_status from public.family_chores where id = 'c0000000-0000-0000-0000-000000000001') <> 'accepted' then
    raise exception 'old rows must stay accepted: %', (select jsonb_agg(to_jsonb(c)) from public.family_chores c);
  end if;
end $$;

set role authenticated;

-- ── الانضمام الحقيقي بيسجّل مين دعا ──
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000f1","role":"authenticated"}', false);
select public.zad_create_family('أبو يوسف');
do $$
declare v_code text; r jsonb;
begin
  select invite_code into v_code from public.family_groups where created_by = '00000000-0000-0000-0000-0000000000f1';
  perform set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000f2","role":"authenticated"}', false);
  r := public.zad_join_family(v_code, 'يوسف');
  if not (r ->> 'ok')::boolean then raise exception 'join failed %', r; end if;
  if (select invited_by from public.family_members where user_id = '00000000-0000-0000-0000-0000000000f2') is distinct from '00000000-0000-0000-0000-0000000000f1' then
    raise exception 'join did not record the inviter: %', (select jsonb_agg(to_jsonb(m)) from public.family_members m);
  end if;
  if (select invited_by from public.family_members where user_id = '00000000-0000-0000-0000-0000000000f1') is not null then
    raise exception 'the family creator has no inviter: %', (select jsonb_agg(to_jsonb(m)) from public.family_members m);
  end if;
  -- لف الكود: اللي لفه هو اللي بيدعو بعد كده.
  perform set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000f1","role":"authenticated"}', false);
  perform public.zad_rotate_family_invite_code();
  if (select invite_issued_by from public.family_groups where created_by = '00000000-0000-0000-0000-0000000000f1') <> '00000000-0000-0000-0000-0000000000f1' then
    raise exception 'rotate did not record the issuer: %', (select jsonb_agg(to_jsonb(g)) from public.family_groups g);
  end if;
end $$;

-- ── السمات: الأدمن أو المسؤول بس ──
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000a1","role":"authenticated"}', false);
do $$
declare r jsonb;
begin
  r := public.zad_family_set_member_traits('f0000000-0000-0000-0000-00000000000f', 'c0000000-0000-0000-0000-0000000000c1', 'child', 2015);
  if not (r ->> 'ok')::boolean then raise exception 'admin traits %', r; end if;
  if (select member_kind || birth_year from public.family_members where id = 'c0000000-0000-0000-0000-0000000000c1') <> 'child2015' then
    raise exception 'traits not stored: %', (select to_jsonb(m) from public.family_members m where id = 'c0000000-0000-0000-0000-0000000000c1');
  end if;
  r := public.zad_family_set_member_traits('f0000000-0000-0000-0000-00000000000f', 'c0000000-0000-0000-0000-0000000000c1', 'alien', null);
  if r ->> 'reason' <> 'invalid_kind' then raise exception 'bad kind: %', r; end if;
  -- كل المدخلات اختيارية: السنة بس مابتمسحش النوع.
  perform public.zad_family_set_member_traits('f0000000-0000-0000-0000-00000000000f', 'c0000000-0000-0000-0000-0000000000c1', null, 2014);
  if (select member_kind from public.family_members where id = 'c0000000-0000-0000-0000-0000000000c1') <> 'child' then
    raise exception 'optional input wiped the kind: %', (select to_jsonb(m) from public.family_members m where id = 'c0000000-0000-0000-0000-0000000000c1');
  end if;
end $$;
-- المسح صريح: الأعلام بتفضّي القيمة، وnull لوحدها بتسيبها.
do $$
declare r jsonb;
begin
  r := public.zad_family_set_member_traits('f0000000-0000-0000-0000-00000000000f', 'c0000000-0000-0000-0000-0000000000c1', null, null, true, false);
  if not (r ->> 'ok')::boolean then raise exception 'clear kind %', r; end if;
  if (select member_kind from public.family_members where id = 'c0000000-0000-0000-0000-0000000000c1') is not null then raise exception 'kind not cleared: %', (select to_jsonb(m) from public.family_members m where id = 'c0000000-0000-0000-0000-0000000000c1'); end if;
  if (select birth_year from public.family_members where id = 'c0000000-0000-0000-0000-0000000000c1') <> 2014 then raise exception 'year wiped by clear_kind: %', (select to_jsonb(m) from public.family_members m where id = 'c0000000-0000-0000-0000-0000000000c1'); end if;
  perform public.zad_family_set_member_traits('f0000000-0000-0000-0000-00000000000f', 'c0000000-0000-0000-0000-0000000000c1', 'child', 2015, false, true);
  if (select member_kind || coalesce(birth_year::text, 'null') from public.family_members where id = 'c0000000-0000-0000-0000-0000000000c1') <> 'childnull' then
    raise exception 'set kind + clear year wrong: %', (select to_jsonb(m) from public.family_members m where id = 'c0000000-0000-0000-0000-0000000000c1');
  end if;
  -- ولما الاتنين: الفاضي بيغلب. وبعدها نرجّع السنة للباقي.
  perform public.zad_family_set_member_traits('f0000000-0000-0000-0000-00000000000f', 'c0000000-0000-0000-0000-0000000000c1', 'elder', 2000, true, true);
  if exists (select 1 from public.family_members where id = 'c0000000-0000-0000-0000-0000000000c1' and (member_kind is not null or birth_year is not null)) then
    raise exception 'both not cleared: %', (select to_jsonb(m) from public.family_members m where id = 'c0000000-0000-0000-0000-0000000000c1');
  end if;
  perform public.zad_family_set_member_traits('f0000000-0000-0000-0000-00000000000f', 'c0000000-0000-0000-0000-0000000000c1', 'child', 2014);
end $$;
-- عمو (عضو عادي، مش مسؤول عن حد) مايعدّلش. وسارة مش بتعدّل لنفسها عن طريق update مباشر.
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000e1","role":"authenticated"}', false);
do $$ begin
  perform public.zad_t_expect(public.zad_family_set_member_traits('f0000000-0000-0000-0000-00000000000f', 'c0000000-0000-0000-0000-0000000000c1', 'other', null), 'reason', 'not_allowed', 'non-admin set traits');
end $$;
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000b1","role":"authenticated"}', false);
do $$ begin
  begin
    update public.family_members set member_kind = 'parent' where id = 'b0000000-0000-0000-0000-0000000000b1';
    raise exception 'direct traits update accepted: %', auth.uid();
  exception when insufficient_privilege then null; end;
  begin
    update public.family_members set invited_by = '00000000-0000-0000-0000-0000000000b1' where id = 'b0000000-0000-0000-0000-0000000000b1';
    raise exception 'direct invited_by update accepted: %', auth.uid();
  exception when insufficient_privilege then null; end;
end $$;
-- غريب من عيلة تانية مايعدّلش.
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000d1","role":"authenticated"}', false);
do $$ begin
  perform public.zad_t_expect(public.zad_family_set_member_traits('f0000000-0000-0000-0000-00000000000f', 'c0000000-0000-0000-0000-0000000000c1', 'other', null), 'reason', 'not_in_family', 'outsider set traits');
end $$;

-- ── الإسناد ──
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000a1","role":"authenticated"}', false);
do $$
declare r jsonb; v_chore uuid;
begin
  r := public.zad_family_chore_assign('f0000000-0000-0000-0000-00000000000f', 'b0000000-0000-0000-0000-0000000000b1', 'كنس الصالة', '2026-12-05', 20);
  if not (r ->> 'ok')::boolean or r ->> 'response_status' <> 'pending' then raise exception 'assign: %', r; end if;
  v_chore := (r ->> 'chore_id')::uuid;
  if (select assigned_to::text || assigned_by::text || response_status from public.family_chores where id = v_chore)
     <> 'b0000000-0000-0000-0000-0000000000b1' || 'a0000000-0000-0000-0000-0000000000a1' || 'pending' then
    raise exception 'assign row wrong: %', (select to_jsonb(c) from public.family_chores c where id = v_chore);
  end if;
  if (select reward_amount from public.family_chores where id = v_chore) is not null then raise exception 'reward set: %', (select to_jsonb(c) from public.family_chores c where id = v_chore); end if;
  if not exists (select 1 from public.agent_actions where target_id = v_chore and tool_name = 'family_chore_assign') then
    raise exception 'assign not logged for undo: %', jsonb_build_object('uid', auth.uid(), 'chore', v_chore, 'rows', (select jsonb_agg(to_jsonb(a)) from public.agent_actions a));
  end if;
  -- مستلم من عيلة تانية، وعنوان فاضي، ومدة بره الحدود: مرفوض.
  perform public.zad_t_expect(public.zad_family_chore_assign('f0000000-0000-0000-0000-00000000000f', 'd0000000-0000-0000-0000-0000000000d1', 'س', null, null), 'reason', 'assignee_not_in_family', 'foreign assignee');
  perform public.zad_t_expect(public.zad_family_chore_assign('f0000000-0000-0000-0000-00000000000f', 'b0000000-0000-0000-0000-0000000000b1', '  ', null, null), 'reason', 'invalid_title', 'empty title');
  perform public.zad_t_expect(public.zad_family_chore_assign('f0000000-0000-0000-0000-00000000000f', 'b0000000-0000-0000-0000-0000000000b1', 'س', null, 0), 'reason', 'invalid_minutes', 'bad minutes');
  -- مهمة لطفل: بتتعمل pending ومن غير مكافأة.
  r := public.zad_family_chore_assign('f0000000-0000-0000-0000-00000000000f', 'c0000000-0000-0000-0000-0000000000c1', 'ترتيب الأوضة', null, 15);
  if not (r ->> 'ok')::boolean then raise exception 'assign to child: %', r; end if;
  if (select reward_amount from public.family_chores where id = (r ->> 'chore_id')::uuid) is not null then raise exception 'minor assignee got a reward: %', r; end if;
end $$;

-- عمو مش أدمن ومش هو اللي دعا سارة: مرفوض. وبابا مسؤول عن سارة بس.
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000e1","role":"authenticated"}', false);
do $$ begin
  perform public.zad_t_expect(public.zad_family_chore_assign('f0000000-0000-0000-0000-00000000000f', 'b0000000-0000-0000-0000-0000000000b1', 'س', null, null), 'reason', 'not_allowed', 'non-admin non-inviter assigned');
end $$;
-- المسؤول غير الأدمن: سارة دعت عمو في الحقيقة هنا؛ نخلّيها المسؤولة عنه ونجرب.
reset role;
select set_config('request.jwt.claims', '{}', false);
update public.family_members set invited_by = '00000000-0000-0000-0000-0000000000b1' where id = 'e0000000-0000-0000-0000-0000000000e1';
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000b1","role":"authenticated"}', false);
do $$ begin
  if not (public.zad_family_chore_assign('f0000000-0000-0000-0000-00000000000f', 'e0000000-0000-0000-0000-0000000000e1', 'رمي الزبالة', null, 5) ->> 'ok')::boolean then
    raise exception 'responsible adult could not assign: %', auth.uid();
  end if;
  perform public.zad_t_expect(public.zad_family_chore_assign('f0000000-0000-0000-0000-00000000000f', 'a0000000-0000-0000-0000-0000000000a1', 'س', null, null), 'reason', 'not_allowed', 'inviter assigned to the admin');
end $$;

-- القاصر مايسندش (حتى لو هو اللي دعا حد).
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000c1","role":"authenticated"}', false);
reset role;
select set_config('request.jwt.claims', '{}', false);
update public.family_members set invited_by = '00000000-0000-0000-0000-0000000000c1' where id = 'b0000000-0000-0000-0000-0000000000b1';
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000c1","role":"authenticated"}', false);
do $$ begin
  perform public.zad_t_expect(public.zad_family_chore_assign('f0000000-0000-0000-0000-00000000000f', 'b0000000-0000-0000-0000-0000000000b1', 'س', null, null), 'reason', 'minor_cannot_assign', 'minor assigned');
end $$;
reset role;
select set_config('request.jwt.claims', '{}', false);
update public.family_members set invited_by = '00000000-0000-0000-0000-0000000000a1' where id = 'b0000000-0000-0000-0000-0000000000b1';
set role authenticated;

-- ── الرد ──
-- (الـjwt لازم يتظبط قبل أي select: RLS على family_chores بتشوف عيلة المنادي بس.)
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000a1","role":"authenticated"}', false);
do $$
declare v_chore uuid; r jsonb;
begin
  select id into v_chore from public.family_chores where title = 'كنس الصالة';
  -- مش المستلم (حمزة): مرفوض.
  perform set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000c1","role":"authenticated"}', false);
  perform public.zad_t_expect(public.zad_family_chore_respond(v_chore, true, null), 'reason', 'not_yours', 'non-assignee responded');
  -- حتى بابا اللي أسندها.
  perform set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000a1","role":"authenticated"}', false);
  perform public.zad_t_expect(public.zad_family_chore_respond(v_chore, true, null), 'reason', 'not_yours', 'assigner responded for the assignee');
  -- غريب من عيلة تانية: مفيش مهمة.
  perform set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000d1","role":"authenticated"}', false);
  perform public.zad_t_expect(public.zad_family_chore_respond(v_chore, true, null), 'reason', 'not_found', 'outsider responded');
  -- سارة بتقبل.
  perform set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000b1","role":"authenticated"}', false);
  r := public.zad_family_chore_respond(v_chore, true, null);
  if not (r ->> 'ok')::boolean or r ->> 'response_status' <> 'accepted' then raise exception 'accept: %', r; end if;
  if (select responded_at from public.family_chores where id = v_chore) is null then raise exception 'responded_at missing: %', (select to_jsonb(c) from public.family_chores c where id = v_chore); end if;
  perform public.zad_t_expect(public.zad_family_chore_respond(v_chore, false, 'x'), 'reason', 'not_pending', 'answered twice');
end $$;

-- حمزة بيرفض «ترتيب الأوضة» ⇒ بترجع لبابا (اللي أسندها) والسبب محفوظ.
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000c1","role":"authenticated"}', false);
do $$
declare v_chore uuid; r jsonb;
begin
  select id into v_chore from public.family_chores where title = 'ترتيب الأوضة';
  r := public.zad_family_chore_respond(v_chore, false, 'عندي امتحان');
  if not (r ->> 'ok')::boolean then raise exception 'reject: %', r; end if;
  if (select assigned_to::text || response_status || response_reason from public.family_chores where id = v_chore)
     <> 'a0000000-0000-0000-0000-0000000000a1' || 'rejected' || 'عندي امتحان' then
    raise exception 'reject did not return the chore to the assigner: %', (select to_jsonb(c) from public.family_chores c where id = v_chore);
  end if;
  if not exists (select 1 from public.agent_actions where target_id = v_chore and tool_name = 'family_chore_respond') then
    raise exception 'respond not logged: %', (select jsonb_agg(to_jsonb(a)) from public.agent_actions a);
  end if;
  -- ومش بيعدّل الأعمدة دي بـupdate مباشر.
  begin
    update public.family_chores set response_status = 'accepted' where id = v_chore;
    raise exception 'direct response update accepted: %', auth.uid();
  exception when insufficient_privilege then null; end;
end $$;

-- ── الاقتراح ──
-- بابا عليه ٦٠ دقيقة مفتوحة (المرفوضة مابتتعدّش حِمل)، سارة ٢٠ (قبلتها)، عمو ٥ (pending)، حمزة ولا حاجة. حمزة أخف واحد.
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000a1","role":"authenticated"}', false);
do $$
declare r jsonb;
begin
  r := public.zad_family_chore_suggest('f0000000-0000-0000-0000-00000000000f', 'مهمة جديدة', 10);
  if jsonb_array_length(r) <> 4 then raise exception 'suggest should rank 4 members: %', r; end if;
  if (r -> 0 ->> 'member_id') <> 'c0000000-0000-0000-0000-0000000000c1' then raise exception 'lightest first (the child has nothing open): %', r; end if;
  if (r -> 0 ->> 'can_get_reward')::boolean then raise exception 'minor flagged as reward-eligible: %', r; end if;
  if (r -> 3 ->> 'member_id') <> 'a0000000-0000-0000-0000-0000000000a1' then raise exception 'heaviest last: %', r; end if;
  -- أرقام كل فرد من بيانات الاختبار: حمزة 0/0، عمو 1/5، سارة 1/20، بابا 1/60 (المرفوضة مابتتعدّش لحد).
  if (select jsonb_agg(jsonb_build_array(e ->> 'alias', e -> 'open_count', e -> 'open_minutes') order by ord) from jsonb_array_elements(r) with ordinality x(e, ord))
     <> '[["حمزة",0,0],["عمو",1,5],["سارة",1,20],["بابا",1,60]]'::jsonb then
    raise exception 'ranking numbers: %', r;
  end if;
  if (r -> 0 ->> 'reason') <> 'مفيش عليه حاجة دلوقتي' then raise exception 'idle reason: %', r; end if;
  if (r -> 1 ->> 'reason') <> 'عليه مهمة مفتوحة (5 دقايق من 120 في الأسبوع)' then raise exception 'singular reason: %', r; end if;
  if coalesce(r -> 0 ->> 'reason', '') = '' then raise exception 'no reason text: %', r; end if;
end $$;
-- «مابيحبهاش» بتزق الفرد لآخر الترتيب.
reset role;
insert into public.family_chore_preferences (member_id, family_id, minutes_per_week, dislikes)
values ('c0000000-0000-0000-0000-0000000000c1', 'f0000000-0000-0000-0000-00000000000f', 120, '{مهمة جديدة}')
on conflict (member_id) do update set dislikes = excluded.dislikes;
set role authenticated;
do $$
declare r jsonb;
begin
  r := public.zad_family_chore_suggest('f0000000-0000-0000-0000-00000000000f', 'مهمة جديدة', 10);
  if (r -> 0 ->> 'member_id') = 'c0000000-0000-0000-0000-0000000000c1' then raise exception 'disliked chore still first: %', r; end if;
  if not exists (select 1 from jsonb_array_elements(r) e where (e ->> 'disliked')::boolean and (e ->> 'reason') like 'مابيحبش%') then
    raise exception 'dislike reason missing: %', r;
  end if;
end $$;
-- غريب مايقترحش لعيلة مش بتاعته.
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000d1","role":"authenticated"}', false);
do $$ begin
  begin
    perform public.zad_family_chore_suggest('f0000000-0000-0000-0000-00000000000f', 'س', 10);
    raise exception 'outsider got suggestions: %', auth.uid();
  exception when insufficient_privilege then null; end;
end $$;

-- ── التراجع ──
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000a1","role":"authenticated"}', false);
do $$
declare r jsonb; v_chore uuid; v_act uuid;
begin
  r := public.zad_family_chore_assign('f0000000-0000-0000-0000-00000000000f', 'b0000000-0000-0000-0000-0000000000b1', 'مهمة هتتراجع', null, 5);
  v_chore := (r ->> 'chore_id')::uuid;
  select id into v_act from public.agent_actions where target_id = v_chore and tool_name = 'family_chore_assign';
  r := public.zad_agent_undo(v_act);
  if not (r ->> 'ok')::boolean then raise exception 'undo assign: %', r; end if;
  if exists (select 1 from public.family_chores where id = v_chore) then raise exception 'undo left the chore: %', v_chore; end if;
  if (select status from public.agent_actions where id = v_act) <> 'undone' then raise exception 'action not marked undone: %', (select to_jsonb(a) from public.agent_actions a where id = v_act); end if;
end $$;
-- مايتراجعش بعد رد المستلم، ولا بعد ما المهمة خلصت. والإسناد لنفسك بيتراجع.
do $$
declare r jsonb; v_chore uuid; v_act uuid;
begin
  r := public.zad_family_chore_assign('f0000000-0000-0000-0000-00000000000f', 'b0000000-0000-0000-0000-0000000000b1', 'مهمة اتردّ عليها', null, 5);
  v_chore := (r ->> 'chore_id')::uuid;
  select id into v_act from public.agent_actions where target_id = v_chore and tool_name = 'family_chore_assign';
  perform set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000b1","role":"authenticated"}', false);
  perform public.zad_family_chore_respond(v_chore, true, null);
  perform set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000a1","role":"authenticated"}', false);
  r := public.zad_agent_undo(v_act);
  if r ->> 'error' <> 'chore_already_answered' then raise exception 'undid an answered assign: %', r; end if;
  if not exists (select 1 from public.family_chores where id = v_chore) then raise exception 'chore vanished: %', v_chore; end if;

  r := public.zad_family_chore_assign('f0000000-0000-0000-0000-00000000000f', 'a0000000-0000-0000-0000-0000000000a1', 'مهمة لنفسي', null, 5);
  v_chore := (r ->> 'chore_id')::uuid;
  select id into v_act from public.agent_actions where target_id = v_chore and tool_name = 'family_chore_assign';
  if (select response_status from public.family_chores where id = v_chore) <> 'accepted' then raise exception 'self assign not accepted: %', (select to_jsonb(c) from public.family_chores c where id = v_chore); end if;
  if not (public.zad_agent_undo(v_act) ->> 'ok')::boolean then raise exception 'self assign could not be undone: %', v_act; end if;

  r := public.zad_family_chore_assign('f0000000-0000-0000-0000-00000000000f', 'a0000000-0000-0000-0000-0000000000a1', 'مهمة خلصت', null, 5);
  perform set_config('t.chore', r ->> 'chore_id', false);
end $$;
reset role;
select set_config('request.jwt.claims', '{}', false);
update public.family_chores set is_completed = true where id = current_setting('t.chore')::uuid;
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000a1","role":"authenticated"}', false);
do $$
declare v_act uuid;
begin
  select id into v_act from public.agent_actions where target_id = current_setting('t.chore')::uuid and tool_name = 'family_chore_assign';
  perform public.zad_t_expect(public.zad_agent_undo(v_act), 'error', 'chore_completed', 'undid a completed chore');
end $$;
-- الرد نهائي: القبول والرفض مايتراجعوش.
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000b1","role":"authenticated"}', false);
do $$
declare r jsonb; v_chore uuid; v_act uuid;
begin
  select id into v_chore from public.family_chores where title = 'كنس الصالة';
  select id into v_act from public.agent_actions where target_id = v_chore and tool_name = 'family_chore_respond';
  r := public.zad_agent_undo(v_act);
  if r ->> 'error' <> 'chore_response_final' then raise exception 'undid an accept: %', r; end if;
  if (select response_status from public.family_chores where id = v_chore) <> 'accepted' then raise exception 'accept changed: %', (select to_jsonb(c) from public.family_chores c where id = v_chore); end if;
end $$;
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000c1","role":"authenticated"}', false);
do $$
declare r jsonb; v_chore uuid; v_act uuid;
begin
  select id into v_chore from public.family_chores where title = 'ترتيب الأوضة';
  select id into v_act from public.agent_actions where target_id = v_chore and tool_name = 'family_chore_respond';
  r := public.zad_agent_undo(v_act);
  if r ->> 'error' <> 'chore_response_final' then raise exception 'undid a reject: %', r; end if;
  if (select response_status from public.family_chores where id = v_chore) <> 'rejected' then raise exception 'reject changed: %', (select to_jsonb(c) from public.family_chores c where id = v_chore); end if;
end $$;
-- غريب مايتراجعش في عيلتنا (الفعل مش بتاعه أصلاً).
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000d1","role":"authenticated"}', false);
do $$ begin
  perform public.zad_t_expect(public.zad_agent_undo((select id from public.agent_actions where tool_name = 'family_chore_respond' limit 1)), 'error', 'no_action_to_undo', 'outsider undid');
end $$;

reset role;
select 'family_responsibility: all checks passed';
