-- بند ٢٨ (قرار المالك: «ممنوع الخصم المزدوج»): نفس الطلب أو نفس الفاتورة مايتخصمش من رصيد العميل مرتين.
--
-- قبلها كل طلب HTTP كان بيخصم: السيرفر يخلّص القراية والرد يضيع في النت، والعميل يدوس «جرّب تاني» بنفس الصورة
-- أو نفس الرسالة، فيتخصم تاني. المفتاح بيجي من الفنكشن (المسح والصوت: بصمة المحتوى نفسه؛ الشات: معرف الرسالة من
-- التطبيق + بصمة نصها)، والقرار هنا ذرّي:
--   * أول مرة: zad_entitlement_consume + صف في دفتر الطاقة (20261127121500) + صف المفتاح.
--   * نفس المفتاح وخصمه لسه قايم (open أو done): مسموح من غير خصم (already_charged).
--   * خصمه اتّرجع (الطلب فشل): يتخصم من جديد، فالصافي محاولة واحدة.
--   * حد ١٠ إعادات للمفتاح الواحد: بعدها رفض من غير خصم (مفتاح بيتعاد للأبد = شغل موديل ببلاش).
-- المنح لـservice_role بس: العميل مابيختارش مفتاح بنفسه من غير ما الفنكشن تربطه بالمحتوى.

create table if not exists public.zad_request_charges (
  user_id uuid not null references auth.users (id) on delete cascade,
  request_key text not null check (char_length(request_key) between 1 and 200),
  kind text not null,
  ledger_id uuid not null,
  replays int not null default 0,
  charged_at timestamptz not null default now(),
  primary key (user_id, request_key)
);
create index if not exists zad_request_charges_age on public.zad_request_charges (charged_at);
alter table public.zad_request_charges enable row level security;
revoke all on table public.zad_request_charges from public, anon, authenticated;
grant all on table public.zad_request_charges to service_role;

create or replace function public.zad_charge_once(
  p_user uuid, p_key text, p_kind text, p_tz text default 'UTC', p_ttl interval default '24 hours')
returns jsonb
language plpgsql
security definer
set search_path to 'public'
as $$
declare
  v_row public.zad_request_charges%rowtype;
  v_status text;
  r jsonb;
  v_ledger uuid;
begin
  if p_user is null or p_key is null or char_length(p_key) not between 1 and 200 then
    return jsonb_build_object('allowed', false, 'reason', 'bad_request_key');
  end if;
  -- طلبين بنفس المفتاح في نفس اللحظة: التاني يستنى الأول ويشوف خصمه.
  perform pg_advisory_xact_lock(hashtextextended(p_user::text || ':' || p_key, 28));

  select * into v_row from public.zad_request_charges
   where user_id = p_user and request_key = p_key and charged_at > now() - p_ttl;
  if found then
    select status into v_status from public.zad_energy_ledger where id = v_row.ledger_id;
    if v_status in ('open', 'done') then
      if v_row.replays >= 10 then
        return jsonb_build_object('allowed', false, 'reason', 'retry_limit');
      end if;
      update public.zad_request_charges set replays = replays + 1 where user_id = p_user and request_key = p_key;
      return jsonb_build_object('allowed', true, 'reason', 'already_charged', 'charge_id', v_row.ledger_id);
    end if;
  end if;

  r := public.zad_entitlement_consume(p_user, p_kind, p_tz);
  -- 'quota' بس معناها إن فيه خصم حصل؛ الباقي (رفض، unlimited، media_pass…) مابيتسجلش.
  if r ->> 'allowed' is distinct from 'true' or r ->> 'reason' is distinct from 'quota' then
    return r;
  end if;
  v_ledger := public.zad_energy_open(p_user, p_kind);
  insert into public.zad_request_charges (user_id, request_key, kind, ledger_id)
  values (p_user, p_key, p_kind, v_ledger)
  on conflict (user_id, request_key) do update
    set kind = excluded.kind, ledger_id = excluded.ledger_id, replays = 0, charged_at = now();
  return r || jsonb_build_object('charge_id', v_ledger);
end $$;

revoke all on function public.zad_charge_once(uuid, text, text, text, interval) from public, anon, authenticated;
grant execute on function public.zad_charge_once(uuid, text, text, text, interval) to service_role;

do $$ begin
  if exists (select 1 from pg_namespace where nspname = 'cron') then
    perform cron.unschedule('request-charges-clean') where exists (select 1 from cron.job where jobname = 'request-charges-clean');
    perform cron.schedule('request-charges-clean', '23 3 * * *',
      $cron$ delete from public.zad_request_charges where charged_at < now() - interval '8 days' $cron$);
  end if;
end $$;
