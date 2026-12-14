-- خطة ٣.١٠: ذاكرة القرارات ونتايجها. «معايا مبلغ أشتري دهب؟» ترد بوضعه + تجارب مجهولة من الجمهور.
--
-- بنوسّع zad_decision_log (الشريحة ٢٦) بدل جدول جديد: kind (نوع القرار) ونتيجته (gained/lost/neutral وقيمتها).
-- الصلاحيات زي ما هي: العميل بيقرا ويمسح صفوفه بس، والكتابة من السيرفر. مفيش قراية عيلة جديدة.
--
-- zad_crowd_decision_outcomes(kind): نسب النتايج بس، لو ٣ بيوت مختلفة على الأقل (عيلة = بيت، آخر قرار لكل بيت)
-- ومن zad_crowd_allowed (القاصر واللي قفل المشاركة برا). مابيرجعش user_id ولا مبلغ ولا اسم. service_role بس.
-- الرجوع: revert (الأعمدة اختيارية، والدالة جديدة).

alter table public.zad_decision_log
  add column if not exists kind text check (kind in ('gold', 'invest', 'save', 'other')),
  add column if not exists result text check (result in ('gained', 'lost', 'neutral')),
  add column if not exists result_value numeric,
  add column if not exists result_at timestamptz;

create index if not exists zad_decision_log_kind_result
  on public.zad_decision_log (kind) where result is not null;

create or replace function public.zad_crowd_decision_outcomes(p_kind text)
returns table (homes int, gained int, lost int, neutral int)
language sql
stable
security definer
set search_path = public, pg_temp
as $$
  with latest as (
    select distinct on (home) home, result
    from (
      select coalesce((select m.family_id::text from public.family_members m where m.user_id = d.user_id limit 1),
                      d.user_id::text) as home,
             d.result, d.decided_at
      from public.zad_decision_log d
      where d.kind = p_kind and d.result is not null and public.zad_crowd_allowed(d.user_id)
    ) x
    order by home, decided_at desc
  )
  select count(*)::int,
         (count(*) filter (where result = 'gained'))::int,
         (count(*) filter (where result = 'lost'))::int,
         (count(*) filter (where result = 'neutral'))::int
  from latest
  having count(*) >= 3;
$$;
revoke all on function public.zad_crowd_decision_outcomes(text) from public, anon, authenticated;
grant execute on function public.zad_crowd_decision_outcomes(text) to service_role;
