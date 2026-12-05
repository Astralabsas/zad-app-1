-- بند ٥١ «رادار الصيدليات وتوفر الدوا» (ZAD_E50_GLUCOSE.md + «قرار بند ٥١»).
--
--   * موافقة منفصلة مقفولة افتراضياً. حساب الطفل مابيشاركش.
--   * الإشارة مالهاش صاحب ولا ساعة ولا سعر: صيدلية، مدينة، دوا، أسبوع. وبتظهر بعد ٣ لـ٦ أيام، وبتتمسح بعد ٩٠ يوم.
--   * أدوية حساسة (نفسية، إدمان، أمراض منقولة، خصوبة وإجهاض ومنع حمل) مابتتكتبش خالص.
--   * مش من zad_commit_intent عن قصد: الباب بيكتب كل نية في zad_events، ودي كانت هتبقى خط زمني باسم صاحبها.
--   * Google: مابيتخزنش منه غير place_id. اسم الصيدلية اللي جاي من خرايط (أو من وصول) بيتخزن هاش بس.

-- ── جداول ────────────────────────────────────────────────────────────────
-- صف = موافق. مفيش صف = مابيشاركش.
create table if not exists public.zad_pharmacy_sharing_optins (
  user_id     uuid primary key references auth.users(id) on delete cascade,
  opted_in_at timestamptz not null default now()
);

-- من غير أي عمود شخص. المفتاح نفسه بيمنع التكرار: مفيش عدّاد.
create table if not exists public.zad_pharmacy_signals (
  kind          text not null check (kind in ('sold', 'found', 'open', 'visited')),
  pharmacy_key  text not null,
  city_key      text not null,
  medicine_key  text not null default '',
  week          date not null,
  pharmacy_name text,
  medicine_name text,
  place_id      text,
  visible_on    date not null,
  primary key (kind, pharmacy_key, city_key, medicine_key, week)
);
create index if not exists zad_pharmacy_signals_city on public.zad_pharmacy_signals (city_key, week);

-- حد الإساءة: عدد في الأسبوع بس، من غير إيه ولا فين.
create table if not exists public.zad_pharmacy_signal_rate (
  user_id uuid not null references auth.users(id) on delete cascade,
  week    date not null,
  n       int not null default 0,
  primary key (user_id, week)
);

-- حصة Google المجانية: للتطبيق كله، ولكل حساب.
create table if not exists public.zad_places_quota (
  day    date not null,
  bucket text not null,
  used   int not null default 0,
  primary key (day, bucket)
);
create table if not exists public.zad_places_user_quota (
  user_id uuid not null references auth.users(id) on delete cascade,
  day     date not null,
  bucket  text not null,
  used    int not null default 0,
  primary key (user_id, day, bucket)
);

alter table public.zad_pharmacy_sharing_optins enable row level security;
alter table public.zad_pharmacy_signals enable row level security;
alter table public.zad_pharmacy_signal_rate enable row level security;
alter table public.zad_places_quota enable row level security;
alter table public.zad_places_user_quota enable row level security;
revoke all on public.zad_pharmacy_sharing_optins, public.zad_pharmacy_signals, public.zad_pharmacy_signal_rate,
  public.zad_places_quota, public.zad_places_user_quota from public, anon, authenticated;
grant all on public.zad_pharmacy_sharing_optins, public.zad_pharmacy_signals, public.zad_pharmacy_signal_rate,
  public.zad_places_quota, public.zad_places_user_quota to service_role;

-- ── النص ─────────────────────────────────────────────────────────────────
create or replace function private.zad_radar_text(p_text text)
returns text language sql immutable set search_path = pg_catalog as $$
  select ' ' || btrim(regexp_replace(
    translate(regexp_replace(lower(coalesce(p_text, '')), '[ًٌٍَُِّْـ]', '', 'g'), 'أإآةى', 'اااهي'),
    '[[:space:][:punct:]،؛؟]+', ' ', 'g')) || ' ';
$$;

-- «صيدلية العزبي» = «صيدليات العزبي» = «العزبي». null = مفيش اسم.
create or replace function public.zad_pharmacy_key(p_name text)
returns text language sql immutable set search_path = pg_catalog as $$
  select case when k = '' then null else md5(k) end
    from (select array_to_string(array(
            select case when w like 'ال%' and length(w) > 3 then substr(w, 3) else w end
              from unnest(string_to_array(btrim(private.zad_radar_text(p_name)), ' ')) w
             where w <> ''
               and w !~ '^(ال)?(صيدليه|صيدليات|صيدليت|صيدلي)$'
               and w not in ('pharmacy', 'pharmacies', 'pharma', 'eczane', 'eczanesi', 'the', 'د', 'دكتور', 'dr')
          ), ' ') as k) s;
