-- خطوة ٣: عقل بيسأل عقل. نوع تسليم جديد 'agent_ask' (السؤال والرد جوه payload؛ الحالات الموجودة كفاية).
-- الرجوع: delete from public.zad_agent_handoffs where handoff_kind = 'agent_ask'; ثم أعد الشرط من 20261233250000_handoff_errand.sql.
alter table public.zad_agent_handoffs drop constraint if exists zad_agent_handoffs_handoff_kind_check;
alter table public.zad_agent_handoffs add constraint zad_agent_handoffs_handoff_kind_check check (
  handoff_kind in ('reminder', 'appointment_bind', 'alarm_request', 'calm_relay', 'coparent_sync', 'errand', 'agent_ask')
);
