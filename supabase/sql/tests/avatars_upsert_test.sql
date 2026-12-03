-- 20261203100000: رفع الصورة (upsert، زي Storage API) بينجح لصاحبها أول مرة وتاني مرة، ومحدش بيشوف أو يكتب في مجلد غيره.
\set ON_ERROR_STOP on
set role authenticated;
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000a1","role":"authenticated"}', false);

insert into storage.objects (bucket_id, name, version) values ('avatars', '00000000-0000-0000-0000-0000000000a1/avatar.jpg', '1')
  on conflict (bucket_id, name) do update set version = excluded.version returning *;
insert into storage.objects (bucket_id, name, version) values ('avatars', '00000000-0000-0000-0000-0000000000a1/avatar.jpg', '2')
  on conflict (bucket_id, name) do update set version = excluded.version returning *;

do $$ begin
  assert (select version from storage.objects where bucket_id = 'avatars') = '2', 'owner replaces own picture';
  begin
    insert into storage.objects (bucket_id, name) values ('avatars', '00000000-0000-0000-0000-0000000000b1/avatar.jpg')
      on conflict (bucket_id, name) do update set version = excluded.version;
    raise exception 'wrote into another folder';
  exception when insufficient_privilege then null; end;
end $$;

select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000b1","role":"authenticated"}', false);
do $$ begin
  assert (select count(*) from storage.objects) = 0, 'another account lists nothing';
end $$;
reset role;
