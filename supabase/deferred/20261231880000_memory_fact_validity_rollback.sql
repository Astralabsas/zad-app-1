-- تراجع 20261231880000_memory_fact_validity. بيتشغّل بالإيد بقرار المالك بس.
-- **الأول** رجّع كود الفانكشنز وانشره (zad-brain وzad-telegram-bot): بينادوا zad_memory_upsert_sourced وبيكتبوا source،
-- ولو الميجريشن اتشالت قبلهم كتابة الذاكرة هتفشل. التراجع بيمسح قيم source بس؛ الصفوف وvalid_from/valid_until/confidence مابتتلمسش.
begin;
drop function if exists public.zad_memory_upsert_sourced(uuid, text, text, text, real, uuid, timestamptz);
drop trigger if exists zad_memory_fill_source on public.zad_memory;
drop function if exists public.zad_memory_fill_source();
alter table public.zad_memory drop constraint if exists zad_memory_source_kind;
alter table public.zad_memory drop column if exists source;
commit;
