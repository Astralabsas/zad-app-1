-- Fix Telegram transaction budget notification currency label & BiDi RTL ordering (owner 2026-12-09).
--
-- Previously `notify_telegram_on_transaction()` concatenated raw Latin currency codes
-- (e.g. `TRY`, `EGP`, `SAR`) directly before `' — ' || v_days || ' يوم'` without
-- directional isolation or Arabic currency labels, causing Telegram's BiDi algorithm to
-- render `'فاضل 1553 من 1714 22 - TRY يوم'`.
-- Now:
--   1. Maps currency codes to Arabic labels (`EGP` -> `ج.م`, `SAR` -> `ر.س`, `TRY` -> `ل.ت`, etc.).
--   2. Wraps numeric/currency spans with Unicode FSI/PDI (`chr(8296)`..`chr(8297)`) and RLM (`chr(8207)`).
--   3. Preserves the rest of `notify_telegram_on_transaction` from `20261104160000_budget_alert_by_cycle.sql`.

create or replace function public.zad_ar_currency_label(p_code text)
returns text
language sql
immutable
as $$
  select case upper(btrim(coalesce(p_code, '')))
    when 'EGP' then 'ج.م'
    when 'SAR' then 'ر.س'
    when 'AED' then 'د.إ'
    when 'KWD' then 'د.ك'
    when 'QAR' then 'ر.ق'
    when 'BHD' then 'د.ب'
    when 'OMR' then 'ر.ع'
    when 'JOD' then 'د.أ'
    when 'TRY' then 'ل.ت'
    when 'USD' then 'دولار'
    else btrim(coalesce(p_code, ''))
  end;
$$;

create or replace function public.notify_telegram_on_transaction()
 returns trigger
 language plpgsql
 security definer
 set search_path to 'public'
as $function$
declare
    is_linked boolean;
    v_state jsonb;
    v_limit numeric;
    v_spent numeric;
    v_remaining numeric;
    v_days int;
    v_cycle text;
    v_currency text;
    v_cur_ar text;
    v_rlm text := chr(8207);
    v_fsi text := chr(8296);
    v_pdi text := chr(8297);
    spent_pct int;
    threshold_to_fire int;
    push_title text;
    push_body text;
    budget_line text := null;
