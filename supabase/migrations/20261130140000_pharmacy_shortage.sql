-- E10: تنبيه «دواء قرب يخلص + أقرب صيدلية». الدالة هنا بتقرا بس: مين عنده دوا قرب يخلص، ومنطقته الزمنية، وآخر موقع فريش.
-- الحساب والقرار والإرسال في zad-pharmacy-shortage (إيدج فانكشن بتتندّه من الكرون) فوق _shared/or/pharmacyShortage.ts. من غير جداول جديدة.
-- خصوصية: الصفوف بتتجمّع بـ user_id صاحب الدوا بس، والإشعار بيروح له هو وبس. is_private مابتفتحش لأي حد تاني (مفيش مشاركة عيلة هنا)،
-- ولا الدالة بترجّع for_person ولا family_member_id. الموقع بيتقرّب لـ٣ خانات (≈ ١١٠م، نفس شبكة كاش nearby_pois) ويتبعت بس لو أحدث من ١٤ يوم.
-- التكرار: مستبعد أي دوا اتبعتله إشعار في آخر ٣ أيام (dedupe_key 'pharmacy_short:<item_id>:%')، وsent_today = إشعارات صيدلية آخر ٢٠ ساعة (سقف ١ في اليوم).
-- مرشّح أولي بس: remaining <= ٥ أيام استهلاك (٣ توريد + ٢ أمان = افتراضي shouldReorder). القرار النهائي في TS بنفس pharmacyStock.ts.
--
-- خطوة يدوية للمالك (مرة واحدة): سر الكرون في الـVault باسم zad_pharmacy_shortage_cron_secret، وبنفس القيمة سر الإيدج
-- ZAD_PHARMACY_SHORTAGE_CRON_SECRET. لحد ما يتظبطوا الدالة بترفض ٤٠١ (بتفشل مقفولة). مفتاح جوجل: GOOGLE_PLACES_API_KEY الموجود.

create or replace function public.zad_pharmacy_shortage_candidates(p_limit integer default 500)
returns table (
  user_id uuid,
  tz text,
  sleep_bed text,
  sleep_wake text,
  sent_today integer,
  lat numeric,
  lon numeric,
  items jsonb
)
language plpgsql stable security definer set search_path = public as $$
begin
  return query
  select u.id,
         case when u.country is null then 'UTC' else public.zad_market_timezone(u.country) end,
         u.sleep_bed::text,
         u.sleep_wake::text,
         (select count(*)::int from public.app_notifications n
           where n.user_id = u.id and n.dedupe_key like 'pharmacy\_short:%' and n.created_at > now() - interval '20 hours'),
         case when u.last_lat is not null and u.last_lon is not null and u.last_location_at > now() - interval '14 days'
              then round(u.last_lat::numeric, 3) end,
         case when u.last_lat is not null and u.last_lon is not null and u.last_location_at > now() - interval '14 days'
              then round(u.last_lon::numeric, 3) end,
         m.items
    from public.zad_users u
    cross join lateral (
      select jsonb_agg(jsonb_build_object(
               'id', i.id, 'name', left(btrim(i.name), 80), 'remaining_quantity', i.remaining_quantity,
               'daily_dose_count', i.daily_dose_count, 'units_per_dose', i.units_per_dose) order by i.name) as items
        from public.zad_pharmacy_items i
       where i.user_id = u.id
         and i.remaining_quantity is not null
         and i.daily_dose_count > 0
         and i.remaining_quantity <= i.daily_dose_count * coalesce(nullif(i.units_per_dose, 0), 1) * 5
         and not exists (select 1 from public.app_notifications n
                          where n.user_id = u.id and n.dedupe_key like 'pharmacy\_short:' || i.id::text || ':%'
                            and n.created_at > now() - interval '3 days')
    ) m
   where m.items is not null
   order by u.id
   limit least(greatest(coalesce(p_limit, 500), 1), 2000);
end;
$$;
revoke all on function public.zad_pharmacy_shortage_candidates(integer) from public, anon, authenticated;
grant execute on function public.zad_pharmacy_shortage_candidates(integer) to service_role;

-- كرون يومي ١٦:٠٠ UTC (بعد كرون الريستوك بساعة).
do $do$
begin
  if to_regnamespace('cron') is not null then
    perform cron.unschedule(jobid) from cron.job where jobname = 'zad-pharmacy-shortage-daily';
    perform cron.schedule(
      'zad-pharmacy-shortage-daily',
      '0 16 * * *',
      $cron$
      select net.http_post(
        url := 'https://auuftqncrjsnyylolhbu.supabase.co/functions/v1/zad-pharmacy-shortage',
        headers := jsonb_build_object(
          'X-Pharmacy-Shortage-Cron-Secret', public.zad_cron_secret('zad_pharmacy_shortage_cron_secret'),
          'Content-Type', 'application/json'
        ),
        body := '{}'::jsonb,
        timeout_milliseconds := 55000
      );
      $cron$
    );
  end if;
end
$do$;
