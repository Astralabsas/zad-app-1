-- «صوّر الدوا أو الروشتة» (طلب المالك ٢٠٢٦-١٢-٠٦). بيانات صحة: موافقة صريحة قبل أول مسح، والصورة مابتتخزنش.
--
--   * zad_medicine_scan_consent: صف = وافق على قراية صور الدوا والروشتة. الطفل مايوافقش ومايمسحش.
--   * zad_medicine_crowd_optins: «شارك سعر الدوا مع الجيران» مقفولة افتراضياً (منفصلة عن موافقة المسح وعن رادار الصيدليات).
--   * zad_medicine_crowd_reports: دوا + سعر + منطقة (مدينة) + يوم. الـuser_id محفوظ في الجدول للسيرفر بس (المسح وعدّ البيوت)
--     ومابيرجعش أبداً في أي قراية. الأرضية في SQL: max(٣ بيوت الأساسية، ٥) = ٥ بيوت مختلفة، وبعد شيل الشاذ.
--   * zad_saved_prescriptions: النص المستخرج بس، ولو العميل داس «احفظ». مفيش صورة.
--   * مش من zad_commit_intent (زي zad_set_crowd_sharing والرادار): الباب كان هيكتب حدث باسم صاحبه في الخط الزمني.
--   * الدوا الحساس (zad_sensitive_medicine) والاسم الشخصي مابيتشاركوش.

create table if not exists public.zad_medicine_scan_consent (
  user_id uuid primary key references auth.users(id) on delete cascade,
  consented_at timestamptz not null default now()
);
create table if not exists public.zad_medicine_crowd_optins (
  user_id uuid primary key references auth.users(id) on delete cascade,
  opted_in_at timestamptz not null default now()
);
create table if not exists public.zad_medicine_crowd_reports (
  id bigint generated always as identity primary key,
  user_id uuid not null references auth.users(id) on delete cascade,
  name_key text not null check (char_length(name_key) between 3 and 80),
  name text not null check (char_length(name) between 3 and 80),
  price numeric not null check (price > 0 and price < 100000),
  currency text not null check (char_length(currency) between 1 and 8),
  area_key text not null check (char_length(area_key) between 1 and 60),
  day date not null default (now() at time zone 'utc')::date,
  unique (user_id, name_key, day)
);
create index if not exists zad_medicine_crowd_reports_lookup on public.zad_medicine_crowd_reports (name_key, area_key, day desc);
create table if not exists public.zad_saved_prescriptions (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  lines jsonb not null check (jsonb_typeof(lines) = 'array' and jsonb_array_length(lines) between 1 and 30),
  created_at timestamptz not null default now()
);
create index if not exists zad_saved_prescriptions_user on public.zad_saved_prescriptions (user_id, created_at desc);

alter table public.zad_medicine_scan_consent enable row level security;
alter table public.zad_medicine_crowd_optins enable row level security;
alter table public.zad_medicine_crowd_reports enable row level security;
alter table public.zad_saved_prescriptions enable row level security;
revoke all on public.zad_medicine_scan_consent, public.zad_medicine_crowd_optins, public.zad_medicine_crowd_reports,
  public.zad_saved_prescriptions from public, anon, authenticated;
grant all on public.zad_medicine_scan_consent, public.zad_medicine_crowd_optins, public.zad_medicine_crowd_reports,
  public.zad_saved_prescriptions to service_role;
-- النص المحفوظ بتاع صاحبه: يقراه ويمسحه. الكتابة من الدالة بس.
grant select, delete on public.zad_saved_prescriptions to authenticated;
drop policy if exists zad_saved_prescriptions_own on public.zad_saved_prescriptions;
create policy zad_saved_prescriptions_own on public.zad_saved_prescriptions
  for all to authenticated using ((select auth.uid()) = user_id) with check ((select auth.uid()) = user_id);

-- ── الحالة والموافقات ────────────────────────────────────────────────────────
create or replace function public.zad_medicine_scan_state()
returns jsonb language plpgsql stable security definer set search_path = public, pg_temp as $$
declare v_me uuid := auth.uid(); v_child boolean;
begin
  if v_me is null then raise exception 'authentication required' using errcode = '42501'; end if;
  v_child := private.zad_radar_is_child(v_me);
  return jsonb_build_object(
    'allowed', not v_child,
    'consented', not v_child and exists (select 1 from public.zad_medicine_scan_consent c where c.user_id = v_me),
    'crowd_share', not v_child and exists (select 1 from public.zad_medicine_crowd_optins o where o.user_id = v_me));
