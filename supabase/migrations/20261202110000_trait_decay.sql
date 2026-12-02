-- E28-1: ذبول السمات. السمة اللي اتعلّمت من السلوك (observed/inferred) وماتكررتش بتضعف مع الوقت، واللي قالها العميل (said) ثابتة.
--   last_seen_at = آخر مرة اتأكدت. الوزن: ٠٫٥^(الأيام ÷ نصف العمر)، نصف العمر ٩٠ يوم للـobserved و٦٠ للـinferred.
--   تحت ٠٫٢٥ = faded (الاستهلاك يتجاهلها، ومابتتقفلش تلقائي: القفل قرار من الباب).
--   كل المنطق هنا في SQL، من غير أي شيء في Dart.

alter table public.zad_household_traits add column if not exists last_seen_at timestamptz not null default now();
update public.zad_household_traits set last_seen_at = created_at where last_seen_at > created_at;

create or replace function public.zad_trait_weight(p_source text, p_last_seen timestamptz, p_as_of timestamptz default now())
returns numeric
language sql
immutable
set search_path = public
as $fn$
  select case
    when p_source = 'said' then 1::numeric
    else round(power(0.5::numeric,
      (greatest(0, extract(epoch from (p_as_of - p_last_seen))) / 86400.0)
      / (case when p_source = 'observed' then 90 else 60 end)), 4)
  end
$fn$;

create or replace view public.zad_household_traits_weighted with (security_invoker = true) as
select t.*, public.zad_trait_weight(t.source, t.last_seen_at) as weight,
       (public.zad_trait_weight(t.source, t.last_seen_at) < 0.25) as faded
  from public.zad_household_traits t
 where t.ends_on is null;
grant select on public.zad_household_traits_weighted to authenticated;

create or replace function public.zad_intent_trait(p_uid uuid, p_kind text, p_payload jsonb, p_occurred timestamptz)
returns jsonb
language plpgsql
set search_path = public
as $fn$
declare
  v_payload jsonb := p_payload;
  v_member uuid;
  v_trait text := nullif(btrim(coalesce(p_payload ->> 'trait', '')), '');
  v_source text;
  v_starts date;
  v_ends date;
  v_row public.zad_household_traits%rowtype;
  v_row_id uuid;
begin
  if p_kind not in ('trait.set', 'trait.end') then
    return jsonb_build_object('ok', false, 'reason', 'unknown_kind');
  end if;
  if v_trait is null or v_trait not in ('breadwinner', 'elder', 'alone', 'has_minor', 'travelling', 'newlywed', 'student_abroad', 'single_parent') then
    return jsonb_build_object('ok', false, 'reason', 'invalid_trait');
  end if;
  begin
    v_member := (v_payload ->> 'member_id')::uuid;
  exception when others then
    v_member := null;
  end;
  if v_member is null or not exists (
    select 1 from public.zad_household_members where id = v_member and user_id = p_uid and archived_at is null
  ) then
    return jsonb_build_object('ok', false, 'reason', 'member_not_in_household');
  end if;

  select * into v_row from public.zad_household_traits
   where member_id = v_member and user_id = p_uid and trait = v_trait and ends_on is null for update;

  if p_kind = 'trait.set' then
    v_source := v_payload ->> 'source';
    if v_source is null or v_source not in ('said', 'observed', 'inferred') then
      return jsonb_build_object('ok', false, 'reason', 'bad_source');
    end if;
    if nullif(btrim(coalesce(v_payload ->> 'starts_on', '')), '') is not null then
      begin
        v_starts := left(btrim(v_payload ->> 'starts_on'), 10)::date;
      exception when others then
        return jsonb_build_object('ok', false, 'reason', 'trait_date_invalid');
      end;
    end if;
    if v_row.id is not null then
      -- E28-1: سمة مفتوحة اتكررت من السلوك (observed/inferred) = تأكيد جديد بيجدّد وزنها، مش خطأ. اللي قاله العميل مابيتكررش.
      if v_source in ('observed', 'inferred') and v_row.source <> 'said' then
        update public.zad_household_traits
           set last_seen_at = now(),
               source = case when v_source = 'observed' then 'observed' else source end
         where id = v_row.id;
        v_row_id := v_row.id;
        v_payload := v_payload || jsonb_build_object('row_id', v_row_id, 'reinforced', true, 'before', to_jsonb(v_row),
          'after', (select to_jsonb(t) from public.zad_household_traits t where t.id = v_row_id));
        return jsonb_build_object('ok', true, 'row_id', v_row_id, 'payload', v_payload);
      end if;
      return jsonb_build_object('ok', false, 'reason', 'trait_already_open');
    end if;
    insert into public.zad_household_traits (user_id, member_id, trait, starts_on, source)
    values (p_uid, v_member, v_trait, coalesce(v_starts, current_date), v_source)
    returning id into v_row_id;
    v_payload := v_payload || jsonb_build_object('row_id', v_row_id, 'before', null::jsonb,
      'after', (select to_jsonb(t) from public.zad_household_traits t where t.id = v_row_id));
  else
    if v_row.id is null then
      return jsonb_build_object('ok', false, 'reason', 'trait_not_open');
    end if;
    if nullif(btrim(coalesce(v_payload ->> 'ends_on', '')), '') is not null then
      begin
        v_ends := left(btrim(v_payload ->> 'ends_on'), 10)::date;
      exception when others then
        return jsonb_build_object('ok', false, 'reason', 'trait_date_invalid');
      end;
    end if;
    v_ends := coalesce(v_ends, greatest(current_date, v_row.starts_on));
    if v_ends < v_row.starts_on then
      return jsonb_build_object('ok', false, 'reason', 'trait_date_invalid');
    end if;
    update public.zad_household_traits set ends_on = v_ends where id = v_row.id;
    v_row_id := v_row.id;
    v_payload := v_payload || jsonb_build_object('row_id', v_row_id, 'before', to_jsonb(v_row),
      'after', (select to_jsonb(t) from public.zad_household_traits t where t.id = v_row_id));
  end if;

  return jsonb_build_object('ok', true, 'row_id', v_row_id, 'payload', v_payload);
end;
$fn$;

