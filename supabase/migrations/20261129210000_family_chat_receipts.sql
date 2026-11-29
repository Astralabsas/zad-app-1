-- =====================================================
-- شات العيلة واتساب-ستايل (U3، ٢٠٢٦-١١-٢٩): إيصالات القراية و«بيكتب».
-- جدولين صغيرين، الكتابة فيهم من الـRPC بس (من غير أي policy كتابة). الشات مفتوح للقاصر،
-- فالقراية والكتابة مفتوحين له برضه، ومفيش أي قدرة جديدة غير إنه يقول «شفت» و«بيكتب».
-- =====================================================

create table if not exists public.family_chat_reads (
  family_id uuid not null,
  user_id uuid not null,
  last_read_at timestamptz not null default now(),
  primary key (family_id, user_id)
);

create table if not exists public.family_typing_status (
  family_id uuid not null,
  user_id uuid not null,
  typing_until timestamptz not null default now(),
  primary key (family_id, user_id)
);

alter table public.family_chat_reads enable row level security;
alter table public.family_typing_status enable row level security;

drop policy if exists family_chat_reads_select on public.family_chat_reads;
create policy family_chat_reads_select on public.family_chat_reads
  for select using (family_id in (select public.get_my_family_ids()));
drop policy if exists family_typing_status_select on public.family_typing_status;
create policy family_typing_status_select on public.family_typing_status
  for select using (family_id in (select public.get_my_family_ids()));

-- «شفت لحد دلوقتي»: بتتحرك لقدام بس.
create or replace function public.zad_chat_mark_read(p_family uuid)
returns void language plpgsql security definer set search_path = public, pg_temp as $$
begin
  if auth.uid() is null or p_family not in (select public.get_my_family_ids()) then
    raise exception 'not_a_member' using errcode = '42501';
  end if;
  insert into public.family_chat_reads (family_id, user_id, last_read_at)
  values (p_family, auth.uid(), now())
  on conflict (family_id, user_id) do update set last_read_at = greatest(public.family_chat_reads.last_read_at, now());
end $$;

-- «بيكتب»: بتنتهي لوحدها بعد ٨ ثواني لو الواجهة وقفت تبعت.
create or replace function public.zad_chat_set_typing(p_family uuid, p_typing boolean)
returns void language plpgsql security definer set search_path = public, pg_temp as $$
begin
  if auth.uid() is null or p_family not in (select public.get_my_family_ids()) then
    raise exception 'not_a_member' using errcode = '42501';
  end if;
  insert into public.family_typing_status (family_id, user_id, typing_until)
  values (p_family, auth.uid(), case when p_typing then now() + interval '8 seconds' else now() end)
  on conflict (family_id, user_id) do update set typing_until = excluded.typing_until;
end $$;

-- الحالة في قراية واحدة: مين قرا لحد إمتى، ومين بيكتب دلوقتي (من غيري).
create or replace function public.zad_chat_state(p_family uuid)
returns jsonb language plpgsql stable security definer set search_path = public, pg_temp as $$
begin
  if auth.uid() is null or p_family not in (select public.get_my_family_ids()) then
    raise exception 'not_a_member' using errcode = '42501';
  end if;
  return jsonb_build_object(
    'reads', coalesce((
      select jsonb_agg(jsonb_build_object('member_id', fm.id, 'last_read_at', r.last_read_at))
        from public.family_chat_reads r
        join public.family_members fm on fm.user_id = r.user_id and fm.family_id = r.family_id
       where r.family_id = p_family and r.user_id <> auth.uid()), '[]'::jsonb),
    'typing', coalesce((
      select jsonb_agg(fm.id)
        from public.family_typing_status t
        join public.family_members fm on fm.user_id = t.user_id and fm.family_id = t.family_id
       where t.family_id = p_family and t.user_id <> auth.uid() and t.typing_until > now()), '[]'::jsonb)
  );
end $$;

-- ماحدش بيكتب في الجدولين غير من الدوال فوق.
revoke all on public.family_chat_reads, public.family_typing_status from public, anon, authenticated;
grant select on public.family_chat_reads, public.family_typing_status to authenticated;
grant all on public.family_chat_reads, public.family_typing_status to service_role;

revoke all on function public.zad_chat_mark_read(uuid) from public, anon;
revoke all on function public.zad_chat_set_typing(uuid, boolean) from public, anon;
revoke all on function public.zad_chat_state(uuid) from public, anon;
grant execute on function public.zad_chat_mark_read(uuid) to authenticated, service_role;
grant execute on function public.zad_chat_set_typing(uuid, boolean) to authenticated, service_role;
grant execute on function public.zad_chat_state(uuid) to authenticated, service_role;
