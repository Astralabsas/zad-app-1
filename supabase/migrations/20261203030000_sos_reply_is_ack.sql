-- E29 (قرار المالك ٢٠٢٦-١٢-٠٢): رد أي بالغ تاني في شات العيلة بعد SOS = تأكيد، فالتصعيد يقف. للنسخ اللي مالهاش زرار «أكّدت».
--   * الرد: TEXT أو IMAGE أو FILE من بالغ في نفس العيلة، على نداء حد غيره، في ساعتين بعد النداء.
--   * رسايل زاد (sender_id = 'zad_ai') والقاصر ونداء SOS تاني مش رد.

create or replace function public.zad_sos_reply_ack()
returns trigger language plpgsql security definer set search_path = public, pg_temp as $$
begin
  insert into public.zad_sos_acks (message_id, user_id, family_id)
  select s.id, r.user_id, s.family_id
    from public.family_members r
    join public.chat_messages s on s.family_id = r.family_id
   where r.id::text = new.sender_id and r.family_id = new.family_id and r.user_id is not null
     and public.zad_urgent_is_adult(r.user_id)
     and s.message_type = 'SOS' and s.sender_id <> new.sender_id
     and s.created_at <= new.created_at and s.created_at > new.created_at - interval '2 hours'
  on conflict (message_id, user_id) do nothing;
  return null;
end $$;
revoke all on function public.zad_sos_reply_ack() from public, anon, authenticated;

drop trigger if exists zad_chat_sos_reply_ack on public.chat_messages;
create trigger zad_chat_sos_reply_ack
  after insert on public.chat_messages
  for each row
  when (new.message_type in ('TEXT', 'IMAGE', 'FILE'))
  execute function public.zad_sos_reply_ack();