$$;
revoke all on function public.zad_pharmacy_key(text) from public, anon, authenticated;
grant execute on function public.zad_pharmacy_key(text) to service_role;

-- حساس؟ بالمادة الفعالة وأشهر الأسماء التجارية في مصر والخليج. القايمة مش كاملة بطبيعتها: الزيادة هنا.
create or replace function public.zad_sensitive_medicine(p_name text, p_category text default null)
returns boolean language sql immutable set search_path = pg_catalog as $$
  select private.zad_radar_text(coalesce(p_name, '') || ' ' || coalesce(p_category, '')) ~ (
    ' (و|ب|ل)?(ال)?(' ||
    -- نفسية وأعصاب
    'alprazolam|xanax|zolam|clonazepam|rivotril|apetryl|diazepam|valium|neuril|lorazepam|ativan|bromazepam|lexotanil|calmepam|' ||
    'zolpidem|stilnox|midazolam|phenobarb|sertraline|zoloft|lustral|moodapex|fluoxetine|prozac|philozac|escitalopram|cipralex|' ||
    'citalopram|cipram|paroxetine|seroxat|fluvoxamine|faverin|venlafaxine|effexor|duloxetine|cymbalta|mirtazapine|remeron|' ||
    'amitriptyline|tryptizol|clomipramine|anafranil|imipramine|trazodone|bupropion|wellbutrin|olanzapine|zyprexa|quetiapine|' ||
    'seroquel|risperidone|risperdal|aripiprazole|abilify|haloperidol|clozapine|amisulpride|paliperidone|sulpiride|dogmatil|' ||
    'chlorpromazine|neurazine|lithium|valproate|valproic|depakine|lamotrigine|lamictal|methylphenidate|ritalin|concerta|' ||
    'atomoxetine|strattera|modafinil|buspirone|psychiatr|antidepress|antipsychot|' ||
    -- تحت الرقابة والإدمان
    'tramadol|tramal|contramal|tamol|pregabalin|lyrica|lyrolin|gabapentin|neurontin|morphine|fentanyl|oxycodone|hydrocodone|' ||
    'codeine|pethidine|buprenorphine|suboxone|subutex|methadone|naltrexone|naloxone|disulfiram|antabuse|acamprosate|' ||
    'varenicline|champix|tapentadol|nalbuphine|nalufin|ketamine|trihexyphenidyl|parkinol|carisoprodol|somadril|addiction|' ||
    -- أمراض منقولة
    'tenofovir|emtricitabine|truvada|efavirenz|dolutegravir|abacavir|lamivudine|zidovudine|nevirapine|ritonavir|lopinavir|' ||
    'darunavir|biktarvy|acyclovir|aciclovir|zovirax|valacyclovir|valtrex|famciclovir|imiquimod|aldara|podophyll|sofosbuvir|' ||
    'daclatasvir|hiv|herpes|' ||
    -- خصوبة وإجهاض ومنع حمل وضعف جنسي
    'clomiphene|clomifene|clomid|letrozole|femara|gonal|menogon|follitropin|pregnyl|choriomon|hcg|cetrotide|progesterone|' ||
    'cyclogest|prontogest|duphaston|dydrogesterone|misoprostol|cytotec|misotac|mifepristone|levonorgestrel|contraplan|' ||
    'postinor|yasmin|gynera|cilest|microcept|ethinylestradiol|desogestrel|drospirenone|norethisterone|primolut|contracept|' ||
    'sildenafil|viagra|erec|vigorama|tadalafil|cialis|vardenafil|levitra|dapoxetine|priligy|testosterone|cidoteston|' ||
    'pregnancy|ovulation|' ||
    -- عربي
    'زانكس|ريفوتريل|ترامادول|تامول|ليريكا|بريجابالين|بروزاك|لوسترال|سيبرالكس|كلوميد|سايتوتيك|ميزوتاك|فياجرا|سياليس|' ||
    'منع الحمل|منع حمل|اختبار حمل|تبويض|خصوبه|اجهاض|انتصاب|منشط جنسي|تاخير القذف|نفسي|نفسيه|اكتئاب|مضاد ذهان|منوم|' ||
    'مهدئ|مهدي|ادمان|ايدز|هربس)'
  );
