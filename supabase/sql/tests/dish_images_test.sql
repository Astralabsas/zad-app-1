-- zad_dish_images (20261231347219): عالمي، RLS من غير سياسات، service_role بس، والصورة الموجودة لازم معاها المصدر. Scratch only:
--   scratch_scaffold.sql ; 20261231347219 ; this
\set ON_ERROR_STOP on
do $$ begin
  if exists (select 1 from pg_namespace where nspname in ('storage', 'supabase_functions', 'realtime')) then
    raise exception 'scratch database only — this is a real Supabase database';
  end if;
end $$;

begin;
do $$
declare ok boolean;
begin
  assert (select relrowsecurity from pg_class where oid = 'public.zad_dish_images'::regclass), 'rls off';
  assert not exists (select 1 from pg_policies where tablename = 'zad_dish_images'), 'a policy opened the table';
  assert not exists (select 1 from information_schema.columns where table_name = 'zad_dish_images' and column_name in ('user_id', 'family_id')), 'per-user column on a global cache';
  assert not has_table_privilege('authenticated', 'public.zad_dish_images', 'select'), 'customers read the cache';
  assert not has_table_privilege('authenticated', 'public.zad_dish_images', 'insert'), 'customers write the cache';
  assert not has_table_privilege('anon', 'public.zad_dish_images', 'select'), 'anon reads the cache';
  assert has_table_privilege('service_role', 'public.zad_dish_images', 'insert'), 'the function cannot write';
  assert has_table_privilege('service_role', 'public.zad_dish_images', 'update'), 'the function cannot refresh';

  insert into public.zad_dish_images (name_key, found, image_url, thumb_url, photographer, photographer_url, photo_url)
  values ('كشري', true, 'https://images.pexels.com/a.jpg', 'https://images.pexels.com/t.jpg', 'Daria', 'https://www.pexels.com/@daria', 'https://www.pexels.com/photo/x-1/');
  insert into public.zad_dish_images (name_key, found) values ('طبق مجهول', false);

  -- مفتاح غير مطبّع
  begin insert into public.zad_dish_images (name_key, found) values (' Kebab ', false); ok := true;
  exception when check_violation then ok := false; end;
  assert not ok, 'unnormalised key accepted';
  -- صورة من غير مصدر
  begin insert into public.zad_dish_images (name_key, found, image_url) values ('pizza', true, 'https://images.pexels.com/p.jpg'); ok := true;
  exception when check_violation then ok := false; end;
  assert not ok, 'a photo without its credit accepted';
  -- لينك مش https
  begin insert into public.zad_dish_images (name_key, found, image_url, photographer, photo_url) values ('pizza', true, 'http://x/p.jpg', 'A', 'https://p/'); ok := true;
  exception when check_violation then ok := false; end;
  assert not ok, 'non-https url accepted';
  -- التكرار على نفس المفتاح
  begin insert into public.zad_dish_images (name_key, found) values ('طبق مجهول', false); ok := true;
  exception when unique_violation then ok := false; end;
  assert not ok, 'duplicate key accepted';
end $$;
rollback;
select 'dish_images: ok';
