-- The wardrobe's second shelf, and seeds that take longer to gather (item 58b).
--
-- Ten new items, sold for seeds only: no Play product exists for them, so
-- play_product and usd_price stay null and verify-purchase cannot grant them
-- by name. zad_companion_buy already sells anything with a seed_price.
--
-- Earning is slower from now on. Balances, the ledger and what is owned are not
-- touched, and no existing price changes: nobody loses anything already earned.
--   level up        50 -> 30
--   day's missions  30 -> 15
--   streak 7/30/100/365   100/300/1000/3000 -> 60/200/700/2000
--   games, a day    60 -> 30
--   unchanged: welcome back 10, invites 200/100, the Play seed packs.
--
-- The two functions below are 20261012070000's zad_companion_award and
-- 20261116050000's zad_game_reward with only those numbers changed.

insert into public.zad_companion_items
  (id, kind, name_ar, unlock, unlock_value, season, seed_price, play_product, usd_price, sort) values
  ('tamra',         'persona',    'تمرة',          'seeds',  null, null,       8000,  null, null, 8),
  ('rumman',        'persona',    'رمانة',         'seeds',  null, null,       9000,  null, null, 9),
  ('ghayma',        'persona',    'غيمة',          'seeds',  null, null,       10000, null, null, 9),
  ('round_glasses', 'outfit',     'نضارة مدورة',   'seeds',  null, null,       700,   null, null, 15),
  ('bow_tie',       'outfit',     'ببيونة',        'seeds',  null, null,       900,   null, null, 16),
  ('headphones',    'outfit',     'سماعات',        'seeds',  null, null,       1500,  null, null, 17),
  ('crown',         'outfit',     'تاج',           'seeds',  null, null,       4000,  null, null, 18),
  ('sea',           'background', 'البحر',         'seeds',  null, null,       1200,  null, null, 26),
  ('desert',        'background', 'غروب الصحرا',   'seeds',  null, null,       1800,  null, null, 27),
  ('space',         'background', 'الفضا',         'seeds',  null, null,       3000,  null, null, 28)
on conflict (id) do update set
  kind = excluded.kind, name_ar = excluded.name_ar, unlock = excluded.unlock,
  unlock_value = excluded.unlock_value, season = excluded.season, seed_price = excluded.seed_price,
  play_product = excluded.play_product, usd_price = excluded.usd_price, sort = excluded.sort;

create or replace function public.zad_companion_award(p_user uuid, p_source text, p_ref text, p_xp int)
returns int language plpgsql security definer set search_path = public as $$
declare
  v public.zad_companion;
  v_day date;
  v_cap int;
  v_used int;
  v_xp int;
  v_id bigint;
  v_before int;
  v_after int;
  v_streak int;
begin
  if p_user is null or p_xp <= 0 then return 0; end if;
  v := public.zad_companion_ensure(p_user);
  v_day := public.zad_companion_today(p_user);
  v_cap := case p_source when 'log' then 80 when 'scan' then 60 when 'pantry' then 20
                         when 'streak' then 25 else 100000 end;
  select coalesce(sum(xp), 0) into v_used from public.zad_companion_ledger
   where user_id = p_user and day = v_day and source = p_source;
  v_xp := least(p_xp, v_cap - v_used);
  -- Capped out still counts as having done the habit today (the missions read it),
  -- so the row lands with 0 XP rather than not at all.
  v_xp := greatest(v_xp, 0);
  insert into public.zad_companion_ledger (user_id, source, ref, day, xp)
  values (p_user, p_source, p_ref, v_day, v_xp)
  on conflict (user_id, source, ref) do nothing
  returning id into v_id;
  if v_id is null then return 0; end if;

  v_before := public.zad_companion_level(v.xp);
  update public.zad_companion set xp = xp + v_xp, updated_at = now()
   where user_id = p_user returning * into v;
  v_after := public.zad_companion_level(v.xp);
  for l in v_before + 1 .. v_after loop
    perform public.zad_companion_seed(p_user, 'level', l::text, 30);
  end loop;

  -- A day of logging (by hand or from a receipt) keeps the streak.
  if p_source in ('log', 'scan') and v.streak_day is distinct from v_day then
    v_streak := case when v.streak_day = v_day - 1 then v.streak + 1 else 1 end;
    update public.zad_companion
       set streak = v_streak, streak_day = v_day, best_streak = greatest(best_streak, v_streak)
     where user_id = p_user;
    perform public.zad_companion_award(p_user, 'streak', v_day::text, 25);
    if v_streak in (7, 30, 100, 365) then
      perform public.zad_companion_seed(p_user, 'streak_milestone', v_streak::text,
        case v_streak when 7 then 60 when 30 then 200 when 100 then 700 else 2000 end);
    end if;
  end if;

  -- تحدي الأسبوع: ٥ أيام فيها تسجيل من ٧ (الأسبوع بيبدأ السبت بيوم سوق العميل) = +١٠٠ XP مرة.
  if p_source in ('log', 'scan')
     and (select count(distinct day) from public.zad_companion_ledger
           where user_id = p_user and source in ('log', 'scan')
             and day >= public.zad_companion_week_start(v_day) and day <= v_day) >= 5 then
    perform public.zad_companion_award(p_user, 'challenge', public.zad_companion_week_start(v_day)::text, 100);
  end if;

  -- مهام اليوم: سجّل، حدّث البيت، صوّر فاتورة.
  if p_source in ('log', 'scan', 'pantry')
     and (select count(distinct source) from public.zad_companion_ledger
           where user_id = p_user and day = v_day and source in ('log', 'scan', 'pantry')) = 3 then
    perform public.zad_companion_seed(p_user, 'missions', v_day::text, 15);
  end if;
  return v_xp;
