-- 20261207000000: البذرة الثقافية قراية بس، أمثلة المالك بالظبط، وhas_car عمود فاضي افتراضياً.
-- Scratch database only.
\set ON_ERROR_STOP on
do $$ begin
  if (select count(*) from public.zad_regional_priors) <> 12
     or (select count(distinct country) from public.zad_regional_priors) <> 3
     or exists (select 1 from public.zad_regional_priors where source <> 'owner_2026_12_02') then
    raise exception 'seed is not exactly the owner examples';
  end if;
  if not has_table_privilege('authenticated', 'public.zad_regional_priors', 'select')
     or has_table_privilege('authenticated', 'public.zad_regional_priors', 'insert, update, delete')
     or has_table_privilege('anon', 'public.zad_regional_priors', 'select') then
    raise exception 'priors grants';
  end if;
  insert into auth.users (id) values ('00000000-0000-0000-0000-0000000000a1');
  insert into public.zad_customer_profile (user_id) values ('00000000-0000-0000-0000-0000000000a1');
  if (select has_car from public.zad_customer_profile) is not null then
    raise exception 'has_car must start unknown';
  end if;
end $$;
select 'regional_priors: ok' as result;
