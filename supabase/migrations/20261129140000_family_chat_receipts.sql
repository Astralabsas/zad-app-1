-- =====================================================
-- شات العيلة واتساب-ستايل (U3، ٢٠٢٦-١١-٢٩): إيصالات قراية، «بيكتب…»، حضور، ومرفقات.
-- مابنلمسش zad_chat_messages_guard (بتاع U2): المرفقات ليها تريجر لوحده.
--   zad_family_message_receipts : وصل واحد لكل (رسالة، فرد): delivered_at / read_at. RLS مفعّلة، والقراية لصاحب الصف بس،
--                                 والكتابة والعرض كلهم من الدوال تحت (family_id بيتتحقق بـget_my_family_ids() مش من العميل).
--   family_typing_status        : فهرس فريد (family_id, user_id)، والكتابة بقت من zad_family_typing_set بس.
--                                 طفل بيكتب مايتشافش غير لولي الأمر (نفس مصفوفة الرؤية).
--   zad_family_chat_state       : قراية واحدة للشاشة: الحضور (من zad_member_card = قواعد «آخر ظهور» والموافقات)، مين بيكتب، وإيصالات رسايلي.
--   zad_family_chat_mark        : «وصلت» و«اتقرت» لرسايل غيري.
--   تريجر المرفقات              : IMAGE/FILE لازم metadata.path يبدأ بـ<family_id>/<my user id>/ ومايتعدلش بعد كده.
-- =====================================================

create table if not exists public.zad_family_message_receipts (
  message_id   uuid        not null references public.chat_messages(id) on delete cascade,
  user_id      uuid        not null,
  family_id    uuid        not null,
  delivered_at timestamptz not null default now(),
  read_at      timestamptz,
  primary key (message_id, user_id)
);
create index if not exists idx_zad_fmr_family_user on public.zad_family_message_receipts (family_id, user_id);
alter table public.zad_family_message_receipts enable row level security;
drop policy if exists zad_fmr_select_own on public.zad_family_message_receipts;
create policy zad_fmr_select_own on public.zad_family_message_receipts
  for select to authenticated using (user_id = (select auth.uid()));
revoke all on public.zad_family_message_receipts from anon, authenticated;
grant select on public.zad_family_message_receipts to authenticated;

-- ── «بيكتب…» ──
delete from public.family_typing_status a using public.family_typing_status b
 where a.family_id = b.family_id and a.user_id = b.user_id
   and (a.updated_at, a.id) < (b.updated_at, b.id);
create unique index if not exists uq_family_typing_family_user on public.family_typing_status (family_id, user_id);
drop policy if exists typing_status_insert on public.family_typing_status;
drop policy if exists typing_status_update on public.family_typing_status;
drop policy if exists typing_status_select on public.family_typing_status;
create policy typing_status_select on public.family_typing_status
  for select to authenticated using (
    family_id in (select public.get_my_family_ids())
    and (
      user_id = (select auth.uid())
      or public.zad_i_guard(user_id)
      or not exists (select 1 from public.family_members c
                      where c.family_id = family_typing_status.family_id
                        and c.user_id = family_typing_status.user_id and c.role = 'child')));
revoke insert, update, delete on public.family_typing_status from anon, authenticated;

create or replace function public.zad_family_typing_set(p_family_id uuid, p_typing boolean)
returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
declare v_me uuid := auth.uid();
begin
  if v_me is null then raise exception 'not_authenticated' using errcode = '42501'; end if;
  if p_family_id is null or p_family_id not in (select public.get_my_family_ids()) then
    raise exception 'not_in_family' using errcode = '42501';
  end if;
  insert into public.family_typing_status (family_id, user_id, is_typing, updated_at)
  values (p_family_id, v_me, coalesce(p_typing, false), now())
  on conflict (family_id, user_id) do update set is_typing = excluded.is_typing, updated_at = now();
  return jsonb_build_object('ok', true);
end $$;
revoke all on function public.zad_family_typing_set(uuid, boolean) from public, anon;
grant execute on function public.zad_family_typing_set(uuid, boolean) to authenticated;

-- ── وصلت / اتقرت ──
create or replace function public.zad_family_chat_mark(p_family_id uuid, p_read boolean default false)
returns jsonb language plpgsql security definer set search_path = public, pg_temp as $$
declare v_me uuid := auth.uid(); v_n int;
begin
  if v_me is null then raise exception 'not_authenticated' using errcode = '42501'; end if;
  if p_family_id is null or p_family_id not in (select public.get_my_family_ids()) then
    raise exception 'not_in_family' using errcode = '42501';
  end if;
  with recent as (
    select m.id from public.chat_messages m
     where m.family_id = p_family_id
       and coalesce(m.sender_id, '') <> 'zad_ai'
       and not exists (select 1 from public.family_members me
                        where me.id::text = m.sender_id and me.user_id = v_me)
     order by m.created_at desc limit 300
  ), ins as (
    insert into public.zad_family_message_receipts as rc (message_id, user_id, family_id, delivered_at, read_at)
    select r.id, v_me, p_family_id, now(), case when p_read then now() end from recent r
    on conflict (message_id, user_id) do update
      set read_at = case when p_read then coalesce(rc.read_at, now()) else rc.read_at end
    returning 1
  ) select count(*) into v_n from ins;
  return jsonb_build_object('ok', true, 'marked', v_n);
