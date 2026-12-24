-- قياس البرومبت القصير (ZAD_ONDEMAND_PROMPT، مقفول) على امتحان الـ٢٠٠ جملة، مرة واحدة يوم ٢٦/١٢، من غير ما يتفتح لأي
-- عميل: نفس أمر eval-nightly ومعاه "variant":"short". صف الليلة بيتكتب بمفتاح قبل ١٠٠ سنة (1926-12-26) وnote = 'short'،
-- فالحكم الأسبوعي وقناة المالك مابيعدّوهوش. قراية النتيجة:
--   select * from zad_eval_results where run_id = (select run_id from zad_eval_nights where note = 'short');
-- بعد ما الليلة تتقفل الأمر مابيبعتش حاجة تاني، حتى لو الميعاد رجع السنة الجاية.
-- الرجوع: select cron.unschedule('eval-short-once');

do $cron$
begin
  if to_regnamespace('cron') is null or to_regprocedure('public.zad_cron_secret(text)') is null then
    return; -- قاعدة سكراتش للاختبار
  end if;
  perform cron.schedule(
    'eval-short-once',
    '*/3 2-3 26 12 *',
    $job$
    select net.http_post(
        url := 'https://auuftqncrjsnyylolhbu.supabase.co/functions/v1/zad-brain',
        headers := jsonb_build_object(
          'Content-Type', 'application/json',
          'ZAD-PROACTIVE-CRON-SECRET', public.zad_cron_secret('zad_proactive_cron_secret')
        ),
        body := '{"action":"eval_run","nightly":true,"variant":"short"}'::jsonb,
        timeout_milliseconds := 150000
      ) as request_id
    where not exists (
      select 1 from public.zad_eval_nights
      where note = 'short' and finished_at is not null
    );
    $job$
  );
end
$cron$;