$$;
revoke all on function public.zad_sensitive_medicine(text, text) from public, anon, authenticated;
grant execute on function public.zad_sensitive_medicine(text, text) to service_role;

-- اسم دوا المخزن ممكن يبقى «ضغط ماما»: كلام زي ده مايتشاركش.
create or replace function private.zad_radar_personal(p_name text)
returns boolean language sql immutable set search_path = pg_catalog as $$
  select private.zad_radar_text(p_name) ~
           ' (ماما|بابا|امي|ابويا|ابي|والدتي|والدي|جدو|جدي|تيتا|تيته|جدتي|مراتي|جوزي|زوجتي|زوجي|ابني|بنتي|اخويا|اختي|my|mom|mum|dad|wife|husband|son|daughter|grandma|grandpa) '
      or coalesce(p_name, '') ~ '[0-9٠-٩]{7,}'
      or array_length(string_to_array(btrim(private.zad_radar_text(p_name)), ' '), 1) > 7;
$$;

-- ── الموافقة ──────────────────────────────────────────────────────────────
create or replace function private.zad_radar_is_child(p_who uuid)
returns boolean language sql stable security definer set search_path = public, pg_temp as $$
  select public.zad_is_minor_user(p_who)
      or exists (select 1 from public.family_members where user_id = p_who and member_kind = 'child');
$$;

create or replace function public.zad_pharmacy_sharing()
returns jsonb language plpgsql stable security definer set search_path = public, pg_temp as $$
declare v_me uuid := auth.uid(); v_child boolean;
begin
  if v_me is null then raise exception 'authentication required' using errcode = '42501'; end if;
  v_child := private.zad_radar_is_child(v_me);
  return jsonb_build_object(
    'allowed', not v_child,
    'sharing', not v_child and exists (select 1 from public.zad_pharmacy_sharing_optins o where o.user_id = v_me));
end;
$$;
revoke all on function public.zad_pharmacy_sharing() from public, anon;
grant execute on function public.zad_pharmacy_sharing() to authenticated;

-- بترجع القيمة اللي اتحفظت فعلاً.
create or replace function public.zad_set_pharmacy_sharing(p_on boolean)
returns boolean language plpgsql security definer set search_path = public, pg_temp as $$
declare v_me uuid := auth.uid();
begin
  if v_me is null then raise exception 'authentication required' using errcode = '42501'; end if;
  if p_on is null then raise exception 'p_on is required' using errcode = '22004'; end if;
  if p_on and not private.zad_radar_is_child(v_me) then
    insert into public.zad_pharmacy_sharing_optins (user_id) values (v_me) on conflict (user_id) do nothing;
    return true;
  end if;
  delete from public.zad_pharmacy_sharing_optins where user_id = v_me;
  return false;
end;
$$;
revoke all on function public.zad_set_pharmacy_sharing(boolean) from public, anon;
grant execute on function public.zad_set_pharmacy_sharing(boolean) to authenticated;

create or replace function public.zad_pharmacy_sharing_service(p_user uuid)
returns boolean language sql stable security definer set search_path = public, pg_temp as $$
  select exists (select 1 from public.zad_pharmacy_sharing_optins o where o.user_id = p_user)
     and not private.zad_radar_is_child(p_user);
$$;
revoke all on function public.zad_pharmacy_sharing_service(uuid) from public, anon, authenticated;
grant execute on function public.zad_pharmacy_sharing_service(uuid) to service_role;

-- ── الكتابة ───────────────────────────────────────────────────────────────
-- p_keep_name = false: الاسم جه من خرايط أو من وصول، يتخزن هاشه بس.
create or replace function private.zad_pharmacy_signal_add(
  p_user uuid, p_kind text, p_pharmacy text, p_place_id text, p_keep_name boolean,
  p_city text, p_medicine text, p_at timestamptz)
