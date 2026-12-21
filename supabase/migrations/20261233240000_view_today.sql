-- zad_view_today: one ranked list of what Home shows first, so the app, Zado and the bot show the same order with a reason.
-- Reads only zad_view_money / house / pharmacy / pantry (each wrapped, one failing view drops its cards, not the result).
-- Deterministic, no LLM. SECURITY INVOKER: scoped by auth.uid() and RLS inside those views.
-- Rollback: drop function if exists public.zad_view_today();

create or replace function public.zad_view_today()
returns jsonb language plpgsql stable set search_path = public as $$
declare
  v_money jsonb; v_house jsonb; v_pharm jsonb; v_pantry jsonb;
  v_threat text; v_tight boolean := false; v_money_ok boolean := false;
  v_cards jsonb := '[]'::jsonb;
  v_short jsonb := '[]'::jsonb;
  v_dose jsonb; v_appt jsonb;
begin
  begin v_money := public.zad_view_money(); exception when others then v_money := null; end;
  begin v_house := public.zad_view_house(); exception when others then v_house := null; end;
  begin v_pharm := public.zad_view_pharmacy(); exception when others then v_pharm := null; end;
  begin v_pantry := public.zad_view_pantry(); exception when others then v_pantry := null; end;

  begin
    -- dose: pharmacy next_dose {name, at}; the view only returns future doses, so "due now" = within the next hour.
    v_dose := v_pharm -> 'next_dose';
    if coalesce((v_pharm ->> 'ok')::boolean, false) and v_dose is not null and jsonb_typeof(v_dose) = 'object'
       and (v_dose ->> 'at')::timestamptz <= now() + interval '1 hour' then
      v_cards := v_cards || jsonb_build_object('kind', 'dose', 'score', 100,
        'why', 'ميعاد جرعة ' || coalesce(v_dose ->> 'name', 'الدوا') || ' قرّب', 'ref', v_dose);
    end if;
  exception when others then null; end;

  begin
    -- budget: money threat.value (SAFE / UNKNOWN / WATCH / DANGER / OVER). Tight = anything past SAFE/UNKNOWN.
    v_money_ok := coalesce((v_money ->> 'ok')::boolean, false);
    if v_money_ok then
      v_threat := v_money -> 'threat' ->> 'value';
      v_tight := coalesce(v_threat in ('WATCH', 'DANGER', 'OVER'), false);
      if v_threat in ('DANGER', 'OVER') then
        v_cards := v_cards || jsonb_build_object('kind', 'budget', 'score', 90,
          'why', case when v_threat = 'OVER' then 'صرفك عدّى الميزانية' else 'صرفك ماشي أسرع من الميزانية' end,
          'ref', jsonb_build_object('threat', v_threat));
      end if;
    end if;
  exception when others then null; end;

  begin
    -- shortage: pantry items[] (name, level low|out|ok), already ranked worst first.
    if coalesce((v_pantry ->> 'ok')::boolean, false) then
      select coalesce(jsonb_agg(x.name), '[]'::jsonb) into v_short
        from (select i ->> 'name' as name from jsonb_array_elements(v_pantry -> 'items') i
               where i ->> 'level' in ('low', 'out') limit 3) x;
      if jsonb_array_length(v_short) > 0 then
        v_cards := v_cards || jsonb_build_object('kind', 'shortage', 'score', 80,
          'why', 'في أصناف ناقصة أو قربت تخلص', 'ref', v_short);
      end if;
      -- expiring: pantry numbers.expiring_7d.value
      if coalesce((v_pantry -> 'numbers' -> 'expiring_7d' ->> 'value')::numeric, 0) > 0 then
        v_cards := v_cards || jsonb_build_object('kind', 'expiring', 'score', 70,
          'why', 'أصناف صلاحيتها هتخلص، خلّي الشيف يطبخها', 'ref',
          jsonb_build_object('count', (v_pantry -> 'numbers' -> 'expiring_7d' ->> 'value')::numeric));
      end if;
    end if;
  exception when others then null; end;

  begin
    -- appointment: house next_appointment {title, starts_at}, within 24h.
    v_appt := v_house -> 'next_appointment';
    if coalesce((v_house ->> 'ok')::boolean, false) and v_appt is not null and jsonb_typeof(v_appt) = 'object'
       and (v_appt ->> 'starts_at')::timestamptz between now() and now() + interval '24 hours' then
      v_cards := v_cards || jsonb_build_object('kind', 'appointment', 'score', 60,
        'why', 'عندك ميعاد خلال ٢٤ ساعة: ' || coalesce(v_appt ->> 'title', ''), 'ref', v_appt);
    end if;
  exception when others then null; end;

  -- affiliate: at most one, only when the money view answered (a minor gets ok=false) and the budget is not tight.
  if v_money_ok and not v_tight and jsonb_array_length(v_short) > 0 then
    v_cards := v_cards || jsonb_build_object('kind', 'affiliate', 'score', 30,
      'why', 'عرض على ' || (v_short ->> 0),
      'ref', jsonb_build_object('store', 'amazon', 'for', v_short ->> 0));
  end if;

  return jsonb_build_object('ok', true, 'view', 'today', 'budget_tight', v_tight,
    'cards', coalesce((select jsonb_agg(c order by (c ->> 'score')::int desc)
                         from (select c from jsonb_array_elements(v_cards) c
                                order by (c ->> 'score')::int desc limit 6) t), '[]'::jsonb));
end $$;
revoke all on function public.zad_view_today() from public, anon;
grant execute on function public.zad_view_today() to authenticated;