begin
    select exists (
        select 1 from telegram_bindings where user_id = new.user_id and bound_at is not null
    ) into is_linked;
    if not is_linked then
        return new;
    end if;

    if new.txn_kind = 'expense' then
        begin
            v_state := public.zad_budget_state(new.user_id);
        exception when others then
            v_state := null;
        end;
        if v_state is not null and coalesce((v_state ->> 'limit_confirmed')::boolean, false) then
            v_limit := nullif((v_state ->> 'monthly_limit')::numeric, 0);
            v_spent := coalesce((v_state ->> 'spent')::numeric, 0);
            v_remaining := coalesce((v_state ->> 'remaining')::numeric, v_limit - v_spent);
            v_days := coalesce((v_state ->> 'days_left')::int, 0);
            v_cycle := coalesce(v_state ->> 'cycle_start', to_char(new.created_at, 'YYYY-MM'));
            v_currency := coalesce(nullif(btrim(v_state ->> 'currency'), ''), 'EGP');
            v_cur_ar := public.zad_ar_currency_label(v_currency);
        end if;
        if v_limit is not null and v_limit > 0 then
            budget_line := case
                when v_remaining < 0 then
                    v_rlm || '⛔ عدّينا الميزانية بـ ' || v_fsi || round(-v_remaining)::text || ' ' || v_cur_ar || v_pdi
                    || ' — فاضل ' || v_fsi || v_days::text || ' يوم' || v_pdi || ' في الدورة'
                else
                    v_rlm || 'فاضل ' || v_fsi || round(v_remaining)::text || ' من ' || round(v_limit)::text || ' ' || v_cur_ar || v_pdi
                    || ' — ' || v_fsi || v_days::text || ' يوم' || v_pdi
            end;
        end if;
    end if;

    if new.amount != 0 then
        push_title := 'زاد | معاملة جديدة';
        push_body := v_rlm || (case when new.txn_kind = 'transfer' and new.transfer_to = 'cash' then 'سحب كاش (مش مصروف — اللي هتصرفه منه هو اللي بيتحسب): ' when new.txn_kind = 'transfer' then 'تحويل: ' when new.txn_kind = 'income' then 'دخل: ' else 'مصروف: ' end)
            || v_fsi || new.title || v_pdi || ' — ' || v_fsi || new.amount::text || coalesce(' ' || nullif(v_cur_ar, ''), '') || v_pdi
            || coalesce(E'\n' || budget_line, '');
        perform net.http_post(
            url:='https://auuftqncrjsnyylolhbu.supabase.co/functions/v1/zad-telegram-bot?job=realtime_push',
            headers:=jsonb_build_object('Content-Type', 'application/json', 'X-Realtime-Push-Secret', public.zad_cron_secret('zad_realtime_push_secret')),
            body:=jsonb_build_object('user_id', new.user_id, 'title', push_title, 'body', push_body),
            timeout_milliseconds:=15000
        );
    end if;

    if new.txn_kind <> 'expense' or v_limit is null or v_limit <= 0 then
        return new;
    end if;

    spent_pct := (v_spent / v_limit * 100)::int;

    threshold_to_fire := null;
    if spent_pct >= 100 and not exists (
        select 1 from sent_telegram_budget_alerts where user_id = new.user_id and threshold = 100 and month = v_cycle
    ) then
        threshold_to_fire := 100;
    elsif spent_pct >= 90 and not exists (
        select 1 from sent_telegram_budget_alerts where user_id = new.user_id and threshold = 90 and month = v_cycle
    ) then
        threshold_to_fire := 90;
    elsif spent_pct >= 75 and not exists (
        select 1 from sent_telegram_budget_alerts where user_id = new.user_id and threshold = 75 and month = v_cycle
    ) then
        threshold_to_fire := 75;
    end if;

    if threshold_to_fire is not null then
        insert into sent_telegram_budget_alerts (user_id, threshold, month)
            values (new.user_id, threshold_to_fire, v_cycle)
            on conflict (user_id, threshold, month) do nothing;

        push_title := case threshold_to_fire
            when 100 then '⛔ صرفنا أكتر من الميزانية'
            when 90 then '⚠️ ميزانيتك قاربت تخلص'
            when 75 then '💡 استخدمت 75% من ميزانيتك'
        end;
        push_body := v_rlm || 'مصروف الدورة: ' || v_fsi || round(v_spent)::text || ' من ' || round(v_limit)::text || ' ' || v_cur_ar || v_pdi
            || ' (' || spent_pct::text || '%)، وفاضل ' || v_fsi || v_days::text || ' يوم' || v_pdi || '.'
            || case
                when threshold_to_fire = 100 then
                    E'\nمن هنا للمرتب خلّي الصرف على الضروري بس (أكل، دوا، مواصلات)، وأنا هقولك مع كل مصروف إحنا فين. لو عايز نعيد توزيع الأيام الباقية قولّي «اعمللي خطة لحد المرتب».'
                when threshold_to_fire = 90 and v_days > 0 then
                    E'\nالباقي ' || v_fsi || round(greatest(v_remaining, 0))::text || ' ' || v_cur_ar || v_pdi
                    || ' — يعني حوالي ' || v_fsi || round(greatest(v_remaining, 0) / v_days)::text || ' ' || v_cur_ar || v_pdi || ' في اليوم لحد آخر الدورة.'
                else ''
            end;

        perform net.http_post(
            url:='https://auuftqncrjsnyylolhbu.supabase.co/functions/v1/zad-telegram-bot?job=realtime_push',
            headers:=jsonb_build_object('Content-Type', 'application/json', 'X-Realtime-Push-Secret', public.zad_cron_secret('zad_realtime_push_secret')),
            body:=jsonb_build_object('user_id', new.user_id, 'title', push_title, 'body', push_body),
            timeout_milliseconds:=15000
        );
    end if;

    return new;
end;
$function$;