returns text language plpgsql security definer set search_path = public, pg_temp as $$
declare
  v_pharmacy text := left(nullif(btrim(regexp_replace(coalesce(p_pharmacy, ''), '\s+', ' ', 'g')), ''), 80);
  v_city text := left(nullif(btrim(regexp_replace(coalesce(p_city, ''), '\s+', ' ', 'g')), ''), 60);
  v_medicine text := left(nullif(btrim(regexp_replace(coalesce(p_medicine, ''), '\s+', ' ', 'g')), ''), 80);
  v_key text;
  v_week date;
  v_this_week date := date_trunc('week', now() at time zone 'utc')::date;
  v_new int;
begin
  if p_user is null or p_kind is null or p_kind not in ('sold', 'found', 'open', 'visited') then
    return 'bad_input';
  end if;
  if not public.zad_pharmacy_sharing_service(p_user) then return 'not_sharing'; end if;
  v_key := public.zad_pharmacy_key(v_pharmacy);
  if v_key is null then return 'bad_input'; end if;
  if v_city is null then return 'no_city'; end if;
  if p_kind in ('sold', 'found') then
    if v_medicine is null or length(v_medicine) < 3 then return 'bad_input'; end if;
    if public.zad_sensitive_medicine(v_medicine) then return 'sensitive'; end if;
    if private.zad_radar_personal(v_medicine) then return 'personal'; end if;
    if exists (select 1 from public.zad_pharmacy_items i
                where i.user_id = p_user and lower(btrim(i.name)) = lower(v_medicine)
                  and (i.is_private or public.zad_sensitive_medicine(i.name, i.category))) then
      return 'private';
    end if;
  else
    v_medicine := null;
  end if;
  v_week := date_trunc('week', least(coalesce(p_at, now()), now()) at time zone 'utc')::date;
  if v_week < v_this_week - 84 then return 'too_old'; end if;

  insert into public.zad_pharmacy_signal_rate as r (user_id, week, n) values (p_user, v_this_week, 1)
  on conflict (user_id, week) do update set n = r.n + 1 where r.n < 40
  returning r.n into v_new;
  if v_new is null then return 'rate_limited'; end if;

  insert into public.zad_pharmacy_signals
    (kind, pharmacy_key, city_key, medicine_key, week, pharmacy_name, medicine_name, place_id, visible_on)
  values (
    p_kind, v_key, btrim(private.zad_radar_text(v_city)),
    coalesce(btrim(private.zad_radar_text(v_medicine)), ''), v_week,
    case when coalesce(p_keep_name, false) then v_pharmacy end, v_medicine,
    left(nullif(btrim(coalesce(p_place_id, '')), ''), 200),
    (now() at time zone 'utc')::date + 3 + floor(random() * 4)::int)
  on conflict (kind, pharmacy_key, city_key, medicine_key, week) do update
    set pharmacy_name = coalesce(public.zad_pharmacy_signals.pharmacy_name, excluded.pharmacy_name),
        place_id = coalesce(public.zad_pharmacy_signals.place_id, excluded.place_id);

  delete from public.zad_pharmacy_signals where week < v_this_week - 84;
  delete from public.zad_pharmacy_signal_rate where user_id = p_user and week < v_this_week;
  return 'ok';
end;
$$;

-- زرار «لقيتها» ووصول الصيدلية (zad-core-intelligence بس).
create or replace function public.zad_pharmacy_signal_service(
  p_user uuid, p_kind text, p_pharmacy text, p_city text,
  p_medicine text default null, p_place_id text default null, p_keep_name boolean default false)
returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
declare v_reason text;
begin
  if p_kind = 'sold' then
    return jsonb_build_object('ok', false, 'reason', 'bad_input');
  end if;
  v_reason := private.zad_pharmacy_signal_add(
    p_user, p_kind, p_pharmacy, p_place_id, p_keep_name, p_city, p_medicine, now());
  return case when v_reason = 'ok' then jsonb_build_object('ok', true)
              else jsonb_build_object('ok', false, 'reason', v_reason) end;
end;
$$;
revoke all on function public.zad_pharmacy_signal_service(uuid, text, text, text, text, text, boolean) from public, anon, authenticated;
grant execute on function public.zad_pharmacy_signal_service(uuid, text, text, text, text, text, boolean) to service_role;

-- ── من الفاتورة ───────────────────────────────────────────────────────────
-- محل صيدلية بس. المدينة من «ملفي»، ومن غيرها (أو في سفر) مفيش إشارة: مانخمنش.
create or replace function private.zad_pharmacy_signals_from_purchase(
  p_user uuid, p_store text, p_source text, p_lines jsonb, p_at timestamptz)
