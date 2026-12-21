-- م١.٦: zad_saving_events. صاحبها يقرا صفه، غيره مايشوفش حاجة، العميل مايكتبش، والكاتب (قفل اشتراك شغّال) بيسجّل مرة واحدة.
-- After the debts_buttons chain, 20261231992000_money_fils_precision.sql, 20261233270000_saving_events.sql, then this file.
\set ON_ERROR_STOP on
create function pg_temp.check(ok boolean, msg text) returns void language plpgsql as $$
begin if ok is not true then raise exception 'FAILED: %', msg; end if; end $$;

insert into auth.users values ('77777777-7777-7777-7777-777777777777'), ('88888888-8888-8888-8888-888888888888');
insert into public.zad_users (id, name, currency) values ('77777777-7777-7777-7777-777777777777', 'أنا', 'SAR'),
  ('88888888-8888-8888-8888-888888888888', 'غيري', 'SAR');
insert into public.zad_subscriptions (id, user_id, title, amount) values
  ('5b000000-0000-0000-0000-000000000001', '77777777-7777-7777-7777-777777777777', 'نتفلكس', 55);

set role authenticated;
select set_config('request.jwt.claims', '{"role":"authenticated","sub":"77777777-7777-7777-7777-777777777777"}', false);

-- the writer: closing an active subscription records its real price once
select pg_temp.check((public.zad_commit_my_intent('subscription.updated', 'sav:1',
  '{"item_id":"5b000000-0000-0000-0000-000000000001","patch":{"is_active":false}}') ->> 'ok')::boolean, 'subscription closed');
select pg_temp.check((select count(*) from public.zad_saving_events where kind = 'cancelled_sub' and amount = 55
  and currency = 'SAR' and source_ref = '5b000000-0000-0000-0000-000000000001') = 1, 'owner reads her saving');
select pg_temp.check((public.zad_commit_my_intent('subscription.updated', 'sav:2',
  '{"item_id":"5b000000-0000-0000-0000-000000000001","patch":{"is_active":false}}') ->> 'ok')::boolean, 'closing again is fine');
select pg_temp.check((select count(*) from public.zad_saving_events) = 1, 'and records nothing twice');

-- a client cannot write
do $$ begin
  begin
    insert into public.zad_saving_events (user_id, kind, amount, currency, source_ref)
      values ('77777777-7777-7777-7777-777777777777', 'cheaper_price', 10, 'SAR', 'x');
    raise exception 'FAILED: client insert accepted';
  exception when insufficient_privilege then null; end;
  begin
    update public.zad_saving_events set amount = 9999;
    raise exception 'FAILED: client update accepted';
  exception when insufficient_privilege then null; end;
  begin
    delete from public.zad_saving_events;
    raise exception 'FAILED: client delete accepted';
  exception when insufficient_privilege then null; end;
end $$;

-- someone else reads nothing
select set_config('request.jwt.claims', '{"role":"authenticated","sub":"88888888-8888-8888-8888-888888888888"}', false);
select pg_temp.check((select count(*) from public.zad_saving_events) = 0, 'another user reads nothing');
reset role;
select 'saving_events OK';
