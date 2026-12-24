-- What 20261233920000 needs on top of corrections_lessons_scaffold.sql. The two helpers are short stand-ins: the real
-- ones live in 20261005233809 (canonical category) and 20261129100000 (Arabic folding), which need the whole schema.
alter table public.zad_transactions add column source_type text;
create or replace function public.zad_canonical_category(p text) returns text language sql immutable as $$
  select case btrim(p) when '' then 'أخرى' when 'مطاعم' then 'المطاعم' when 'بقالة' then 'البقالة' else btrim(p) end
$$;
create or replace function public.zad_arabic_norm(p text) returns text language sql immutable as $$
  select btrim(regexp_replace(translate(lower(coalesce(p, '')), 'أإآىة', 'اااي' || 'ه'), '\s+', ' ', 'g'))
$$;
create or replace function public.zad_transactions_canonical_category() returns trigger language plpgsql as $$
begin new.category := public.zad_canonical_category(new.category); return new; end $$;
create trigger zad_transactions_canonical_category before insert or update of category on public.zad_transactions
  for each row execute function public.zad_transactions_canonical_category();
