-- «تصدير بياناتي» كان بيسيب رسايل العميل في شات العيلة: اللوب بياخد الجداول اللي فيها user_id من نوع uuid،
-- وchat_messages.sender_id نص = family_members.id. نسخة 20261205200000 + مفتاح chat_messages. Idempotent.

create or replace function public.zad_export_my_data()
returns jsonb
language plpgsql
stable
security definer
set search_path to 'public'
set statement_timeout to '20s'
as $function$
declare
  v_user uuid := auth.uid();
  v_out jsonb := '{}'::jsonb;
  v_rows jsonb;
  v_count int;
  v_cap constant int := 2000;
  v_skip_tables constant text[] := array[
    'dashboard_admins', 'zad_rate_gate', 'zad_turn_gate', 'zad_brain_queue', 'zad_health_daily',
    'zad_device_send_keys', 'zad_fcm_tokens', 'family_typing_status'
  ];
  v_secret_cols constant text[] := array[
    'token', 'purchase_token', 'key_hash', 'fcm_tokens', 'idempotency_key', 'dedupe_hash', 'fuzzy_tokens', 'admin_chat'
  ];
  t record;
begin
  if v_user is null then
    raise exception 'not signed in' using errcode = '42501';
  end if;

  select to_jsonb(u) - v_secret_cols into v_rows from public.zad_users u where u.id = v_user;
  v_out := v_out || jsonb_build_object('zad_users', case when v_rows is null then '[]'::jsonb else jsonb_build_array(v_rows) end);

  for t in
    select c.table_name
      from information_schema.columns c
      join information_schema.tables tb
        on tb.table_schema = c.table_schema and tb.table_name = c.table_name and tb.table_type = 'BASE TABLE'
     where c.table_schema = 'public' and c.column_name = 'user_id' and c.data_type = 'uuid'
       and c.table_name <> all (v_skip_tables)
     order by c.table_name
  loop
    execute format(
      'select coalesce(jsonb_agg(to_jsonb(x) - $2), ''[]''::jsonb), count(*)::int
         from (select * from public.%I where user_id = $1 limit %s) x',
      t.table_name, v_cap + 1)
      into v_rows, v_count
      using v_user, v_secret_cols;
    if v_count > 0 then
      if v_count > v_cap then
        v_rows := v_rows - v_cap;  -- الصف الزيادة كان بس عشان نعرف إنه اتقص
        v_out := v_out || jsonb_build_object('_truncated', coalesce(v_out -> '_truncated', '[]'::jsonb) || to_jsonb(t.table_name));
      end if;
      v_out := v_out || jsonb_build_object(t.table_name, v_rows);
    end if;
  end loop;

  select coalesce(jsonb_agg(r), '[]'::jsonb) into v_rows from (
    select jsonb_build_object('text', f.body, 'created_at', f.created_at) as r
      from public.zad_member_trait_facts f where f.subject_user_id = v_user and f.user_id <> v_user
    union all
    select jsonb_build_object('trait_key', w.trait_key, 'verdict', w.verdict, 'decided_at', w.decided_at)
      from public.zad_member_trait_verdicts w where w.subject_user_id = v_user and w.user_id <> v_user
    limit 2000
  ) q;
  if jsonb_array_length(v_rows) > 0 then
    v_out := v_out || jsonb_build_object('member_traits_about_me', v_rows);
  end if;

  -- شات العيلة: sender_id نص (صف عضويته، أو رقم الحساب في القديم) فاللوب فوق مابيشوفوش. رسايله هو بس.
  -- reactions وأصوات التصويت بتاعة غيره مش بياناته.
  select coalesce(jsonb_agg(q.r order by q.at desc), '[]'::jsonb), count(*)::int into v_rows, v_count from (
    select c.created_at as at, jsonb_build_object(
             'id', c.id, 'family_id', c.family_id, 'message', c.message, 'message_type', c.message_type,
             'metadata', case when c.message_type is distinct from 'POLL' then c.metadata end,
             'voice_url', c.voice_url, 'created_at', c.created_at) as r
      from public.chat_messages c
     where c.sender_id = v_user::text
        or c.sender_id in (select f.id::text from public.family_members f where f.user_id = v_user)
     order by c.created_at desc
     limit v_cap + 1
  ) q;
  if v_count > 0 then
    if v_count > v_cap then
      v_rows := v_rows - v_cap;
      v_out := v_out || jsonb_build_object('_truncated', coalesce(v_out -> '_truncated', '[]'::jsonb) || to_jsonb('chat_messages'::text));
    end if;
    v_out := v_out || jsonb_build_object('chat_messages', v_rows);
  end if;

  return jsonb_build_object(
    'exported_at', now(),
    'user_id', v_user,
    'row_cap_per_table', v_cap,
    'data', v_out
  );
end;
$function$;

revoke all on function public.zad_export_my_data() from public, anon;
grant execute on function public.zad_export_my_data() to authenticated;
