-- إشعار اتأجل (نوم أو ورا رسالة تانية) بيتبعت بعد تسجيله بساعات، فـcreated_at مابقاش وقت الإرسال.
-- sent_at هو اللي مسافة الأمان بين الرسايل بتقراه (_shared/outbound.ts). 'sending' حجز: تشغيلتين متداخلتين مايبعتوش مرتين.
-- الرجوع: alter table public.zad_bot_notification_push drop column sent_at (بعد رجوع الدوال).
alter table public.zad_bot_notification_push add column if not exists sent_at timestamptz;
update public.zad_bot_notification_push set sent_at = created_at where status = 'sent' and sent_at is null;
create index if not exists zad_bot_notification_push_held
  on public.zad_bot_notification_push (created_at) where status = 'skipped' and reason in ('quiet_hours', 'too_soon');