end;
$$;
revoke all on function public.zad_medicine_scan_state() from public, anon;
grant execute on function public.zad_medicine_scan_state() to authenticated;

-- بترجع القيمة اللي اتحفظت فعلاً. سحب الموافقة بيقفل المشاركة كمان.
create or replace function public.zad_set_medicine_scan_consent(p_on boolean)
returns boolean language plpgsql security definer set search_path = public, pg_temp as $$
declare v_me uuid := auth.uid();
begin
  if v_me is null then raise exception 'authentication required' using errcode = '42501'; end if;
  if p_on is null then raise exception 'p_on is required' using errcode = '22004'; end if;
  if p_on and not private.zad_radar_is_child(v_me) then
    insert into public.zad_medicine_scan_consent (user_id) values (v_me) on conflict (user_id) do nothing;
    return true;
  end if;
  delete from public.zad_medicine_scan_consent where user_id = v_me;
  delete from public.zad_medicine_crowd_optins where user_id = v_me;
  return false;
end;
$$;
revoke all on function public.zad_set_medicine_scan_consent(boolean) from public, anon;
grant execute on function public.zad_set_medicine_scan_consent(boolean) to authenticated;

create or replace function public.zad_set_medicine_crowd_share(p_on boolean)
returns boolean language plpgsql security definer set search_path = public, pg_temp as $$
declare v_me uuid := auth.uid();
begin
  if v_me is null then raise exception 'authentication required' using errcode = '42501'; end if;
  if p_on is null then raise exception 'p_on is required' using errcode = '22004'; end if;
  if p_on and not private.zad_radar_is_child(v_me)
     and exists (select 1 from public.zad_medicine_scan_consent c where c.user_id = v_me) then
    insert into public.zad_medicine_crowd_optins (user_id) values (v_me) on conflict (user_id) do nothing;
    return true;
  end if;
  delete from public.zad_medicine_crowd_optins where user_id = v_me;
  return false;
end;
$$;
revoke all on function public.zad_set_medicine_crowd_share(boolean) from public, anon;
grant execute on function public.zad_set_medicine_crowd_share(boolean) to authenticated;

-- حارس الـedge (zad-core-intelligence): من غير موافقة أو لحساب طفل مفيش قراية صورة.
create or replace function public.zad_medicine_scan_ok(p_user uuid)
returns boolean language sql stable security definer set search_path = public, pg_temp as $$
  select p_user is not null
     and exists (select 1 from public.zad_medicine_scan_consent c where c.user_id = p_user)
     and not private.zad_radar_is_child(p_user);
$$;
revoke all on function public.zad_medicine_scan_ok(uuid) from public, anon, authenticated;
grant execute on function public.zad_medicine_scan_ok(uuid) to service_role;

-- ── الكتابة (بلاغ سعر) ──────────────────────────────────────────────────────
create or replace function private.zad_medicine_report_add(
  p_user uuid, p_name text, p_price numeric, p_currency text, p_city text, p_at timestamptz)
returns text language plpgsql security definer set search_path = public, pg_temp as $$
declare
  v_name text := left(nullif(btrim(regexp_replace(coalesce(p_name, ''), '\s+', ' ', 'g')), ''), 80);
  v_key text; v_area text;
begin
  if p_user is null or v_name is null or length(v_name) < 3 or p_price is null or p_price <= 0 or p_price >= 100000
     or nullif(btrim(coalesce(p_currency, '')), '') is null then
    return 'bad_input';
  end if;
  if not exists (select 1 from public.zad_medicine_crowd_optins o where o.user_id = p_user)
     or not public.zad_medicine_scan_ok(p_user) then
    return 'not_sharing';
  end if;
  if public.zad_sensitive_medicine(v_name) then return 'sensitive'; end if;
  if private.zad_radar_personal(v_name) then return 'personal'; end if;
  if exists (select 1 from public.zad_pharmacy_items i
              where i.user_id = p_user and lower(btrim(i.name)) = lower(v_name)
                and (i.is_private or public.zad_sensitive_medicine(i.name, i.category))) then
    return 'private';
  end if;
  v_key := btrim(private.zad_radar_text(v_name));
  v_area := btrim(private.zad_radar_text(p_city));
  if v_area = '' then return 'no_city'; end if;
  insert into public.zad_medicine_crowd_reports (user_id, name_key, name, price, currency, area_key, day)
  values (p_user, v_key, v_name, round(p_price, 2), upper(left(btrim(p_currency), 8)), v_area,
          (least(coalesce(p_at, now()), now()) at time zone 'utc')::date)
  on conflict (user_id, name_key, day) do nothing;
  return 'ok';
