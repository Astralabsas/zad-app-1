-- 20261234040000_voice_and_home_state_pace.
\set ON_ERROR_STOP on
create table zad_voice_moments (status text, moment text, created_at timestamptz default now());
do $$
declare
  c text;
begin
  select command into c from cron.job where jobname = 'voice-moments-rain-backlog' and schedule = '* * * * *';
  execute c;
  assert (select count(*) from net.sent) = 0, 'quiet with no rain waiting';
  insert into zad_voice_moments (status, moment) values ('pending', 'rain_soon');
  execute c;
  assert (select count(*) from net.sent where body->>'action' = 'process_voice_moments') = 1, 'runs while rain waits';
end $$;
