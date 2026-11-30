-- E24.1d — zad_family_partners ترجّع كمان household_role من zad_customer_profile (left join: الصف مش مضمون).
-- بيخلّي «ماما/بابا/مراتي/جوزي» تتطابق على دور الفرد في البيت مش على family_members.role (admin/member) بس.
-- الـreturn type اتغير فلازم drop الأول. نفس الصلاحيات: service_role بس.

drop function if exists public.zad_family_partners(uuid);
create function public.zad_family_partners(p_user uuid)
returns table (user_id uuid, member_id uuid, alias text, role text, chat_id bigint, household_role text)
language sql stable security definer set search_path = public as $$
  select distinct on (fm.user_id)
         fm.user_id, fm.id as member_id, fm.alias, fm.role,
         (select b.chat_id from public.telegram_bindings b
           where b.user_id = fm.user_id and b.bound_at is not null and b.chat_id is not null
           order by b.bound_at desc limit 1) as chat_id,
         p.household_role
    from public.family_members fm
    left join public.zad_customer_profile p on p.user_id = fm.user_id
   where p_user is not null
     and fm.user_id is not null
     and fm.user_id <> p_user
     and fm.family_id in (select m.family_id from public.family_members m where m.user_id = p_user)
   order by fm.user_id, fm.created_at;
$$;
revoke all on function public.zad_family_partners(uuid) from public, anon, authenticated;
grant execute on function public.zad_family_partners(uuid) to service_role;
