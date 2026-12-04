-- E27b: سكور الفرد في السيرفر. بعد family_member_scores_scaffold.sql والمايجريشن.
-- بابا (admin، بيانه: رصيد ٥٠ من هدف ١٠٠)، سارة (member)، حمزة (child)، عمو (member)، غريب (عيلة تانية).
\set ON_ERROR_STOP on

create function public.zad_t_find(r jsonb, p_id uuid) returns jsonb language sql as $$
  select m from jsonb_array_elements(r -> 'members') m where (m ->> 'id')::uuid = p_id; $$;

update public.family_members set balance = 50, savings_goal = 100 where id = 'a0000000-0000-0000-0000-0000000000a1';
update public.family_members set balance = 900, savings_goal = 1000, invited_by = '00000000-0000-0000-0000-0000000000a1', member_kind = 'spouse'
 where id = 'b0000000-0000-0000-0000-0000000000b1';
update public.family_members set balance = 777, savings_goal = 5000, invited_by = '00000000-0000-0000-0000-0000000000a1', member_kind = 'child', birth_year = 2015
 where id = 'c0000000-0000-0000-0000-0000000000c1';
-- بابا: ٣ مهام، ١ منجزة. سارة: مهمتين منجزتين. حمزة: ٤ مهام، ٣ منجزة. عمو: مفيش مهام ولا هدف ولا شجرة.
insert into public.family_chores (family_id, assigned_to, title, is_completed) values
  ('f0000000-0000-0000-0000-00000000000f', 'a0000000-0000-0000-0000-0000000000a1', 'أ١', true),
  ('f0000000-0000-0000-0000-00000000000f', 'a0000000-0000-0000-0000-0000000000a1', 'أ٢', false),
  ('f0000000-0000-0000-0000-00000000000f', 'a0000000-0000-0000-0000-0000000000a1', 'أ٣', false),
  ('f0000000-0000-0000-0000-00000000000f', 'b0000000-0000-0000-0000-0000000000b1', 'ب١', true),
  ('f0000000-0000-0000-0000-00000000000f', 'b0000000-0000-0000-0000-0000000000b1', 'ب٢', true),
  ('f0000000-0000-0000-0000-00000000000f', 'c0000000-0000-0000-0000-0000000000c1', 'ج١', true),
  ('f0000000-0000-0000-0000-00000000000f', 'c0000000-0000-0000-0000-0000000000c1', 'ج٢', true),
  ('f0000000-0000-0000-0000-00000000000f', 'c0000000-0000-0000-0000-0000000000c1', 'ج٣', true),
  ('f0000000-0000-0000-0000-00000000000f', 'c0000000-0000-0000-0000-0000000000c1', 'ج٤', false);
insert into public.family_tasbiha (family_id, user_id, score) values
  ('f0000000-0000-0000-0000-00000000000f', '00000000-0000-0000-0000-0000000000a1', 60),
  ('f0000000-0000-0000-0000-00000000000f', '00000000-0000-0000-0000-0000000000a1', 40),
  ('f0000000-0000-0000-0000-00000000000f', '00000000-0000-0000-0000-0000000000c1', 50);

set role authenticated;

-- بابا (أدمن): بيشوف الكل.
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000a1","role":"authenticated"}', false);
do $$
declare r jsonb; m jsonb;
begin
  r := public.zad_view_family_member_scores('f0000000-0000-0000-0000-00000000000f');
  if not (r ->> 'ok')::boolean or jsonb_array_length(r -> 'members') <> 4 then raise exception 'admin sees 4: %', r; end if;
  -- بابا: مهام ١/٣ (وزن ٠٫٥) + هدف ٠٫٥ (٠٫٢٥) + تسبيح ١ (٠٫٢٥) = (٠٫١٦٦٧+٠٫١٢٥+٠٫٢٥)/١ = ٥٤٪
  m := public.zad_t_find(r, 'a0000000-0000-0000-0000-0000000000a1');
  if (m ->> 'percent')::int <> 54 or (m ->> 'chores_done')::int <> 1 or (m ->> 'chores_total')::int <> 3 or (m ->> 'trees')::int <> 2 then
    raise exception 'dad score: %', m;
  end if;
  -- سارة: مهام ١ (٠٫٥) + هدف ٠٫٩ (٠٫٢٥) = (٠٫٥+٠٫٢٢٥)/٠٫٧٥ = ٩٧٪
  m := public.zad_t_find(r, 'b0000000-0000-0000-0000-0000000000b1');
  if (m ->> 'percent')::int <> 97 or m ->> 'tasbiha_part' is not null then raise exception 'sara score: %', m; end if;
  if m ->> 'invited_by_name' <> 'بابا' or m ->> 'member_kind' <> 'spouse' or not (m ->> 'i_am_responsible')::boolean then
    raise exception 'sara traits: %', m;
  end if;
  -- حمزة (طفل): مهام ٠٫٧٥ (٠٫٥) + تسبيح ٠٫٥ (٠٫٢٥) = (٠٫٣٧٥+٠٫١٢٥)/٠٫٧٥ = ٦٧٪، ومن غير جزء مالي، ومفيش رصيد في الرد.
  m := public.zad_t_find(r, 'c0000000-0000-0000-0000-0000000000c1');
  if (m ->> 'percent')::int <> 67 or m ->> 'goal_part' is not null then raise exception 'child score has money: %', m; end if;
  if m ? 'balance' or m ? 'savings_goal' then raise exception 'child money leaked: %', m; end if;
  -- عمو: مفيش حاجة تتحسب = null مش صفر.
  m := public.zad_t_find(r, 'e0000000-0000-0000-0000-0000000000e1');
  if m ->> 'percent' is not null then raise exception 'nothing counts must be null: %', m; end if;
end $$;

-- سارة (بالغة عادية): بتشوف الكبار، مش حمزة الطفل. ومش مسؤولة عن حد.
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000b1","role":"authenticated"}', false);
do $$
declare r jsonb; m jsonb;
begin
  r := public.zad_view_family_member_scores('f0000000-0000-0000-0000-00000000000f');
  if public.zad_t_find(r, 'c0000000-0000-0000-0000-0000000000c1') is not null then raise exception 'adult sees a child: %', r; end if;
  m := public.zad_t_find(r, 'a0000000-0000-0000-0000-0000000000a1');
  if m is null or (m ->> 'i_am_responsible')::boolean then raise exception 'sara responsible for dad: %', r; end if;
end $$;

-- حمزة (قاصر): نفسه بس.
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000c1","role":"authenticated"}', false);
do $$
declare r jsonb;
begin
  r := public.zad_view_family_member_scores('f0000000-0000-0000-0000-00000000000f');
  if jsonb_array_length(r -> 'members') <> 1 or (r -> 'members' -> 0 ->> 'id')::uuid <> 'c0000000-0000-0000-0000-0000000000c1' then
    raise exception 'minor sees only himself: %', r;
  end if;
end $$;

-- غريب من عيلة تانية: مرفوض.
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000d1","role":"authenticated"}', false);
do $$
declare r jsonb;
begin
  r := public.zad_view_family_member_scores('f0000000-0000-0000-0000-00000000000f');
  if r ->> 'reason' <> 'not_in_family' then raise exception 'outsider: %', r; end if;
end $$;

-- من غير تسجيل دخول: مرفوض.
select set_config('request.jwt.claims', '{}', false);
do $$ begin
  begin
    perform public.zad_view_family_member_scores('f0000000-0000-0000-0000-00000000000f');
    raise exception 'anonymous accepted';
  exception when insufficient_privilege then null; end;
end $$;
select 'family_member_scores: all checks passed';
