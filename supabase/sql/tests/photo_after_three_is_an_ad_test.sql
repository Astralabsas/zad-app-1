-- Three free photos a day, then one for each ad (20261234181000). Runs after text_ai_allowance_test.sql (it builds the tables and the
-- ad functions), 20261228000000, 20261234010000 and the migration itself, twice.
\set ON_ERROR_STOP on

select set_config('request.jwt.claims', '{"role":"service_role"}', false);
alter table public.zad_rate_gate alter column day set default current_date;

create or replace function pg_temp.two_hours_later(u uuid) returns void language sql as $$
  update public.zad_entitlements set media_reset_at = now() - interval '1 second' where user_id = u $$;
create or replace function pg_temp.photos(u uuid) returns int language sql as $$
  select (public.zad_entitlement_status(u) ->> 'images_left')::int $$;
create or replace function pg_temp.snap(u uuid) returns text language sql as $$
  select case when c ->> 'allowed' = 'true' then case when c ->> 'free_photo' = 'true' then 'free' else 'ad' end else c ->> 'reason' end
    from public.zad_entitlement_consume(u, 'scan') c $$;
create or replace function pg_temp.ad(u uuid) returns boolean language plpgsql as $$
begin
  update public.zad_ad_grants set granted_at = granted_at - interval '2 minutes' where user_id = u;
  return (public.zad_ad_reward_grant(u, 'scan') ->> 'granted')::boolean;
end $$;

begin;
do $$
declare
  u uuid := gen_random_uuid();
  early uuid := gen_random_uuid();
  paid uuid := gen_random_uuid();
begin
  assert not has_function_privilege('authenticated', 'public.zad_free_photos_left(uuid)', 'execute'), 'customers can read it';
  assert to_regprocedure('public.zad_free_photo_take(uuid,int,boolean)') is null, 'the second gate is gone';
  insert into auth.users (id) values (u), (early), (paid);
  insert into public.zad_entitlements (user_id, tier, chat_left, cycle_reset_at) values (paid, 'plus', 100, now() + interval '9 days');

  -- Two now, one after two hours: three in the day, and the number on the screen never promises more.
  assert pg_temp.photos(u) = 2, 'two to start with';
  assert pg_temp.snap(u) = 'free' and pg_temp.snap(u) = 'free', 'the first two';
  assert pg_temp.snap(u) = 'image_cycle_cap', 'the third waits two hours';
  perform pg_temp.two_hours_later(u);
  assert pg_temp.photos(u) = 1, format('one is left today, not %s', pg_temp.photos(u));
  assert pg_temp.snap(u) = 'free', 'the third';
  perform pg_temp.two_hours_later(u);
  assert pg_temp.photos(u) = 0 and pg_temp.snap(u) = 'image_day_cap', 'the day is used up';

  -- From here every ad is one photo, as many times as he likes.
  for i in 1 .. 4 loop
    assert pg_temp.ad(u), format('ad %s', i);
    assert pg_temp.photos(u) = 1, format('ad %s shows its photo', i);
    assert pg_temp.snap(u) = 'ad', format('photo %s is paid for by its ad', i);
    assert pg_temp.snap(u) = 'image_day_cap', format('and only one, %s', i);
  end loop;
  assert (select day_count from public.zad_rate_gate where user_id = u and bucket = 'photo_free') = 3, 'ads are not counted in the three';

  -- An ad's photo that is not used yet stays through the refill.
  assert pg_temp.ad(u);
  perform pg_temp.two_hours_later(u);
  assert pg_temp.photos(u) = 1 and pg_temp.snap(u) = 'ad', 'kept';
  -- The photo could not be read: it goes back, and is still his after the refill.
  perform public.zad_entitlement_refund(u, 'scan');
  perform pg_temp.two_hours_later(u);
  assert pg_temp.photos(u) = 1, 'given back';

  -- A new day in his own country starts over.
  update public.zad_rate_gate set day = day - 1 where user_id = u and bucket = 'photo_free';
  perform pg_temp.two_hours_later(u);
  assert pg_temp.photos(u) = 3, format('two new and the one from the ad, not %s', pg_temp.photos(u));

  -- An ad watched early: the free ones go first, and the third free one is still his later.
  assert pg_temp.photos(early) = 2 and pg_temp.ad(early) and pg_temp.photos(early) = 3, 'two and one';
  assert pg_temp.snap(early) = 'free' and pg_temp.snap(early) = 'free' and pg_temp.snap(early) = 'ad', 'free first';
  perform pg_temp.two_hours_later(early);
  assert pg_temp.snap(early) = 'free', 'the third free one';
  -- A free photo that could not be read is not one of the three.
  perform public.zad_entitlement_refund(early, 'scan'), public.zad_free_photo_refund(early);
  assert pg_temp.photos(early) = 1 and public.zad_free_photos_left(early) = 1, 'not counted';

  -- A subscriber is outside all of this.
  for i in 1 .. 5 loop
    assert (public.zad_entitlement_consume(paid, 'scan') ->> 'allowed')::boolean, 'paid';
  end loop;
  assert not exists (select 1 from public.zad_rate_gate where user_id = paid), 'a subscriber is not counted';
end $$;
rollback;
\echo photo_after_three_is_an_ad_test: all checks passed