end $$;
revoke all on function public.zad_family_chat_mark(uuid, boolean) from public, anon;
grant execute on function public.zad_family_chat_mark(uuid, boolean) to authenticated;

-- ── قراية الشاشة: حضور + بيكتب + إيصالات رسايلي ──
-- الحضور: zad_member_card (آخر ظهور بموافقة أو لولي الأمر؛ الطفل لولي أمره بس؛ القاصر مايشوفش حد). null = مايتعرضش.
-- الإيصالات: المستلمين = أفراد بحسابات غيري، ومعاهم الأطفال لولي الأمر بس (وصل الطفل = حضور الطفل).
create or replace function public.zad_family_chat_state(p_family_id uuid)
returns jsonb language plpgsql stable security definer set search_path = public, pg_temp as $$
declare
  v_me uuid := auth.uid();
  v_presence jsonb := '[]'::jsonb;
  v_typing jsonb;
  v_receipts jsonb;
  r record;
begin
  if v_me is null then raise exception 'not_authenticated' using errcode = '42501'; end if;
  if p_family_id is null or p_family_id not in (select public.get_my_family_ids()) then
    raise exception 'not_in_family' using errcode = '42501';
  end if;
  for r in
    select distinct on (f.user_id) f.id, f.user_id from public.family_members f
     where f.family_id = p_family_id and f.user_id is not null and f.user_id <> v_me
     order by f.user_id, f.created_at, f.id
  loop
    v_presence := v_presence || jsonb_build_array(jsonb_build_object(
      'member_id', r.id, 'last_seen_at', (public.zad_member_card(r.user_id)) -> 'last_seen_at'));
  end loop;

  select coalesce(jsonb_agg(f.id), '[]'::jsonb) into v_typing
    from public.family_typing_status t
    join public.family_members f on f.family_id = t.family_id and f.user_id = t.user_id
   where t.family_id = p_family_id and t.is_typing and t.user_id <> v_me
     and t.updated_at > now() - interval '8 seconds'
     and (f.role <> 'child' or public.zad_i_guard(t.user_id));

  select coalesce(jsonb_object_agg(m.id::text, x.r), '{}'::jsonb) into v_receipts
    from (select id from public.chat_messages
           where family_id = p_family_id
             and sender_id in (select id::text from public.family_members where family_id = p_family_id and user_id = v_me)
           order by created_at desc limit 100) m
    cross join lateral (
      select jsonb_build_object(
        'recipients', count(*),
        'delivered', count(rc.message_id),
        'read', count(rc.read_at),
        'readers', coalesce(jsonb_agg(jsonb_build_object('member_id', fm.id, 'read_at', rc.read_at))
                            filter (where rc.message_id is not null), '[]'::jsonb)) as r
        from public.family_members fm
        left join public.zad_family_message_receipts rc on rc.message_id = m.id and rc.user_id = fm.user_id
       where fm.family_id = p_family_id and fm.user_id is not null and fm.user_id <> v_me
         and (fm.role <> 'child' or public.zad_i_guard(fm.user_id))
    ) x;

  return jsonb_build_object('ok', true, 'presence', v_presence, 'typing', v_typing, 'receipts', v_receipts);
end $$;
revoke all on function public.zad_family_chat_state(uuid) from public, anon;
grant execute on function public.zad_family_chat_state(uuid) to authenticated;

-- ── المرفقات: IMAGE / FILE ──
create or replace function public.zad_chat_attachment_guard()
returns trigger language plpgsql security definer set search_path = public, pg_temp as $$
declare v_meta jsonb;
begin
  if tg_op = 'UPDATE' then
    if (old.message_type in ('IMAGE', 'FILE') or new.message_type in ('IMAGE', 'FILE'))
       and auth.uid() is not null
       and (new.metadata is distinct from old.metadata or new.message_type is distinct from old.message_type) then
      raise exception 'attachments_are_not_edited' using errcode = '42501';
    end if;
    return new;
  end if;
  if new.message_type not in ('IMAGE', 'FILE') or auth.uid() is null then return new; end if;
  begin
    v_meta := new.metadata::jsonb;
    if coalesce(v_meta ->> 'path', '') not like (new.family_id::text || '/' || auth.uid()::text || '/%')
       or coalesce(v_meta ->> 'path', '') like '%..%'
       or coalesce(v_meta ->> 'name', '') = ''
       or coalesce((v_meta ->> 'size')::bigint, 0) not between 1 and 10485760 then
      raise exception 'invalid_attachment' using errcode = '22023';
    end if;
  exception
    when sqlstate '22023' then raise;
    when others then raise exception 'invalid_attachment' using errcode = '22023';
  end;
  return new;
end $$;
drop trigger if exists zad_chat_attachment_guard_trg on public.chat_messages;
create trigger zad_chat_attachment_guard_trg before insert or update on public.chat_messages
  for each row execute function public.zad_chat_attachment_guard();
