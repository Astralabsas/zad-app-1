-- v2 ١٫٣: كل حقيقة ليها من إمتى لحد إمتى ومصدر وثقة في zad_memory. مفيش رسم معرفي تاني ولا جدول جديد.
--
-- الموجود أصلاً: valid_from / valid_until (20261003100000، والصفوف القديمة valid_from = created_at)،
-- وconfidence (0001_zad_brain). الناقص: المصدر بس.
--
-- source = مين **أول** من سجّل الحقيقة، بنفس كلمات الباب (manual|receipt|bank|model|cron) و'unknown' لما مش معروف.
-- التقوية (zad_memory_upsert → 'strengthened') مابتغيرهوش. الصفوف القديمة 'unknown': مفيش تخمين.
--
-- سيرفر بس (docs/agent/ZAD_FAMILY_PLAN.md). التراجع: supabase/deferred/20261231880000_memory_fact_validity_rollback.sql

alter table public.zad_memory add column if not exists source text not null default 'unknown';

-- الـdefault بيقرا مصدر النداء الحالي (zad_memory_upsert_sourced تحت). بعد add column عن قصد: القديم يفضل 'unknown'.
alter table public.zad_memory
  alter column source set default coalesce(nullif(current_setting('zad.memory_source', true), ''), 'unknown');

alter table public.zad_memory drop constraint if exists zad_memory_source_kind;
alter table public.zad_memory
  add constraint zad_memory_source_kind check (source in ('unknown', 'manual', 'receipt', 'bank', 'model', 'cron'));

comment on column public.zad_memory.source is
  'مين أول من سجّل الحقيقة: manual (العميل بزرار) | receipt | bank | model (لفة شات) | cron | unknown.';

-- «رجّع اللي اتمسح» والتراجع بيدخلوا الصف بـjsonb_populate_record: صف اتمسح قبل العمود ده مافيهوش source،
-- فبيتبعت null صريح (الـdefault مابيشتغلش) وكان الإدراج هيقع على not null.
create or replace function public.zad_memory_fill_source()
returns trigger
language plpgsql
set search_path to 'pg_catalog'
as $function$
begin
  if new.source is null then
    new.source := 'unknown';
  end if;
  return new;
end
$function$;

revoke all on function public.zad_memory_fill_source() from public, anon, authenticated;

drop trigger if exists zad_memory_fill_source on public.zad_memory;
create trigger zad_memory_fill_source before insert on public.zad_memory
  for each row execute function public.zad_memory_fill_source();

-- نفس zad_memory_upsert بالظبط (مابتتنسخش ولا بيتغير توقيعها) ومعاها المصدر. اسم تاني عن قصد: overload كان هيلخبط
-- النداءات (20260901190000). security invoker: صلاحيات وفحوص الدالة الأصلية هي اللي بتحكم.
create or replace function public.zad_memory_upsert_sourced(
  p_user uuid,
  p_scope text,
  p_note text,
  p_source text,
  p_conf real default 0.5,
  p_family_id uuid default null::uuid,
  p_valid_until timestamptz default null
)
returns text
language plpgsql
set search_path to 'public', 'pg_temp'
as $function$
declare
  v_status text;
begin
  perform set_config('zad.memory_source', coalesce(p_source, ''), true);
  v_status := public.zad_memory_upsert(p_user, p_scope, p_note, p_conf, p_family_id, p_valid_until);
  perform set_config('zad.memory_source', '', true);
  return v_status;
end
$function$;

revoke all on function public.zad_memory_upsert_sourced(uuid, text, text, text, real, uuid, timestamptz) from public, anon, authenticated;
grant execute on function public.zad_memory_upsert_sourced(uuid, text, text, text, real, uuid, timestamptz) to service_role;
