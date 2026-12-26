-- تنبيه الأسبوع الجاي يقرا «المتاح» من المصدر الواحد (zad_budget_state.available).
--
-- كان بيقرا zad_cash_balance، وده الكاش اللي في الإيد بس: كارت بيقول «المتاح ٦٬٩٠٠» وتنبيه بيقول
-- «المتاح ٣٠٠، ناقص ٩٠٠». وكان بيضيف التزامات ٧ أيام على المتوقع، و available شايلها أصلاً.
-- الجسم = 20261026223500 بالظبط غير الرقم ده والجمع ده. الرجوع: supabase/sql/rollback/ بنفس الاسم.

create or replace function public._agent_spend_forecast_for_user(p_user uuid)
returns void
language plpgsql
security definer
set search_path to 'public'
as $fn$
declare
  v_avg_weekly numeric;
  v_profile_age interval;
  v_currency text;
  v_balance numeric;
  v_projected numeric;
  v_accuracy jsonb;
  v_accuracy_line text;
begin
  select b.avg_weekly_spending, now() - b.last_updated_at
    into v_avg_weekly, v_profile_age
  from public.user_behavior_profile b
  where b.user_id = p_user;

  -- ملف مش موجود أو قديم أو صفر = مفيش أساس للتوقع.
  if v_avg_weekly is null or v_avg_weekly <= 0 then
    return;
  end if;
  if v_profile_age is null or v_profile_age > interval '14 days' then
    return;
  end if;

  -- مرة كل ٧ أيام بالكتير.
  if exists (
    select 1 from public.agent_tasks t
    where t.user_id = p_user
      and t.kind = 'spend_forecast'
      and t.created_at > now() - interval '7 days'
  ) then
    return;
  end if;

  select u.currency into v_currency from public.zad_users u where u.id = p_user;

  -- «المتاح» من zad_budget_state، نفس اللي الكارت بيعرضه. التزامات الدورة مخصومة منه خلاص،
  -- فمانضيفهاش على المتوقع تاني. null = لا رصيد ولا حد، والسالب نقص حقيقي يتقال.
  v_balance := (public.zad_budget_state(p_user) ->> 'available')::numeric;
  if v_balance is null then
    return;
  end if;

  v_projected := v_avg_weekly;

  -- ٥.٥: دقة المعدل ده عند العميل ده بالذات، من دفتر التوقعات.
  v_accuracy := public.zad_forecast_accuracy(p_user, 'weekly_spend');
  v_accuracy_line := case
    when coalesce((v_accuracy ->> 'enough')::boolean, false) then format(
      'دقة المعدل ده عندك: آخر %s أسابيع اتقاسوا، الفرق بين المتوقع واللي اتصرف فعلاً كان حوالي %s٪ (الوسيط)، و%s منهم جم في حدود ٢٥٪.',
      v_accuracy ->> 'weeks', v_accuracy ->> 'median_error_pct', v_accuracy ->> 'within_25pct')
    else 'المعدل ده لسه ماتقاسش على صرفك الفعلي (أقل من ٣ أسابيع متسجلة)، فهو تقريبي.'
  end;

  if v_projected <= v_balance then
    return; -- الأسبوع الجاي مغطّى، مفيش داعي لكلام
  end if;

  insert into public.agent_tasks (user_id, kind, task_description, scheduled_for)
  values (
    p_user,
    'spend_forecast',
    format(
      $t$[توقّع الأسبوع الجاي] على معدل صرفك المحسوب (%s %s في الأسبوع)، المتوقع يخرج %s %s والمتاح دلوقتي %s %s.
يعني ناقص حوالي %s %s. اقترح على العميل تعديل بسيط في الأيام الجاية أو تأجيل مصروف مؤجَّل، وقول له الرقم اللي اتبنى عليه الكلام.
%s$t$,
      round(v_avg_weekly, 2), coalesce(v_currency, ''),
      round(v_projected, 2), coalesce(v_currency, ''),
      round(v_balance, 2), coalesce(v_currency, ''),
      round(v_projected - v_balance, 2), coalesce(v_currency, ''),
      v_accuracy_line
    ),
    now()
  )
  on conflict (user_id, kind, ((created_at at time zone 'UTC')::date))
    where kind in (
      'spending_ahead', 'med_followup', 'bill_reminder',
      'warranty_reminder', 'home_weekly_digest', 'listener_gap_alert',
      'spend_forecast'
    )
  do nothing;
exception
  when unique_violation then
    return;
  when others then
    raise;
end;
$fn$;

revoke execute on function public._agent_spend_forecast_for_user(uuid) from public, anon, authenticated;
grant execute on function public._agent_spend_forecast_for_user(uuid) to service_role;
