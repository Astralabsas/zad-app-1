-- E27b: الدعوة المعلّقة. بعد family_responsibility_scaffold + family_member_scores_scaffold + ميجريشن E27c والدعوة.
\set ON_ERROR_STOP on

create function public.zad_t_expect(r jsonb, k text, want text, msg text) returns void language plpgsql as $$
begin
  if coalesce(r ->> k, '<null>') <> want then raise exception '%: expected %=% but got %', msg, k, want, r; end if;
end $$;

set role authenticated;

-- أبو يوسف (f1) بيعمل عيلة.
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000f1","role":"authenticated"}', false);
select public.zad_create_family('أبو يوسف');

do $$
declare v_fam uuid; r jsonb; v_code text;
begin
  select id, invite_code into v_fam, v_code from public.family_groups where created_by = '00000000-0000-0000-0000-0000000000f1';
  -- تحقق من المدخلات.
  perform public.zad_t_expect(public.zad_family_invite_prepare(v_fam, 'alien', null), 'reason', 'invalid_kind', 'bad kind');
  perform public.zad_t_expect(public.zad_family_invite_prepare(v_fam, 'child', 1800), 'reason', 'invalid_birth_year', 'bad year');
  -- دعوتين بالترتيب: ابن 2015، وبعدها جد من غير سنة.
  perform public.zad_t_expect(public.zad_family_invite_prepare(v_fam, 'child', 2015), 'ok', 'true', 'prepare child');
  perform pg_sleep(0.01);
  perform public.zad_t_expect(public.zad_family_invite_prepare(v_fam, 'elder', null), 'ok', 'true', 'prepare elder');
  if (select count(*) from public.family_pending_invites where used_at is null) <> 2 then
    raise exception 'two pending expected: %', (select jsonb_agg(to_jsonb(p)) from public.family_pending_invites p);
  end if;

  -- أول واحد يدخل ياخد أقدم دعوة (ابن 2015) والداعي أبو يوسف.
  perform set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000f2","role":"authenticated"}', false);
  r := public.zad_join_family(v_code, 'يوسف');
  if not (r ->> 'ok')::boolean then raise exception 'join: %', r; end if;
  if (select member_kind || birth_year::text || invited_by::text from public.family_members where user_id = '00000000-0000-0000-0000-0000000000f2')
     <> 'child2015' || '00000000-0000-0000-0000-0000000000f1' then
    raise exception 'first joiner traits wrong: %', (select to_jsonb(m) from public.family_members m where user_id = '00000000-0000-0000-0000-0000000000f2');
  end if;
  -- تاني واحد ياخد الجد.
  perform set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000f3","role":"authenticated"}', false);
  perform public.zad_join_family(v_code, 'جدو');
  if (select member_kind from public.family_members where user_id = '00000000-0000-0000-0000-0000000000f3') <> 'elder'
     or (select birth_year from public.family_members where user_id = '00000000-0000-0000-0000-0000000000f3') is not null then
    raise exception 'second joiner traits wrong: %', (select to_jsonb(m) from public.family_members m where user_id = '00000000-0000-0000-0000-0000000000f3');
  end if;
  -- تالت واحد من غير دعوة معلّقة: السمات null والداعي زي E27c (اللي لفّ الكود).
  perform set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000f4","role":"authenticated"}', false);
  perform public.zad_join_family(v_code, 'عمو');
  if exists (select 1 from public.family_members where user_id = '00000000-0000-0000-0000-0000000000f4' and (member_kind is not null or birth_year is not null)) then
    raise exception 'no pending invite must leave traits null';
  end if;
  if (select invited_by from public.family_members where user_id = '00000000-0000-0000-0000-0000000000f4') is distinct from '00000000-0000-0000-0000-0000000000f1' then
    raise exception 'fallback inviter lost';
  end if;
end $$;

-- الاتنين اتستهلكوا ومعروف مين استخدمهم (الداعي بيقرا بتوعه).
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000f1","role":"authenticated"}', false);
do $$ begin
  if (select count(*) from public.family_pending_invites where used_at is not null and used_by is not null) <> 2 then
    raise exception 'both invites must be consumed with who used them';
  end if;
end $$;

-- غريب مش في العيلة مايجهّزش دعوة فيها. العميل مايكتبش في الجدول مباشرة.
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000d1","role":"authenticated"}', false);
do $$
declare v_fam uuid;
begin
  select id into v_fam from public.family_groups where created_by = '00000000-0000-0000-0000-0000000000f1';
  perform public.zad_t_expect(public.zad_family_invite_prepare(v_fam, 'child', 2015), 'reason', 'not_in_family', 'outsider');
  begin
    insert into public.family_pending_invites (family_id, invited_by, member_kind) values (v_fam, '00000000-0000-0000-0000-0000000000d1', 'child');
    raise exception 'direct insert accepted';
  exception when insufficient_privilege then null; end;
end $$;

-- RLS: عضو عادي مش داعي مايشوفش المعلّق. الأدمن والداعي بيشوفوا.
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000f1","role":"authenticated"}', false);
do $$
declare v_fam uuid;
begin
  select id into v_fam from public.family_groups where created_by = '00000000-0000-0000-0000-0000000000f1';
  perform public.zad_family_invite_prepare(v_fam, 'spouse', 1990);
  perform set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000f3","role":"authenticated"}', false);
  if exists (select 1 from public.family_pending_invites) then raise exception 'a plain member reads pending invites'; end if;
  perform set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000f1","role":"authenticated"}', false);
  if not exists (select 1 from public.family_pending_invites) then raise exception 'the inviter must read their own'; end if;
end $$;

-- القاصر مايدعيش.
reset role;
update public.family_members set role = 'child' where user_id = '00000000-0000-0000-0000-0000000000f2';
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000f2","role":"authenticated"}', false);
do $$
declare v_fam uuid;
begin
  select id into v_fam from public.family_groups where created_by = '00000000-0000-0000-0000-0000000000f1';
  perform public.zad_t_expect(public.zad_family_invite_prepare(v_fam, 'child', 2015), 'reason', 'not_allowed', 'minor invites');
end $$;
select 'family_pending_invites: all checks passed';
