-- م١ الشريحة ١: اللي 20261233260000 محتاجاه فوق agent_mesh_scaffold. Never against live.
\set ON_ERROR_STOP on
create schema if not exists private;
-- بديل باب الشرا: نفس العقد (id واحد = نتيجة واحدة، والإعادة replayed) من غير جداول الفلوس والمخزن.
create table public.t_purchases (id uuid primary key, user_id uuid not null, amount numeric not null, title text, lines jsonb);
create function private.zad_record_purchase_impl(p_user uuid, p_purchase jsonb) returns jsonb language plpgsql as $$
declare v_id uuid := (p_purchase ->> 'id')::uuid;
begin
  if exists (select 1 from public.t_purchases where id = v_id and user_id = p_user) then
    return jsonb_build_object('ok', true, 'replayed', true);
  end if;
  if exists (select 1 from public.t_purchases where id = v_id) then
    return jsonb_build_object('ok', false, 'reason', 'id_in_use');
  end if;
  if current_setting('t.fail_purchase', true) = 'on' then
    return jsonb_build_object('ok', false, 'reason', 'store_down');
  end if;
  insert into public.t_purchases values (v_id, p_user, (p_purchase ->> 'amount')::numeric, p_purchase ->> 'title', p_purchase -> 'lines');
  return jsonb_build_object('ok', true);
end $$;
create or replace function auth.role() returns text language sql stable as $$
  select coalesce(nullif(current_setting('t.role', true), ''), 'authenticated') $$;
create function pg_temp_u(n int) returns uuid language sql immutable as $$ select ('a0000000-0000-0000-0000-00000000000' || n)::uuid $$;
-- العيلة قبل الميجريشن عشان نختبر البداية (seed) كمان.
insert into auth.users select pg_temp_u(i) from generate_series(1, 6) i;
insert into public.family_groups (id) values ('f0000000-0000-0000-0000-000000000001'), ('f0000000-0000-0000-0000-000000000002');
-- الترتيب مقصود: الطفل قبل الجدة في الـid عشان نثبت إن التحويل بيعدّي القاصر.
insert into public.family_members (id, family_id, user_id, role, alias) values
  ('b0000000-0000-0000-0000-000000000001', 'f0000000-0000-0000-0000-000000000001', pg_temp_u(1), 'admin', 'Mom'),
  ('b0000000-0000-0000-0000-000000000002', 'f0000000-0000-0000-0000-000000000001', pg_temp_u(2), 'admin', 'Dad'),
  ('b0000000-0000-0000-0000-000000000003', 'f0000000-0000-0000-0000-000000000001', pg_temp_u(3), 'member', 'Son'),
  ('b0000000-0000-0000-0000-000000000004', 'f0000000-0000-0000-0000-000000000001', pg_temp_u(4), 'child', 'Kid'),
  ('b0000000-0000-0000-0000-000000000005', 'f0000000-0000-0000-0000-000000000001', pg_temp_u(5), 'member', 'Gran'),
  ('b0000000-0000-0000-0000-000000000006', 'f0000000-0000-0000-0000-000000000002', pg_temp_u(6), 'admin', 'Stranger');
