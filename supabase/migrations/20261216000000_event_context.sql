-- E33 7.8: كل حدث في zad_events بياخد ختم بسياقه وقت التسجيل: يوم الأسبوع، الساعة المحلية، ويكند، مسافر، والطقس.
-- بقواعد مش بموديل. من غير أي إحداثيات أو اسم مكان في الختم. الطقس من الكاش بس (مفيش نداء شبكة)، ولو مش موجود
-- مايتخمنش. فشل الختم عمره ما يوقّع الكتابة في الباب.

alter table public.zad_events add column if not exists context jsonb
  check (context is null or jsonb_typeof(context) = 'object');

comment on column public.zad_events.context is
  'سياق الحدث (E33 7.8): dow 0=الأحد، hour، weekend، travelling، weather{max,min,rain_mm}. من غير مكان.';

create or replace function public.zad_events_stamp_context()
returns trigger
language plpgsql
security definer
set search_path = public
as $fn$
declare
  v_user record;
  v_country text;
  v_local timestamp;
  v_dow int;
  v_travelling boolean;
  v_day jsonb;
  v_ctx jsonb;
begin
  new.context := null;
  begin
    select country, travel_country, last_lat, last_lon, last_location_at into v_user
      from public.zad_users where id = new.user_id;
    if not found then
      return new;
    end if;
    v_travelling := nullif(btrim(v_user.travel_country), '') is not null;
    v_country := upper(coalesce(nullif(btrim(v_user.travel_country), ''), v_user.country, ''));
    v_local := new.occurred_at at time zone public.zad_market_timezone(v_country);
    v_dow := extract(dow from v_local)::int;
    v_ctx := jsonb_build_object(
      'dow', v_dow,
      'hour', extract(hour from v_local)::int,
      -- الإمارات وتركيا: السبت والأحد. الباقي (مصر والسعودية والكويت وقطر): الجمعة والسبت.
      'weekend', case when v_country in ('AE', 'TR') then v_dow in (6, 0) else v_dow in (5, 6) end,
      'travelling', v_travelling);

    -- نفس مفتاح الكاش اللي zad-brain بيكتبه (weather.ts: homePointFrom ثم placeKey)، ونفس شرط حداثة النقطة.
    if not v_travelling and v_user.last_lat is not null and v_user.last_lon is not null
       and v_user.last_location_at > now() - interval '30 days' then
      select d.value into v_day
        from public.zad_weather_cache w, jsonb_array_elements(w.days) d
       where w.place_key = round(v_user.last_lat::numeric, 1)::numeric(8, 2)::text || ','
                        || round(v_user.last_lon::numeric, 1)::numeric(8, 2)::text
         and d.value ->> 'date' = to_char(v_local, 'YYYY-MM-DD')
       limit 1;
      if v_day is not null then
        v_ctx := v_ctx || jsonb_build_object('weather', jsonb_strip_nulls(jsonb_build_object(
          'max', v_day -> 'max', 'min', v_day -> 'min', 'rain_mm', v_day -> 'rain_mm')));
      end if;
    end if;
    new.context := v_ctx;
  exception when others then
    new.context := null;
  end;
  return new;
end;
$fn$;
revoke all on function public.zad_events_stamp_context() from public, anon, authenticated;

drop trigger if exists zad_events_stamp_context on public.zad_events;
create trigger zad_events_stamp_context
  before insert on public.zad_events
  for each row execute function public.zad_events_stamp_context();