end;
$$;

create or replace function public.zad_game_reward(p_game text, p_score int, p_doubled boolean default false)
returns jsonb
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  c_daily_cap constant int := 30;
  c_round_cap constant int := 10;
  v_user uuid := auth.uid();
  v_divisor int;
  v_max int;
  v_day date;
  v_base int;
  v_used int;
  v_rounds int;
  v_granted int := 0;
  v_extra int := 0;
  v_doubled boolean := false;
  v_tx text;
  v_remaining int;
  v_round_at timestamptz;
  v_round_seeds int;
begin
  if v_user is null then
    raise exception 'not_authenticated' using errcode = '28000';
  end if;

  select d, m into v_divisor, v_max from (values
    ('ball', 10, 8), ('zado_run', 50, 10), ('zado_sort', 5, 8), ('star_catch', 5, 8), ('tasbih_garden', 33, 6)
  ) as g(game, d, m) where g.game = p_game;
  if v_divisor is null then
    raise exception 'unknown_game' using errcode = '22023';
  end if;
  if p_score is null or p_score < 0 or p_score > 1000000 then
    raise exception 'bad_score' using errcode = '22023';
  end if;

  -- طلبين متوازيين لنفس الحساب مايعدّوش السقف: واحد ورا التاني.
  perform pg_advisory_xact_lock(hashtextextended('zad_game_reward:' || v_user::text, 0));

  perform public.zad_companion_ensure(v_user);
  v_day := public.zad_companion_today(v_user);

  -- إنجاز زادو ران: على النتيجة، مش على البذور (الشارة ماليهاش بذور).
  if p_game = 'zado_run' and p_score >= 300 then
    perform public.zad_grant_achievement(v_user, 'zado_run_300');
  end if;

  select coalesce(sum(seeds), 0) into v_used from public.zad_companion_ledger
   where user_id = v_user and day = v_day and source in ('game', 'game_double');

  if coalesce(p_doubled, false) then
    -- المضاعفة عمرها ما بتفتح جولة: بتضاعف آخر جولة للمنادي في نفس اللعبة (عمرها أقل من ١٠ دقايق)،
    -- ومرة واحدة بس للجولة الواحدة.
    select l.created_at, l.seeds into v_round_at, v_round_seeds from public.zad_companion_ledger l
     where l.user_id = v_user and l.source = 'game' and l.ref like p_game || ':%'
       and l.created_at > now() - interval '10 minutes'
     order by l.created_at desc, l.id desc limit 1;
    if v_round_at is not null
       and not exists (select 1 from public.zad_companion_ledger d
                        where d.user_id = v_user and d.source = 'game_double' and d.created_at >= v_round_at) then
      select r.transaction_id into v_tx from public.zad_ad_ssv_receipts r
       where r.user_id = v_user and r.created_at > now() - interval '10 minutes'
         and not exists (select 1 from public.zad_companion_ledger l
                          where l.user_id = v_user and l.source = 'game_double' and l.ref = r.transaction_id)
       order by r.created_at desc limit 1;
      v_extra := least(v_round_seeds, c_daily_cap - v_used);
      if v_tx is not null and v_extra > 0 then
        v_doubled := public.zad_companion_seed(v_user, 'game_double', v_tx, v_extra);
        if not v_doubled then v_extra := 0; end if;
      else
        v_extra := 0;
      end if;
    end if;
  else
    v_base := least(v_max, p_score / v_divisor);
    select count(*) into v_rounds from public.zad_companion_ledger
     where user_id = v_user and day = v_day and source = 'game' and ref like p_game || ':%';
    if v_base > 0 and v_rounds < c_round_cap and v_used < c_daily_cap then
      v_granted := least(v_base, c_daily_cap - v_used);
      perform public.zad_companion_seed(v_user, 'game', p_game || ':' || gen_random_uuid()::text, v_granted);
    end if;
  end if;

  v_remaining := greatest(c_daily_cap - (v_used + v_granted + v_extra), 0);
  return jsonb_build_object(
    'granted', v_granted + v_extra,
    'base', v_granted,
    'doubled', v_doubled,
    'remaining_today', v_remaining,
    'daily_cap', c_daily_cap
  );
end;
$$;

revoke execute on function public.zad_companion_award(uuid, text, text, int) from public, anon, authenticated;
revoke all on function public.zad_game_reward(text, int, boolean) from public, anon;
grant execute on function public.zad_game_reward(text, int, boolean) to authenticated, service_role;