returns void language plpgsql security definer set search_path = public, pg_temp as $$
declare
  v_city text;
  v_line jsonb;
begin
  if nullif(btrim(coalesce(p_store, '')), '') is null
     or not public.zad_pharmacy_sharing_service(p_user) then
    return;
  end if;
  if coalesce(p_source, '') <> 'pharmacy'
     and private.zad_radar_text(p_store) !~
       ' ((ال)?(صيدليه|صيدليات|صيدلي|عزبي|نهدي)|pharmacy|pharmacies|pharma|eczane|nahdi|ezaby) ' then
    return;
  end if;
  if exists (select 1 from public.zad_users u
              where u.id = p_user and u.travel_country is not null
                and u.travel_country is distinct from upper(btrim(coalesce(u.country, '')))) then
    return;
  end if;
  select nullif(btrim(cp.city), '') into v_city from public.zad_customer_profile cp where cp.user_id = p_user;
  if v_city is null then return; end if;

  for v_line in select value from jsonb_array_elements(coalesce(p_lines, '[]'::jsonb)) limit 30 loop
    continue when v_line ->> 'to' is distinct from 'pharmacy'
      or public.zad_sensitive_medicine(v_line ->> 'name', v_line ->> 'category');
    perform private.zad_pharmacy_signal_add(
      p_user, 'sold', p_store, null, true, v_city, v_line ->> 'name', p_at);
  end loop;
end;
$$;

revoke all on function private.zad_radar_text(text) from public, anon, authenticated;
revoke all on function private.zad_radar_personal(text) from public, anon, authenticated;
revoke all on function private.zad_radar_is_child(uuid) from public, anon, authenticated;
revoke all on function private.zad_pharmacy_signal_add(uuid, text, text, text, boolean, text, text, timestamptz) from public, anon, authenticated, service_role;
revoke all on function private.zad_pharmacy_signals_from_purchase(uuid, text, text, jsonb, timestamptz) from public, anon, authenticated, service_role;

-- باب الشرا: بعد ما الشرا اتكتب. فشلها مايوقعش الشرا.
do $migrate$
declare
  v_def text;
  v_anchor constant text := 'insert into public.zad_purchases (id, user_id, transaction_id, source_type, lines, result)';
begin
  select pg_get_functiondef('private.zad_record_purchase_impl(uuid, jsonb)'::regprocedure) into v_def;
  if position('zad_pharmacy_signals_from_purchase' in v_def) > 0 then return; end if;
  if (length(v_def) - length(replace(v_def, v_anchor, ''))) / length(v_anchor) <> 1 then
    raise exception 'pharmacy radar: purchase anchor not found exactly once';
  end if;
  execute replace(v_def, v_anchor, $new$begin
    perform private.zad_pharmacy_signals_from_purchase(p_user, v_store, v_source, v_lines, v_at);
  exception when others then
    raise warning 'pharmacy radar signal skipped: %', sqlstate;
  end;

  $new$ || v_anchor);
end
$migrate$;

-- ── القراية ───────────────────────────────────────────────────────────────
-- matches: إشارات عن صيدليات القايمة (بالاسم أو place_id). sold: «الدوا ده اتشاف فين» في المدينة.
-- الدوا الحساس مابيتقريش أصلاً (مفيش صف).
create or replace function public.zad_pharmacy_signals_read(
  p_city text, p_names text[], p_place_ids text[] default null, p_medicine text default null)
returns jsonb language plpgsql stable security definer set search_path = public, pg_temp as $$
declare
  v_city text := btrim(private.zad_radar_text(p_city));
  v_medicine text := btrim(private.zad_radar_text(p_medicine));
  v_today date := (now() at time zone 'utc')::date;
  v_matches jsonb;
  v_found jsonb;
