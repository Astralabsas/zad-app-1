-- E33 7.8 (القارئ): نوع سمة جديد context_rhythm في zad_household_twin: متوسط الصرف اليومي في الويك إند قصاد باقي
-- الأسبوع، وفي الأيام الممطرة قصاد الجافة (فين الطقس موجود بس، ومابيتخمنش). بقواعد من غير موديل من zad_events.context
-- (20261216000000). حد أدنى ٨ أيام صرف في كل جنب خلال ٩٠ يوم وفرق ٣٠٪ على الأقل، وإلا مفيش سمة. بيذبل بـlast_seen/cycle_days
-- وليه «ليه» و«غلط» (٣٠ يوم + تراجع) زي باقي الأنواع. الصحة والتحويلات والقاصر ومساحة «حاجتي أنا» برّه.
--   * قرار المالك ٢٠٢٦-١٢-٠٦: مفيش ختم «مين في البيت» على الأحداث (وجود بالغ تاني على حدث حد تاني خطر خصوصية).
--   * نسخة 20261209000100 من الكاتب والعرض + النوع. المستهلك: memory_screen (zad_my_all_*) وسطر واحد في بلوك العقل
--     (zad_member_trait_inferred، لصاحب الحساب نفسه بس).

alter table public.zad_household_twin drop constraint if exists zad_household_twin_trait_check;
alter table public.zad_household_twin add constraint zad_household_twin_trait_check
  check (trait in ('staple', 'consumption', 'weekly_rhythm', 'season_rhythm', 'commitment', 'transport', 'spend_pattern',
                   'context_rhythm'));

create or replace function public.zad_twin_write_traits(p_user uuid, p_traits text[], p_rows jsonb)
returns void
language plpgsql
security definer
set search_path = public
as $fn$
declare
  v_rows jsonb := p_rows;
begin
  if p_user is null or p_traits is null or v_rows is null or jsonb_typeof(v_rows) <> 'array'
     or not p_traits <@ array['consumption', 'weekly_rhythm', 'season_rhythm', 'commitment', 'transport', 'spend_pattern', 'context_rhythm']
     or exists (select 1 from jsonb_array_elements(v_rows) r
                 where not coalesce(r ->> 'trait' = any (p_traits), false)
                    or r -> 'value' ->> 'last_seen' is null or r -> 'value' ->> 'cycle_days' is null) then
    raise exception 'bad_rows';
  end if;
  if public.zad_is_minor_user(p_user) then
    v_rows := '[]'::jsonb;
  end if;
  delete from public.zad_household_twin t
   where t.user_id = p_user and t.member_id is null and t.trait = any (p_traits) and t.user_override is null
     and t.wrong_times = 0
     and not exists (select 1 from jsonb_array_elements(v_rows) r where r ->> 'trait' = t.trait and r ->> 'key' = t.key);
  insert into public.zad_household_twin as t (user_id, trait, key, value, evidence_count, window_days, confidence)
  select p_user, r ->> 'trait', r ->> 'key', r -> 'value', (r ->> 'evidence_count')::integer,
         (r ->> 'window_days')::integer, (r ->> 'confidence')::numeric
    from jsonb_array_elements(v_rows) r
  on conflict (user_id, member_id, trait, key) do update
    set value = excluded.value, evidence_count = excluded.evidence_count, window_days = excluded.window_days,
        confidence = excluded.confidence, computed_at = now();
end;
$fn$;
revoke all on function public.zad_twin_write_traits(uuid, text[], jsonb) from public, anon, authenticated;
grant execute on function public.zad_twin_write_traits(uuid, text[], jsonb) to service_role;

-- النسخ القديمة من التطبيق مابتعرفش الأنواع الجديدة (وبتقع عليها): بتفضل تقرا من غيرها.
create or replace view public.zad_my_traits with (security_invoker = true) as
select * from public.zad_my_all_traits where trait not in ('spend_pattern', 'context_rhythm');
create or replace view public.zad_my_muted_traits with (security_invoker = true) as
select * from public.zad_my_all_muted_traits where trait not in ('spend_pattern', 'context_rhythm');

