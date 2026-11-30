-- E24.1a — شركاء العيلة للتوجيه المباشر (docs/agent/E24_PHASE1_SPEC.md).
-- ١) نطاق `pantry` في موافقات العيلة: فحص مخزون الشريك لازم موافقة صاحبه (نفس نمط medicines/spending/tasks/location).
-- ٢) zad_family_partners(p_user): أعضاء نفس العيلة غير p_user، مع chat_id تليجرام لو متربط. للسيرفر بس (service_role).
-- مفيش جداول جديدة، ومفيش تغيير في zad_family_share_granted (الشرط الإضافي بتاع `location` بس).

alter table public.zad_family_shares drop constraint if exists zad_family_shares_scope_check;
alter table public.zad_family_shares
  add constraint zad_family_shares_scope_check
  check (scope in ('medicines', 'spending', 'tasks', 'location', 'pantry'));

create or replace function public.zad_family_partners(p_user uuid)
returns table (user_id uuid, member_id uuid, alias text, role text, chat_id bigint)
language sql stable security definer set search_path = public as $$
  select distinct on (fm.user_id)
         fm.user_id, fm.id as member_id, fm.alias, fm.role,
         (select b.chat_id from public.telegram_bindings b
           where b.user_id = fm.user_id and b.bound_at is not null and b.chat_id is not null
           order by b.bound_at desc limit 1) as chat_id
    from public.family_members fm
   where p_user is not null
     and fm.user_id is not null
     and fm.user_id <> p_user
     and fm.family_id in (select m.family_id from public.family_members m where m.user_id = p_user)
   order by fm.user_id, fm.created_at;
$$;
revoke all on function public.zad_family_partners(uuid) from public, anon, authenticated;
grant execute on function public.zad_family_partners(uuid) to service_role;