begin
  if v_city = '' then
    return jsonb_build_object('matches', '[]'::jsonb, 'medicine', '[]'::jsonb);
  end if;
  if length(v_medicine) < 3 then v_medicine := null; end if;

  select coalesce(jsonb_agg(jsonb_build_object('i', q.i, 'kind', q.kind, 'week', q.week) order by q.i, q.week desc), '[]'::jsonb)
    into v_matches
    from (
      select (n.ord - 1)::int as i, s.kind, max(s.week) as week
        from unnest(coalesce(p_names, '{}'::text[])) with ordinality n(name, ord)
        join public.zad_pharmacy_signals s
          on s.city_key = v_city and s.visible_on <= v_today and s.week >= v_today - 90
         and (s.pharmacy_key = public.zad_pharmacy_key(n.name)
              or (s.place_id is not null and s.place_id = p_place_ids[n.ord]))
       where s.medicine_key = ''
          or (v_medicine is not null and position(v_medicine in s.medicine_key) > 0)
       group by n.ord, s.kind
    ) q;

  select coalesce(jsonb_agg(jsonb_build_object(
           'kind', q.kind, 'pharmacy', q.pharmacy_name, 'week', q.week) order by q.week desc), '[]'::jsonb)
    into v_found
    from (
      select s.kind, s.pharmacy_name, max(s.week) as week
        from public.zad_pharmacy_signals s
       where v_medicine is not null and s.city_key = v_city and s.visible_on <= v_today
         and s.week >= v_today - 90 and s.pharmacy_name is not null
         and position(v_medicine in s.medicine_key) > 0
       group by s.kind, s.pharmacy_name
       order by max(s.week) desc
       limit 10
    ) q;

  return jsonb_build_object('matches', v_matches, 'medicine', v_found);
end;
$$;
revoke all on function public.zad_pharmacy_signals_read(text, text[], text[], text) from public, anon, authenticated;
grant execute on function public.zad_pharmacy_signals_read(text, text[], text[], text) to service_role;

-- ── حصة Google والبحث ─────────────────────────────────────────────────────
-- true = اتخصمت. p_user_limit = null: من غير حد للحساب.
create or replace function public.zad_places_quota_take(
  p_bucket text, p_limit int, p_user uuid default null, p_user_limit int default null)
returns boolean language plpgsql security definer set search_path = public, pg_temp as $$
declare
  v_day date := (now() at time zone 'utc')::date;
  v_used int;
begin
  if p_bucket is null or p_limit is null or p_limit < 1 then return false; end if;
  if p_user is not null and p_user_limit is not null then
    if p_user_limit < 1 then return false; end if;
    insert into public.zad_places_user_quota as q (user_id, day, bucket, used) values (p_user, v_day, p_bucket, 1)
    on conflict (user_id, day, bucket) do update set used = q.used + 1 where q.used < p_user_limit
    returning q.used into v_used;
    if v_used is null then return false; end if;
    delete from public.zad_places_user_quota where user_id = p_user and day < v_day;
    v_used := null;
  end if;
  insert into public.zad_places_quota as q (day, bucket, used) values (v_day, p_bucket, 1)
  on conflict (day, bucket) do update set used = q.used + 1 where q.used < p_limit
  returning q.used into v_used;
  delete from public.zad_places_quota where day < v_day - 30;
  return v_used is not null;
end;
$$;
revoke all on function public.zad_places_quota_take(text, int, uuid, int) from public, anon, authenticated;
grant execute on function public.zad_places_quota_take(text, int, uuid, int) to service_role;

-- ── السفر ─────────────────────────────────────────────────────────────────
-- رحلة بدأت من ٣ أيام وعنده دوا: تذكير واحد للرحلة (zad-pharmacy-shortage).
create or replace function public.zad_travel_medicine_candidates(p_limit int default 200)
returns table (user_id uuid, trip date, sleep_bed text, sleep_wake text, tz text)
language sql stable security definer set search_path = public, pg_temp as $$
  select u.id, (u.travel_since at time zone 'utc')::date, u.sleep_bed::text, u.sleep_wake::text, public.zad_market_timezone(u.travel_country)
    from public.zad_users u
   where u.travel_country is not null and u.travel_since > now() - interval '3 days'
     and exists (select 1 from public.zad_pharmacy_items i where i.user_id = u.id)
     and not private.zad_radar_is_child(u.id)
   order by u.travel_since desc
   limit least(greatest(coalesce(p_limit, 200), 1), 500);
$$;
revoke all on function public.zad_travel_medicine_candidates(int) from public, anon, authenticated;
grant execute on function public.zad_travel_medicine_candidates(int) to service_role;

-- ── الكاش القديم ──────────────────────────────────────────────────────────
-- كان فيه أسماء محلات من Google (شروط Places: place_id بس).
do $$ begin
  if to_regclass('public.ai_response_cache') is not null then
    delete from public.ai_response_cache where cache_key like 'nearby_pois:%';
  end if;
end $$;
