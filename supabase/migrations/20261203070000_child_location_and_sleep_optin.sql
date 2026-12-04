-- قرار المالك ٢٠٢٦-١٢-٠٣ (توافق Google Play):
-- ١) مكان الطفل مابيتخزنش: أي كتابة على last_lat/last_lon لحساب قاصر بتتصفّر قبل ما تتحفظ، واللي متخزن بيتمسح.
--    كده مسؤول العيلة مالوش حاجة يقراها (zad_users_select بيديله صف الطفل).
-- ٢) تعلّم النوم بقى باختيار العميل: النوافذ المتعلّمة وهو شغال افتراضي بتتمسح مرة (اليدوي يفضل)، واللي يوافق بيتعلّم تاني.
create or replace function public.zad_users_no_minor_location()
returns trigger language plpgsql security definer set search_path = public as $fn$
begin
  if public.zad_is_minor_user(new.id) then
    new.last_lat := null;
    new.last_lon := null;
    new.last_location_at := null;
  end if;
  return new;
end;
$fn$;
revoke all on function public.zad_users_no_minor_location() from public, anon, authenticated;

-- aa_: قبل تريجر السفر (الترتيب بالاسم) عشان مايقراش مكان طفل.
drop trigger if exists aa_zad_users_no_minor_location on public.zad_users;
create trigger aa_zad_users_no_minor_location
  before insert or update of last_lat, last_lon, last_location_at on public.zad_users
  for each row execute function public.zad_users_no_minor_location();

-- حساب بقى طفل بعد ما كان مكانه متخزن: يتمسح ساعتها.
create or replace function public.zad_clear_new_minor_location()
returns trigger language plpgsql security definer set search_path = public as $fn$
declare
  v_row jsonb := to_jsonb(new);
  v_user uuid := coalesce(v_row ->> 'user_id', v_row ->> 'linked_user_id')::uuid;
begin
  if v_user is not null and public.zad_is_minor_user(v_user) then
    update public.zad_users set last_lat = null, last_lon = null, last_location_at = null
     where id = v_user and last_lat is not null;
  end if;
  return new;
end;
$fn$;
revoke all on function public.zad_clear_new_minor_location() from public, anon, authenticated;

drop trigger if exists zad_family_members_minor_location on public.family_members;
create trigger zad_family_members_minor_location
  after insert or update on public.family_members
  for each row execute function public.zad_clear_new_minor_location();
drop trigger if exists zad_household_members_minor_location on public.zad_household_members;
create trigger zad_household_members_minor_location
  after insert or update on public.zad_household_members
  for each row execute function public.zad_clear_new_minor_location();

update public.zad_users set last_lat = null, last_lon = null, last_location_at = null
 where last_lat is not null and public.zad_is_minor_user(id);

update public.zad_users
   set sleep_bed = null, sleep_wake = null, sleep_nights = null, sleep_source = null, sleep_updated_at = now()
 where sleep_source = 'learned';

-- ٣) صلاحية مؤقتة اتسابت على الإنتاج: أي حد من غير تسجيل دخول يقدر يرفع public-docs/privacy.html.
drop policy if exists tmp_upload_privacy_html on storage.objects;
