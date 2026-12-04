-- بند ٢٨ (20261206200000_charge_once): إعادة نفس الطلب = خصم واحد. Scratch only.
--   psql < supabase/sql/tests/scratch_scaffold.sql
--   psql < supabase/sql/tests/two_hour_quota_ad_ladder_test.sql   (بيبني الأرصدة الحقيقية)
--   psql < supabase/migrations/20261127121500_energy_settlement.sql
--   psql < supabase/migrations/20261206200000_charge_once.sql     (مرتين: idempotent)
--   psql < supabase/sql/tests/charge_once_test.sql
\set ON_ERROR_STOP on

do $$ begin
  if exists (select 1 from pg_namespace where nspname in ('storage', 'supabase_functions', 'realtime')) then
    raise exception 'scratch database only — this is a real Supabase database';
  end if;
end $$;

begin;
select set_config('request.jwt.claims', '{"role":"service_role"}', true);
do $$
declare
  u uuid := gen_random_uuid();
  paid uuid := gen_random_uuid();
  r jsonb; first jsonb; before int; i int;
begin
  insert into auth.users (id) values (u), (paid);
  insert into public.zad_users (id) values (u), (paid) on conflict do nothing;
  insert into public.zad_entitlements (user_id, tier, scan_left, chat_left, cycle_reset_at)
  values (u, 'free', 2, 20, now() + interval '1 hour'),
         (paid, 'plus', 0, 100, now() + interval '1 month');

  assert not has_function_privilege('authenticated', 'public.zad_charge_once(uuid,text,text,text,interval)', 'execute'), 'customers charge';
  assert not has_table_privilege('authenticated', 'public.zad_request_charges', 'select'), 'customers read keys';

  -- الفاتورة نفسها مرتين: صورة واحدة من الرصيد
  first := public.zad_charge_once(u, 'scan:invoice-1', 'scan');
  assert first ->> 'reason' = 'quota' and first ->> 'charge_id' is not null, first::text;
  perform public.zad_energy_done((first ->> 'charge_id')::uuid);
  r := public.zad_charge_once(u, 'scan:invoice-1', 'scan');
  assert r ->> 'allowed' = 'true' and r ->> 'reason' = 'already_charged', r::text;
  assert r ->> 'charge_id' = first ->> 'charge_id', 'replay lost the ledger row';
  assert (select scan_left from public.zad_entitlements where user_id = u) = 1, 'same invoice charged twice';

  -- المدفوع: القراية بمحاولتين، وإعادتها مابتخصمش تاني
  perform public.zad_charge_once(paid, 'scan:invoice-1', 'scan');
  perform public.zad_charge_once(paid, 'scan:invoice-1', 'scan');
  assert (select chat_left from public.zad_entitlements where user_id = paid) = 98, 'paid scan charged twice';

  -- الإعادة وأول خصم لسه open (الطلب الأول لسه شغال): برضه واحد
  perform public.zad_charge_once(u, 'chat:m1', 'chat');
  perform public.zad_charge_once(u, 'chat:m1', 'chat');
  assert (select chat_left from public.zad_entitlements where user_id = u) = 19, 'in-flight retry charged';

  -- فشل واتّرجع، وبعدين إعادة: خصم جديد، والصافي واحد
  r := public.zad_charge_once(u, 'chat:m2', 'chat');
  assert public.zad_energy_refund((r ->> 'charge_id')::uuid, 'function'), 'refund';
  assert (select chat_left from public.zad_entitlements where user_id = u) = 19, 'not refunded';
  r := public.zad_charge_once(u, 'chat:m2', 'chat');
  assert r ->> 'reason' = 'quota', 'retry after refund was free: ' || r::text;
  assert (select chat_left from public.zad_entitlements where user_id = u) = 18, 'net charge is not one';

  -- طلب تاني (مفتاح تاني) بيتخصم عادي
  perform public.zad_charge_once(u, 'chat:m3', 'chat');
  assert (select chat_left from public.zad_entitlements where user_id = u) = 17, 'new request not charged';

  -- آخر محاولة اتصرفت على الطلب: إعادته مسموحة والرصيد صفر، وطلب جديد مرفوض ومابيتسجلش
  perform public.zad_charge_once(u, 'scan:invoice-2', 'scan');
  assert (select scan_left from public.zad_entitlements where user_id = u) = 0, 'second invoice';
  assert public.zad_charge_once(u, 'scan:invoice-2', 'scan') ->> 'allowed' = 'true', 'retry refused at zero';
  r := public.zad_charge_once(u, 'scan:invoice-3', 'scan');
  assert r ->> 'allowed' = 'false', 'charged from empty';
  assert not exists (select 1 from public.zad_request_charges where user_id = u and request_key = 'scan:invoice-3'), 'refusal remembered';

  -- مفتاح بيتعاد من غير آخر: بعد ١٠ رفض من غير خصم
  for i in 1..9 loop perform public.zad_charge_once(u, 'chat:m1', 'chat'); end loop;
  r := public.zad_charge_once(u, 'chat:m1', 'chat');
  assert r ->> 'reason' = 'retry_limit' and r ->> 'allowed' = 'false', r::text;
  assert (select chat_left from public.zad_entitlements where user_id = u) = 17, 'retry cap charged';

  -- بعد المدة المفتاح بيتحسب طلب جديد
  update public.zad_request_charges set charged_at = now() - interval '25 hours' where user_id = u and request_key = 'chat:m3';
  assert public.zad_charge_once(u, 'chat:m3', 'chat') ->> 'reason' = 'quota', 'expired key still free';

  -- نفس المفتاح لحساب تاني: خصمه هو
  assert public.zad_charge_once(paid, 'chat:m1', 'chat') ->> 'reason' = 'quota', 'key shared between accounts';

  assert public.zad_charge_once(u, '', 'chat') ->> 'reason' = 'bad_request_key', 'empty key';
end $$;
rollback;
\echo charge_once_test: all checks passed
