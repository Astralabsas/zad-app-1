-- E33 7.1: العقل يقرا سمات أفراد البيت بنفس قواعد الخصوصية بتاعة zad_member_traits.
--
-- العقل بينادي بمفتاح service_role (مفيش JWT للعميل)، فالغلاف ده بيحط هوية صاحب اللفة في claims الترانزاكشن
-- (زي zad_agent_undo_service) وبينادي zad_member_traits نفسها لكل فرد في عيلته. مفيش قاعدة خصوصية هنا:
-- اللي الدالة بترفضه أو بتخبيه (قاصر، قبل الموافقة، «غلط») مابيرجعش. من غير عيلة = مصفوفة فاضية.
-- service_role بس. Idempotent.

create or replace function public.zad_member_traits_for_brain(p_user uuid)
returns jsonb
language plpgsql
security definer
set search_path to 'public'
as $function$
declare
  v_claims text := current_setting('request.jwt.claims', true);
  v_sub text := current_setting('request.jwt.claim.sub', true);
  v_out jsonb := '[]'::jsonb;
  v_one jsonb;
  m record;
begin
  if p_user is null or not exists (select 1 from public.family_members where user_id = p_user) then
    return v_out;
  end if;
  perform set_config('request.jwt.claims', jsonb_build_object('sub', p_user, 'role', 'service_role')::text, true);
  perform set_config('request.jwt.claim.sub', p_user::text, true);
  for m in
    select null::uuid as id, null::text as name, true as is_me
    union all
    (select f.id, f.alias, false
       from public.family_members f
      where f.user_id is distinct from p_user
        and f.family_id in (select x.family_id from public.family_members x where x.user_id = p_user)
      order by f.created_at, f.id
      limit 12)
  loop
    v_one := public.zad_member_traits(m.id);
    if coalesce((v_one ->> 'ok')::boolean, false)
       and jsonb_array_length(v_one -> 'facts') + jsonb_array_length(v_one -> 'traits') > 0 then
      v_out := v_out || jsonb_build_array(jsonb_build_object(
        'is_me', m.is_me, 'name', m.name, 'facts', v_one -> 'facts', 'traits', v_one -> 'traits'));
    end if;
  end loop;
  perform set_config('request.jwt.claims', coalesce(v_claims, ''), true);
  perform set_config('request.jwt.claim.sub', coalesce(v_sub, ''), true);
  return v_out;
end;
$function$;

revoke all on function public.zad_member_traits_for_brain(uuid) from public, anon, authenticated;
grant execute on function public.zad_member_traits_for_brain(uuid) to service_role;
