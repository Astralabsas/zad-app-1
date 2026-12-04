-- الدعم في شات الأدمن، والتحويل الحي لموظف (قرار المالك ٤/١٢).
--   - أي تذكرة جديدة (zad-support، أداة open_support_ticket، insert من التطبيق) بتنده zad-telegram-bot?job=support_ticket.
--   - «محادثة مع موظف» = تذكرة live. طول ما هي مفتوحة رسايل العميل بتروح zad_support_messages ومنها للأدمن
--     (تريجر ⇒ job=support_message)، والمساعد ساكت. بتتقفل من الأدمن أو العميل أو بعد ٣ ساعات من غير رسايل.
--   - admin_notified_at / relayed_at: البوت بيحجز قبل الإرسال (مرة واحدة). zad_support_replies: رد الأدمن مرة
--     واحدة لكل رسالة أدمن (تليجرام بيعيد التسليم)؛ جدول سيرفر بس عشان رقم شات الأدمن مايوصلش للعميل.
-- النداءات async ومحمية: فشلها مايوقعش حفظ التذكرة أو الرسالة.

alter table public.zad_support_tickets add column if not exists admin_notified_at timestamptz;
alter table public.zad_support_tickets add column if not exists live boolean not null default false;
alter table public.zad_support_tickets add column if not exists live_channel text check (live_channel in ('app', 'telegram'));
alter table public.zad_support_tickets add column if not exists live_last_at timestamptz;
-- محادثة حية واحدة للحساب.
create unique index if not exists zad_support_tickets_one_live on public.zad_support_tickets (user_id) where live;