end;
$$;

-- من الفاتورة: محل صيدلية بس، والمدينة من «ملفي»، وفي السفر مفيش بلاغ. السعر = سعر العلبة (سعر السطر ÷ العدد).
create or replace function private.zad_medicine_reports_from_purchase(
  p_user uuid, p_store text, p_source text, p_lines jsonb, p_at timestamptz)
returns void language plpgsql security definer set search_path = public, pg_temp as $$
declare v_city text; v_currency text; v_line jsonb; v_qty numeric; v_price numeric;
begin
  if not exists (select 1 from public.zad_medicine_crowd_optins o where o.user_id = p_user) then return; end if;
  if coalesce(p_source, '') <> 'pharmacy'
     and private.zad_radar_text(coalesce(p_store, '')) !~
       ' ((ال)?(صيدليه|صيدليات|صيدلي|عزبي|نهدي)|pharmacy|pharmacies|pharma|eczane|nahdi|ezaby) ' then
    return;
  end if;
  if exists (select 1 from public.zad_users u
              where u.id = p_user and u.travel_country is not null
                and u.travel_country is distinct from upper(btrim(coalesce(u.country, '')))) then
    return;
  end if;
  select nullif(btrim(cp.city), '') into v_city from public.zad_customer_profile cp where cp.user_id = p_user;
  select nullif(btrim(u.currency), '') into v_currency from public.zad_users u where u.id = p_user;
  if v_city is null or v_currency is null then return; end if;
  for v_line in select value from jsonb_array_elements(coalesce(p_lines, '[]'::jsonb)) limit 30 loop
    continue when v_line ->> 'to' is distinct from 'pharmacy';
    begin
      v_qty := greatest(1, coalesce((v_line ->> 'quantity')::numeric, 1));
      v_price := (v_line ->> 'price')::numeric / v_qty;
    exception when others then
      continue;
    end;
    perform private.zad_medicine_report_add(p_user, v_line ->> 'name', v_price, v_currency, v_city, p_at);
  end loop;
end;
$$;
revoke all on function private.zad_medicine_report_add(uuid, text, numeric, text, text, timestamptz) from public, anon, authenticated, service_role;
revoke all on function private.zad_medicine_reports_from_purchase(uuid, text, text, jsonb, timestamptz) from public, anon, authenticated, service_role;

-- باب الشرا: بعد ما الشرا اتكتب (جنب إشارات الرادار، نفس الـbegin/exception). فشلها مايوقعش الشرا.
do $migrate$
declare
  v_def text;
  v_anchor constant text := 'perform private.zad_pharmacy_signals_from_purchase(p_user, v_store, v_source, v_lines, v_at);';
begin
  select pg_get_functiondef('private.zad_record_purchase_impl(uuid, jsonb)'::regprocedure) into v_def;
  if position('zad_medicine_reports_from_purchase' in v_def) > 0 then return; end if;
  if (length(v_def) - length(replace(v_def, v_anchor, ''))) / length(v_anchor) <> 1 then
    raise exception 'medicine scan: radar anchor not found exactly once';
  end if;
  execute replace(v_def, v_anchor,
    v_anchor || E'\n    perform private.zad_medicine_reports_from_purchase(p_user, v_store, v_source, v_lines, v_at);');
end
$migrate$;

