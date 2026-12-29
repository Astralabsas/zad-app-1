-- Way back from 20261234220000_keep_every_talk.sql. Warning: from the next message on, each customer keeps only the last 40 rows.
create or replace function public.zad_chat_turns_trim()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  delete from public.zad_chat_turns
  where user_id = new.user_id
    and id not in (
      select id from public.zad_chat_turns
      where user_id = new.user_id
      order by created_at desc
      limit 40
    );
  return null;
end;
$$;

-- ٤٠ مش ٨: العقل بيقرا ٨، والهامش بيسيب مجال لتصحيح/إعادة قراءة من غير ما
-- الجدول يكبر. after-trigger عشان الصف الجديد يكون داخل العد.
drop trigger if exists trg_chat_turns_trim on public.zad_chat_turns;
create trigger trg_chat_turns_trim
  after insert on public.zad_chat_turns
  for each row execute function public.zad_chat_turns_trim();
revoke execute on function public.zad_chat_turns_trim() from anon, authenticated, public;