create table if not exists public.zad_support_messages (
  id bigint generated always as identity primary key,
  ticket_id uuid not null references public.zad_support_tickets(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  sender text not null check (sender in ('customer', 'agent', 'system')),
  -- العميل: app|telegram. الموظف: admin. system (إغلاق): مين قفل customer|admin|idle|unavailable (مفيش شات أدمن).
  via text not null check (via in ('app', 'telegram', 'admin', 'customer', 'idle', 'unavailable')),
  body text not null check (char_length(body) between 1 and 3500),
  client_key text check (char_length(client_key) <= 80),
  relayed_at timestamptz,
  created_at timestamptz not null default now(),
  unique (ticket_id, client_key)
);
create index if not exists zad_support_messages_user on public.zad_support_messages (user_id, id);
alter table public.zad_support_messages enable row level security;
revoke all on public.zad_support_messages from public, anon, authenticated;
grant select on public.zad_support_messages to authenticated;
drop policy if exists "support messages: own read" on public.zad_support_messages;
create policy "support messages: own read" on public.zad_support_messages
  for select to authenticated using (user_id = auth.uid());

do $$ begin
  if exists (select 1 from pg_publication where pubname = 'supabase_realtime')
     and not exists (select 1 from pg_publication_tables where pubname = 'supabase_realtime' and schemaname = 'public' and tablename = 'zad_support_messages') then
    alter publication supabase_realtime add table public.zad_support_messages;
  end if;
end $$;

create table if not exists public.zad_support_replies (
  id bigint generated always as identity primary key,
  ticket_id uuid not null references public.zad_support_tickets(id) on delete cascade,
  admin_chat bigint not null,
  admin_message_id bigint not null,
  created_at timestamptz not null default now(),
  unique (admin_chat, admin_message_id)
);
create index if not exists zad_support_replies_ticket on public.zad_support_replies (ticket_id);
alter table public.zad_support_replies enable row level security;
revoke all on public.zad_support_replies from public, anon, authenticated;

-- قفل (customer|admin|idle|unavailable). مرة واحدة: المقفولة بترجع ok=false من غير رسالة تانية.
create or replace function public.zad_support_close(p_ticket uuid, p_by text)
returns jsonb language plpgsql security definer set search_path to 'public' as $$
declare v record;
begin
  update zad_support_tickets set live = false where id = p_ticket and live returning user_id, live_channel into v;
  if not found then
    return jsonb_build_object('ok', false, 'reason', 'not_live');
  end if;
  insert into zad_support_messages (ticket_id, user_id, sender, via, body)
  values (p_ticket, v.user_id, 'system', case when p_by in ('customer', 'idle', 'unavailable') then p_by else 'admin' end,
          case p_by
            when 'customer' then 'المحادثة مع موظف الدعم اتقفلت من العميل. مساعد زاد رجع يرد.'
            when 'idle' then 'المحادثة مع موظف الدعم اتقفلت لعدم وجود رسايل. مساعد زاد رجع يرد، ولو لسه محتاج موظف اطلبه تاني.'
            when 'unavailable' then 'مفيش موظف دعم متاح للمحادثة دلوقتي. طلبك اتسجل، ومساعد زاد رجع يرد.'
            else 'موظف الدعم قفل المحادثة. مساعد زاد رجع يرد.'
          end);
  return jsonb_build_object('ok', true, 'user_id', v.user_id, 'channel', v.live_channel);
end $$;

create or replace function public.zad_support_close_stale(p_user uuid default null)
returns int language plpgsql security definer set search_path to 'public' as $$
declare r record; n int := 0;
begin
  for r in select id from zad_support_tickets
            where live and live_last_at < now() - interval '3 hours' and (p_user is null or user_id = p_user)
            for update skip locked loop
    perform zad_support_close(r.id, 'idle');
    n := n + 1;
  end loop;
  return n;
end $$;

-- المحادثة المفتوحة، أو null. القديمة بتتقفل هنا كمان، فمابتبلعش رسايل لو الكرون وقف.
create or replace function public.zad_support_live(p_user uuid)
returns jsonb language plpgsql security definer set search_path to 'public' as $$
declare v jsonb;
begin
  perform zad_support_close_stale(p_user);
  select jsonb_build_object('ticket_id', id, 'channel', live_channel) into v
    from zad_support_tickets where user_id = p_user and live;
  return v;
end $$;

create or replace function public.zad_support_open_live(
  p_user uuid, p_channel text, p_text text default null, p_conversation jsonb default null)
returns jsonb language plpgsql security definer set search_path to 'public' as $$
declare v jsonb; v_id uuid;
begin
  if p_user is null or p_channel not in ('app', 'telegram') then
    return jsonb_build_object('ok', false, 'reason', 'bad_input');
  end if;
  perform pg_advisory_xact_lock(hashtext('zad_support_live:' || p_user::text));
  v := zad_support_live(p_user);
  if v is not null then
    return jsonb_build_object('ok', true, 'already', true, 'ticket_id', v ->> 'ticket_id', 'channel', v ->> 'channel');
  end if;
  insert into zad_support_tickets (user_id, subject, message, conversation, app_version, device, live, live_channel, live_last_at)
  values (p_user, 'محادثة مع موظف دعم',
          coalesce(nullif(left(btrim(coalesce(p_text, '')), 3500), ''), 'العميل طلب يكلم موظف دعم.'),
          p_conversation, 'live', p_channel, true, p_channel, now())
  returning id into v_id;
  return jsonb_build_object('ok', true, 'already', false, 'ticket_id', v_id, 'channel', p_channel);
end $$;

-- رسالة العميل وقت المحادثة الحية. client_key = تكرار نفس الرسالة (تليجرام/إعادة محاولة) مابيتكتبش تاني.
create or replace function public.zad_support_say(p_user uuid, p_text text, p_via text, p_key text default null)
returns jsonb language plpgsql security definer set search_path to 'public' as $$
declare v_live jsonb := zad_support_live(p_user); v_body text := left(btrim(coalesce(p_text, '')), 3500); v_id uuid;
begin
  if v_live is null then
    return jsonb_build_object('ok', false, 'reason', 'not_live');
  end if;
  if v_body = '' or p_via not in ('app', 'telegram') then
    return jsonb_build_object('ok', false, 'reason', 'bad_input');
  end if;
  v_id := (v_live ->> 'ticket_id')::uuid;
  insert into zad_support_messages (ticket_id, user_id, sender, via, body, client_key)
  values (v_id, p_user, 'customer', p_via, v_body, p_key)
  on conflict (ticket_id, client_key) do nothing;
  update zad_support_tickets set live_last_at = now() where id = v_id;
  return jsonb_build_object('ok', true, 'ticket_id', v_id);
end $$;

-- رد الأدمن على أي تذكرة (حية أو لأ): رسالة في المحادثة وإشعار في التطبيق، مرة واحدة لكل رسالة أدمن.
create or replace function public.zad_support_reply(p_admin_chat bigint, p_message_id bigint, p_ticket uuid, p_body text)
returns jsonb language plpgsql security definer set search_path to 'public' as $$
declare
  v_body text := btrim(coalesce(p_body, ''));
  v record;
  v_id bigint;
begin
  if char_length(v_body) not between 1 and 3500 then
    return jsonb_build_object('ok', false, 'reason', 'bad_body');
  end if;
  select user_id, subject, live, live_channel into v from zad_support_tickets where id = p_ticket for update;
  if not found then
    return jsonb_build_object('ok', false, 'reason', 'no_ticket');
  end if;
  insert into zad_support_replies (ticket_id, admin_chat, admin_message_id)
  values (p_ticket, p_admin_chat, p_message_id)
  on conflict (admin_chat, admin_message_id) do nothing
  returning id into v_id;
  if v_id is null then
    return jsonb_build_object('ok', false, 'reason', 'duplicate');
  end if;
  insert into zad_support_messages (ticket_id, user_id, sender, via, body)
  values (p_ticket, v.user_id, 'agent', 'admin', v_body);
  insert into app_notifications (user_id, title, message)
  values (v.user_id, 'رد فريق دعم زاد', 'بخصوص «' || v.subject || '»: ' || v_body);
  update zad_support_tickets set status = 'answered', live_last_at = case when live then now() else live_last_at end
   where id = p_ticket;
  return jsonb_build_object('ok', true, 'user_id', v.user_id, 'subject', v.subject, 'live', v.live, 'channel', v.live_channel);
end $$;

-- أغلفة التطبيق: صاحب الـJWT بس.
create or replace function public.zad_support_my_state()
returns jsonb language sql security definer set search_path to 'public' as
$$ select case when auth.uid() is not null then zad_support_live(auth.uid()) end $$;

create or replace function public.zad_support_my_start(p_conversation jsonb default null)
returns jsonb language sql security definer set search_path to 'public' as
$$ select zad_support_open_live(auth.uid(), 'app', null,
     case when pg_column_size(p_conversation) <= 100000 then p_conversation end) $$;

create or replace function public.zad_support_my_say(p_text text, p_key text default null)
returns jsonb language sql security definer set search_path to 'public' as
$$ select case when auth.uid() is not null then zad_support_say(auth.uid(), p_text, 'app', p_key)
     else jsonb_build_object('ok', false, 'reason', 'not_live') end $$;

create or replace function public.zad_support_my_end()
returns jsonb language sql security definer set search_path to 'public' as
$$ select coalesce(
     (select zad_support_close(id, 'customer') from zad_support_tickets where user_id = auth.uid() and live),
     jsonb_build_object('ok', false, 'reason', 'not_live')) $$;

revoke all on function public.zad_support_close(uuid, text) from public, anon, authenticated;
grant execute on function public.zad_support_close(uuid, text) to service_role;
revoke all on function public.zad_support_close_stale(uuid) from public, anon, authenticated;
grant execute on function public.zad_support_close_stale(uuid) to service_role;
revoke all on function public.zad_support_live(uuid) from public, anon, authenticated;
grant execute on function public.zad_support_live(uuid) to service_role;
revoke all on function public.zad_support_open_live(uuid, text, text, jsonb) from public, anon, authenticated;
grant execute on function public.zad_support_open_live(uuid, text, text, jsonb) to service_role;
revoke all on function public.zad_support_say(uuid, text, text, text) from public, anon, authenticated;
grant execute on function public.zad_support_say(uuid, text, text, text) to service_role;
revoke all on function public.zad_support_reply(bigint, bigint, uuid, text) from public, anon, authenticated;
grant execute on function public.zad_support_reply(bigint, bigint, uuid, text) to service_role;
revoke all on function public.zad_support_my_state() from public, anon;
grant execute on function public.zad_support_my_state() to authenticated;
revoke all on function public.zad_support_my_start(jsonb) from public, anon;
grant execute on function public.zad_support_my_start(jsonb) to authenticated;
revoke all on function public.zad_support_my_say(text, text) from public, anon;
grant execute on function public.zad_support_my_say(text, text) to authenticated;
revoke all on function public.zad_support_my_end() from public, anon;
grant execute on function public.zad_support_my_end() to authenticated;

-- تذكرة جديدة، أو رسالة عميل/إغلاق ⇒ البوت. رد الموظف بيوصله البوت بنفسه وهو بيكتبه.
create or replace function public.zad_support_to_bot()
returns trigger language plpgsql security definer set search_path to 'public' as $$
begin
  begin
    perform net.http_post(
      url := 'https://auuftqncrjsnyylolhbu.supabase.co/functions/v1/zad-telegram-bot?job=' || tg_argv[0],
      headers := jsonb_build_object('Content-Type', 'application/json',
                                    'X-Realtime-Push-Secret', public.zad_cron_secret('zad_realtime_push_secret')),
      body := jsonb_build_object('id', new.id),
      timeout_milliseconds := 15000
    );
  exception when others then
    raise warning 'zad_support_to_bot: not sent (%)', sqlerrm;
  end;
  return new;
end $$;
revoke all on function public.zad_support_to_bot() from public, anon, authenticated;

drop trigger if exists zad_support_ticket_to_admin on public.zad_support_tickets;
create trigger zad_support_ticket_to_admin
after insert on public.zad_support_tickets
for each row execute function public.zad_support_to_bot('support_ticket');

drop trigger if exists zad_support_message_relay on public.zad_support_messages;
create trigger zad_support_message_relay
after insert on public.zad_support_messages
for each row when (new.sender <> 'agent') execute function public.zad_support_to_bot('support_message');

do $$ begin
  if exists (select 1 from pg_extension where extname = 'pg_cron') then
    perform cron.schedule('support-handoff-idle', '*/10 * * * *', 'select public.zad_support_close_stale()');
  end if;
end $$;
