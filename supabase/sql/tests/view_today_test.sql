\set ON_ERROR_STOP on
create or replace function pg_temp.set_v(p text, b jsonb, boom boolean default false) returns void language sql as
$$ update public.today_fake set body = b, boom = $3 where view_name = p $$;
create or replace function pg_temp.kinds() returns text language sql as
$$ select coalesce(string_agg(c ->> 'kind', ',' order by ord), '') from jsonb_array_elements(public.zad_view_today() -> 'cards') with ordinality t(c, ord) $$;

select pg_temp.set_v('pharmacy', jsonb_build_object('ok', true, 'next_dose', jsonb_build_object('name', 'X', 'at', now() + interval '20 minutes')));
select pg_temp.set_v('money', '{"ok":true,"threat":{"value":"DANGER"}}');
select pg_temp.set_v('pantry', '{"ok":true,"items":[{"name":"رز","level":"low"},{"name":"سكر","level":"ok"}],"numbers":{"expiring_7d":{"value":2}}}');
select pg_temp.set_v('house', jsonb_build_object('ok', true, 'next_appointment', jsonb_build_object('title', 'دكتور', 'starts_at', now() + interval '5 hours')));

do $$ begin
  assert pg_temp.kinds() = 'dose,budget,shortage,expiring,appointment', 'order: ' || pg_temp.kinds();
  assert (public.zad_view_today() ->> 'budget_tight')::boolean, 'tight';
end $$;

-- not tight, shortage present: exactly one affiliate, last.
select pg_temp.set_v('money', '{"ok":true,"threat":{"value":"SAFE"}}');
do $$ begin
  assert pg_temp.kinds() = 'dose,shortage,expiring,appointment,affiliate', 'affiliate: ' || pg_temp.kinds();
  assert public.zad_view_today() -> 'cards' -> 4 -> 'ref' = '{"store":"amazon","for":"رز"}', 'affiliate ref';
end $$;

-- money view down (or a minor, ok=false): no affiliate even with a shortage.
select pg_temp.set_v('money', '{"ok":false,"reason":"minor_no_budget"}');
do $$ begin assert pg_temp.kinds() = 'dose,shortage,expiring,appointment', 'no money: ' || pg_temp.kinds(); end $$;
select pg_temp.set_v('money', '{"ok":true,"threat":{"value":"SAFE"}}');

-- a raising view drops its cards only.
select pg_temp.set_v('pantry', null, true);
do $$ begin
  assert pg_temp.kinds() = 'dose,appointment', 'raising: ' || pg_temp.kinds();
  assert (public.zad_view_today() ->> 'ok')::boolean, 'ok';
end $$;

-- nothing qualifies: calm state.
select pg_temp.set_v('pharmacy', null); select pg_temp.set_v('house', null); select pg_temp.set_v('pantry', null);
do $$ begin assert public.zad_view_today() -> 'cards' = '[]'::jsonb, 'empty'; end $$;