-- ── القراية: سعري، وسعر الجيران فوق الأرضية ────────────────────────────────
-- own_last: آخر شرا ليا للدوا ده (سعر العلبة + اليوم). crowd: من بلاغات موافقين بس، نفس المدينة والعملة، آخر ٩٠ يوم،
-- بعد شيل الشاذ (فوق ٣ أضعاف الوسيط أو تحت تلته)، وبس لو ≥٥ بيوت مختلفة (العيلة = بيت). تحت الأرضية: null.
-- مابيرجعش هوية ولا عنوان ولا مين: عدد وتاريخ آخر بلاغ ووسيط وأقل وأعلى.
create or replace function public.zad_medicine_price_info(p_name text)
returns jsonb language plpgsql stable security definer set search_path = public, pg_temp as $$
declare
  v_me uuid := auth.uid();
  v_key text := btrim(private.zad_radar_text(p_name));
  v_own jsonb; v_crowd jsonb; v_city text; v_currency text;
  c_floor constant int := greatest(3, 5);
begin
  if v_me is null then raise exception 'authentication required' using errcode = '42501'; end if;
  if length(v_key) < 3 or private.zad_radar_is_child(v_me)
     or not exists (select 1 from public.zad_medicine_scan_consent c where c.user_id = v_me) then
    return jsonb_build_object('own_last', null, 'crowd', null);
  end if;

  select jsonb_build_object('price', round(x.unit, 2), 'date', x.d) into v_own
    from (
      select (l.value ->> 'price')::numeric / greatest(1, coalesce(nullif(l.value ->> 'quantity', '')::numeric, 1)) as unit,
             (p.created_at at time zone 'utc')::date as d
        from public.zad_purchases p
        cross join lateral jsonb_array_elements(p.lines) l
       where p.user_id = v_me
         and btrim(private.zad_radar_text(l.value ->> 'name')) = v_key
         and coalesce(nullif(l.value ->> 'price', '')::numeric, 0) > 0
       order by p.created_at desc limit 1
    ) x;

  select nullif(btrim(cp.city), '') into v_city from public.zad_customer_profile cp where cp.user_id = v_me;
  select nullif(btrim(u.currency), '') into v_currency from public.zad_users u where u.id = v_me;
  if v_city is not null and v_currency is not null and not public.zad_sensitive_medicine(p_name) then
    with recent as (
      select r.price, r.day,
             coalesce((select m.family_id::text from public.family_members m where m.user_id = r.user_id limit 1), r.user_id::text) as home
        from public.zad_medicine_crowd_reports r
       where r.name_key = v_key and r.area_key = btrim(private.zad_radar_text(v_city))
         and r.currency = upper(v_currency) and r.day > (now() at time zone 'utc')::date - 90
    ), med as (select percentile_cont(0.5) within group (order by price) as m from recent),
    kept as (select r.* from recent r, med where r.price <= med.m * 3 and r.price >= med.m / 3)
    select jsonb_build_object('count', count(*), 'median', round(percentile_cont(0.5) within group (order by price)::numeric, 2),
                              'low', min(price), 'high', max(price), 'last_date', max(day), 'currency', upper(v_currency))
      into v_crowd
      from kept
    having count(distinct home) >= c_floor;
  end if;
  return jsonb_build_object('own_last', v_own, 'crowd', v_crowd);
end;
$$;
revoke all on function public.zad_medicine_price_info(text) from public, anon;
grant execute on function public.zad_medicine_price_info(text) to authenticated;

-- «احفظ»: النص المستخرج بس.
create or replace function public.zad_save_prescription(p_lines jsonb)
returns uuid language plpgsql security definer set search_path = public, pg_temp as $$
declare v_me uuid := auth.uid(); v_id uuid; v_clean jsonb;
begin
  if v_me is null then raise exception 'authentication required' using errcode = '42501'; end if;
  if private.zad_radar_is_child(v_me) or not exists (select 1 from public.zad_medicine_scan_consent c where c.user_id = v_me) then
    raise exception 'consent required' using errcode = '42501';
  end if;
  if jsonb_typeof(p_lines) <> 'array' or jsonb_array_length(p_lines) not between 1 and 30 then
    raise exception 'bad lines' using errcode = '22023';
  end if;
  select jsonb_agg(jsonb_build_object(
           'drug', left(l.value ->> 'drug', 80), 'strength', left(l.value ->> 'strength', 40),
           'quantity', left(l.value ->> 'quantity', 40))) into v_clean
    from jsonb_array_elements(p_lines) l;
  insert into public.zad_saved_prescriptions (user_id, lines) values (v_me, v_clean) returning id into v_id;
  return v_id;
end;
$$;
revoke all on function public.zad_save_prescription(jsonb) from public, anon;
grant execute on function public.zad_save_prescription(jsonb) to authenticated;
