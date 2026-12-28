-- 20261234190000_offers_every_day (applied twice).
\set ON_ERROR_STOP on
do $$
declare
  j record;
  t text;
  ran text[] := '{}';
begin
  assert not exists (select 1 from cron.job where command like '%isodow%'), 'no Thursday left';
  assert (select schedule from cron.job where jobname = 'trends-week') = '17 9 * * *', 'trends every day';
  assert (select count(*) from cron.job c join public.jobs_before b using (jobname) where c.schedule = b.schedule) >= 4, 'the other times stay';

  -- Outside a season, at each time the job is called: what is really sent in one day.
  for j in select * from cron.job where jobname like 'deals-%' loop
    for t in select lpad(h, 2, '0') || lpad(m, 2, '0')
               from unnest(string_to_array(split_part(j.schedule, ' ', 2), ',')) h, unnest(string_to_array(split_part(j.schedule, ' ', 1), ',')) m loop
      execute replace(j.command, 'to_char(now() at time zone ''UTC'', ''HH24MI'')', quote_literal(t));
      if (select count(*) from net.sent) > cardinality(ran) then ran := ran || (j.jobname || ' ' || t); end if;
    end loop;
  end loop;
  assert (select array_agg(r order by r) from unnest(ran) r) = array['deals-search-weekly 0341', 'deals-search-weekly 0351',
    'deals-tiktok-daily 1023', 'deals-youtube-weekly 0617', 'deals-youtube-weekly 0627'], ran::text;

  perform set_config('test.season', 'on', true);
  delete from net.sent;
  for j in select * from cron.job where jobname like 'deals-%' loop execute j.command; end loop;
  assert (select count(*) from net.sent) = 4, 'in a season every run works';
end $$;
