-- 20261234040000_voice_and_home_state_pace.
\set ON_ERROR_STOP on
create table zad_voice_moments (status text, moment text, created_at timestamptz default now());
do $$
declare
  c text;
begin
  select command into c from cron.job where jobname = 'voice-moments-backlog' and schedule = '* * * * *';
  execute c;
  insert into zad_voice_moments (status, moment) values ('pending', 'morning_greeting');
  execute c;
  assert (select count(*) from net.sent) = 0, 'quiet while nothing has waited a minute';
  insert into zad_voice_moments (status, moment, created_at) values ('pending', 'morning_greeting', now() - interval '2 minutes');
  execute c;
  assert (select count(*) from net.sent where body->>'action' = 'process_voice_moments') = 1, 'runs while a row waits';
end $$;