create or replace function public.zad_member_trait_inferred(p_user uuid, p_member uuid)
returns table (trait_key text, kind text, source text, data jsonb, evidence integer, window_days integer, seen date)
language sql stable security definer set search_path = public, pg_temp as $$
  with tx as (
    select t.category, nullif(btrim(t.merchant_name), '') as merchant, t.created_at
      from public.zad_transactions t
     where t.user_id = p_user and t.is_expense and coalesce(t.txn_kind, 'expense') = 'expense'
       and nullif(btrim(t.for_person), '') is null -- صرف على حد تاني مش سمة صاحب الحساب
       and t.created_at >= now() - interval '90 days' and t.created_at <= now()
       and t.category in ('البقالة', 'المطاعم', 'المواصلات', 'الوقود', 'التعليم', 'الترفيه', 'الملابس', 'الاشتراكات')
       and not public.zad_trait_health_text(concat_ws(' ', t.merchant_name, t.title))
  ), spend as (
    select category, count(*)::int as n, max(created_at)::date as seen,
           round(100.0 * count(*) / sum(count(*)) over ())::int as share
      from tx group by category
  ), place as (
    select lower(merchant) as id, max(merchant) as name, count(distinct created_at::date)::int as n,
           max(created_at)::date as seen
      from tx
     where merchant is not null and category in ('المطاعم', 'الترفيه', 'الملابس', 'التعليم')
     group by lower(merchant)
  )
  (select 'spend:' || md5(category), 'spending', 'transactions',
          jsonb_build_object('category', category, 'share_pct', share), n, 90, seen
     from spend where n >= 5 and share >= 30 order by n desc, category limit 2)
  union all
  (select 'place:' || md5(id), 'interest', 'transactions', jsonb_build_object('name', left(name, 60)), n, 90, seen
     from place where n >= 3 order by n desc, id limit 3)
  union all
  (select 'oblig:' || md5(o.id::text), 'commitment', 'obligations',
          jsonb_build_object('title', left(o.title, 80), 'recurrence', o.recurrence), 1, 0, o.created_at::date
     from public.zad_obligations o
    where o.user_id = p_user and o.active and o.confirmed and o.recurrence <> 'once'
      and o.kind in ('rent', 'installment', 'tuition', 'utility') -- debt وother برّه
      and not public.zad_trait_health_text(concat_ws(' ', o.title, o.provider))
    order by o.created_at desc limit 5)
  union all
  (select 'sub:' || md5(s.id::text), 'commitment', 'subscriptions',
          jsonb_build_object('title', left(s.title, 80)), 1, 0, s.created_at::date
     from public.zad_subscriptions s
    where s.user_id = p_user and s.is_active
      and not public.zad_trait_health_text(concat_ws(' ', s.title, s.provider, s.category))
    order by s.created_at desc limit 5)
  union all
  (select 'appt:' || md5(a.id::text), 'appointment', 'appointments',
          jsonb_build_object('title', left(a.title, 80), 'recurrence', a.recurrence), 1, 0, a.updated_at::date
     from public.zad_appointments a
    where a.status = 'upcoming' and a.recurrence <> 'once' and a.kind in ('work', 'errand', 'family', 'personal')
      and not public.zad_trait_health_text(concat_ws(' ', a.title, a.notes))
      and (a.family_member_id = p_member
           or (a.user_id = p_user and nullif(btrim(a.for_person), '') is null
               and (a.family_member_id is null
                    or a.family_member_id in (select f.id from public.family_members f where f.user_id = p_user))))
    order by a.updated_at desc limit 5)
  union all
  -- E33 7.8: إيقاع الصرف بالسياق (الويك إند والمطر). من سمات التوأم، لصاحب الحساب نفسه بس: مش من الفرد
  -- لمنادي تاني (p_user = المنادي)، وبعد الذبول و«غلط» بتاعة التوأم نفسه.
  (select 'ctx:' || t.key, 'context_rhythm', 'twin', t.value, t.evidence_count, t.window_days,
          (t.value ->> 'last_seen')::date
     from public.zad_household_twin t
    where t.user_id = p_user and t.user_id = (select auth.uid()) and t.member_id is null
      and t.trait = 'context_rhythm'
      and public.zad_twin_weight(t.confidence, (t.value ->> 'last_seen')::date, (t.value ->> 'cycle_days')::integer) >= 0.25
      and public.zad_twin_muted_until(t.user_override) is null
    order by t.key limit 2);
$$;
revoke all on function public.zad_member_trait_inferred(uuid, uuid) from public, anon, authenticated, service_role;
