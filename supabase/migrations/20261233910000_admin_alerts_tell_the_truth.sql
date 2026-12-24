-- Two of the owner's daily alerts fired on healthy accounts (read from production, 23 December 2026).
--
-- «قراية البنك اتقفلت»: the app sends bank.off at every open without the permission, so accounts that never turned
--   bank reading on were reported as switched off every single day since November, and each of them was told
--   «the permission was removed» again every 4 days (32 times for one account). Now only an account whose last bank
--   state was on counts, and it is told once per switch-off. bank.stalled is unchanged.
-- «حارس الدورة»: a receipt saved under the mall's address while its prices sat under the chain's name counted as a
--   receipt without prices. Prices written around the receipt now count whatever the shop is called.
--
-- Rollback: revert the PR and run the old bodies again (20261107101500, 20261107113000, 20261113080000, 20261233090000).

-- The bank state the account was in just before event [p]; null when it never had one.
create or replace function public.zad_bank_state_before(p public.zad_product_events)
returns text
language sql
stable
security definer
set search_path to 'public'
as $$
  select e.name from zad_product_events e
   where e.user_id = p.user_id and (e.at, e.id) < (p.at, p.id)
     and e.name in ('bank.off', 'bank.flowing', 'bank.silent', 'bank.stalled')
   order by e.at desc, e.id desc
   limit 1;
$$;
revoke all on function public.zad_bank_state_before(public.zad_product_events) from public, anon, authenticated;

do $patch$
declare
  c record;
  v_def text;
begin
  for c in
    select * from (values
      ('public.zad_founder_watch(timestamptz)',
       $a$where name = 'bank.off' and user_id <> c_probe$a$,
       $b$where name = 'bank.off' and public.zad_bank_state_before(zad_product_events) <> 'bank.off' and user_id <> c_probe$b$),
      ('public.zad_founder_problems(timestamptz)',
       $a$filter (where name = 'bank.off')$a$,
       $b$filter (where name = 'bank.off' and public.zad_bank_state_before(zad_product_events) <> 'bank.off')$b$),
      ('public.zad_bank_off_tells()',
       $a$new.name not in ('bank.off', 'bank.stalled') then$a$,
       $b$new.name not in ('bank.off', 'bank.stalled')
     or (new.name = 'bank.off' and coalesce(public.zad_bank_state_before(new), 'bank.off') = 'bank.off') then$b$),
      ('public.zad_loop_guard(timestamptz)',
       $a$and lower(btrim(coalesce(p.store_name, ''))) = lower(btrim(t.merchant_name))
          and p."timestamp" > t.created_at - interval '1 day'$a$,
       $b$and (lower(btrim(coalesce(p.store_name, ''))) = lower(btrim(t.merchant_name))
                 and p."timestamp" > t.created_at - interval '1 day'
               or p."timestamp" between t.created_at - interval '1 hour' and t.created_at + interval '10 minutes')$b$)
    ) as v(fn, old_text, new_text)
  loop
    v_def := pg_get_functiondef(c.fn::regprocedure);
    if position(c.new_text in v_def) > 0 then continue; end if;
    if position(c.old_text in v_def) = 0 then raise exception '%: anchor not found', c.fn; end if;
    execute replace(v_def, c.old_text, c.new_text);
  end loop;
end;
$patch$;
