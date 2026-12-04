-- F4: «ارجع فيه» من تليجرام.
--
-- zad_agent_undo بياخد صاحب الطلب من auth.uid()، والبوت بينادي بمفتاح service_role (مفيش JWT للعميل).
-- الغلاف ده بيحط هوية صاحب الربط في claims الترانزاكشن، وبينادي نفس الدالة (نفس فحص الملكية والترتيب
-- والسجل)، وبيرجّع الـclaims زي ما كانت. من غير p_action_id مفيش تراجع: الزرار بيقول أنهي فعل بالظبط.
-- service_role بس. Idempotent.

create or replace function public.zad_agent_undo_service(p_user uuid, p_action_id uuid)
returns jsonb
language plpgsql
security definer
set search_path to 'public'
as $function$
declare
  v_claims text := current_setting('request.jwt.claims', true);
  v_sub text := current_setting('request.jwt.claim.sub', true);
  v_res jsonb;
begin
  if p_user is null or p_action_id is null then
    return jsonb_build_object('ok', false, 'error', 'bad_request');
  end if;
  perform set_config('request.jwt.claims', jsonb_build_object('sub', p_user, 'role', 'service_role')::text, true);
  perform set_config('request.jwt.claim.sub', p_user::text, true);
  v_res := public.zad_agent_undo(p_action_id);
  perform set_config('request.jwt.claims', coalesce(v_claims, ''), true);
  perform set_config('request.jwt.claim.sub', coalesce(v_sub, ''), true);
  return v_res;
end;
$function$;

revoke all on function public.zad_agent_undo_service(uuid, uuid) from public, anon, authenticated;
grant execute on function public.zad_agent_undo_service(uuid, uuid) to service_role;
