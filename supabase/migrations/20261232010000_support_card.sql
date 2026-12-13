-- plan 1.18: بطاقة العميل الكاملة في /support. نفس دالة 20261107123000 + الاسم والمدينة واللغة والتوقيت والعيلة وآخر رسالة شات.
-- مفيش فلوس ولا مشتريات. service_role بس زي ما كانت.
create or replace function public.zad_support_lookup(p_admin_chat bigint, p_query text)
returns jsonb
language plpgsql
security definer
set search_path to 'public'
as $$
declare
  v_user uuid := public.zad_support_resolve(p_query);
  v jsonb;
begin
  insert into zad_support_access_log (admin_chat, user_id, action, query)
  values (p_admin_chat, v_user, 'lookup', left(btrim(coalesce(p_query, '')), 120));
  if v_user is null then
    return jsonb_build_object('found', false);
  end if;

  select jsonb_build_object(
    'found', true,
    'user_id', v_user,
    'created_at', u.created_at,
    'country', u.country,
    'name', u.name,
    'currency', u.currency,
    'ui_language', u.ui_language,
    'timezone', u.timezone,
    'city', (select c.city from zad_user_city c where c.user_id = v_user),
    'last_chat', (select max(created_at) from zad_chat_turns where user_id = v_user),
    'family', (select jsonb_build_object('role', m.role,
                 'members', (select count(*) from family_members x where x.family_id = m.family_id),
                 'admin', (select a.alias from family_members a where a.family_id = m.family_id and a.role = 'admin' order by a.created_at limit 1))
                 from family_members m where m.user_id = v_user and m.family_id is not null order by m.created_at limit 1),
    'tier', e.tier,
    'tier_expires_at', e.tier_expires_at,
    'chat_left', e.chat_left,
    'scan_left', e.scan_left,
    'last_open', (select max(at) from zad_product_events where user_id = v_user and name = 'app_open'),
    'last_event', (select max(at) from zad_product_events where user_id = v_user),
    'bank_last', (select name from zad_product_events where user_id = v_user and name like 'bank.%' order by at desc limit 1),
    'bank_last_at', (select max(at) from zad_product_events where user_id = v_user and name like 'bank.%'),
    'telegram', exists (select 1 from telegram_bindings where user_id = v_user and bound_at is not null),
    'brain_failed_7d', coalesce((
      select jsonb_object_agg(kind, n) from (
        select public.zad_problem_kind(coalesce(error, '')) as kind, count(*) as n
          from zad_brain_runs
         where user_id = v_user and status = 'failed' and started_at >= now() - interval '7 days'
         group by 1) k), '{}'::jsonb),
    'brain_runs_7d', (select count(*) from zad_brain_runs where user_id = v_user and started_at >= now() - interval '7 days'),
    'tickets', coalesce((
      select jsonb_agg(jsonb_build_object('at', created_at, 'subject', left(coalesce(subject, ''), 80), 'status', status)
                       order by created_at desc)
        from (select * from zad_support_tickets where user_id = v_user order by created_at desc limit 3) t), '[]'::jsonb)
  ) into v
  from zad_users u left join zad_entitlements e on e.user_id = u.id
  where u.id = v_user;
  return v;
end;
$$;
revoke all on function public.zad_support_lookup(bigint, text) from public, anon, authenticated;
grant execute on function public.zad_support_lookup(bigint, text) to service_role;
