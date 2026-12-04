-- E33 7.1 (migration 20261205200000): per-member traits and their privacy rules, on a scratch database:
--
--   psql < supabase/sql/tests/member_traits_scaffold.sql
--   psql < supabase/migrations/20261205200000_member_traits.sql
--   psql < supabase/sql/tests/member_traits_test.sql
--
-- Raises on the first failed check.

\set ON_ERROR_STOP on
do $$ begin
  if exists (select 1 from pg_namespace where nspname in ('storage', 'supabase_functions', 'realtime')) then
    raise exception 'scratch database only — this is a real Supabase database';
  end if;
end $$;

\set QUIET 1
\o /dev/null
create function pg_temp.check(cond boolean, label text) returns void language plpgsql as $$
begin if not coalesce(cond, false) then raise exception 'FAIL: %', label; end if; raise notice 'ok: %', label; end $$;
create function pg_temp.who(p uuid) returns void language plpgsql as $$
begin reset role; perform set_config('request.jwt.claims', json_build_object('sub', p, 'role', 'authenticated')::text, false); set role authenticated; end $$;
create function pg_temp.fails(q text) returns boolean language plpgsql as $$
begin execute q; return false; exception when others then return true; end $$;
grant execute on function pg_temp.who(uuid), pg_temp.check(boolean, text), pg_temp.fails(text) to authenticated;

-- dad = admin, mum = adult member, kid = child account, teen = «member» with a birth year, other = another family.
\set dad '''00000000-0000-0000-0000-0000000000d1'''
\set mum '''00000000-0000-0000-0000-0000000000a1'''
\set kid '''00000000-0000-0000-0000-0000000000c1'''
\set teen '''00000000-0000-0000-0000-0000000000e1'''
\set other '''00000000-0000-0000-0000-0000000000f1'''
\set fam '''00000000-0000-0000-0000-00000000fa01'''
\set fam2 '''00000000-0000-0000-0000-00000000fa02'''
\set mdad '''00000000-0000-0000-0000-00000000bbd1'''
\set mmum '''00000000-0000-0000-0000-00000000bba1'''
\set mkid '''00000000-0000-0000-0000-00000000bbc1'''
\set mteen '''00000000-0000-0000-0000-00000000bbe1'''
\set mnone '''00000000-0000-0000-0000-00000000bb01'''
\set mother '''00000000-0000-0000-0000-00000000bbf1'''

insert into auth.users values (:dad), (:mum), (:kid), (:teen), (:other);
insert into public.zad_users select id from auth.users;
insert into public.family_groups values (:fam), (:fam2);
insert into public.family_members (id, family_id, user_id, role, birth_year) values
  (:mdad, :fam, :dad, 'admin', 1980), (:mmum, :fam, :mum, 'member', 1984), (:mkid, :fam, :kid, 'child', null),
  (:mteen, :fam, :teen, 'member', extract(year from now())::int - 15), (:mnone, :fam, null, 'member', null),
  (:mother, :fam2, :other, 'admin', 1970);

-- mum, kid and teen all have the same rich data.
insert into public.zad_transactions (user_id, amount, category, merchant_name, title, created_at)
select u, 50, 'المطاعم', 'كافيه الركن', 'قهوة', now() - (g || ' days')::interval
  from (values (:mum::uuid), (:kid::uuid), (:teen::uuid), (:dad::uuid)) v(u), generate_series(1, 6) g;
-- health spending and spending on someone else: never a source.
insert into public.zad_transactions (user_id, amount, category, merchant_name, title, for_person, created_at)
select :mum, 90, c, m, 'x', p, now() - (g || ' days')::interval
  from (values ('الرعاية الصحية', 'مركز النور', null), ('المطاعم', 'صيدلية العزبي', null),
               ('الترفيه', 'City Clinic', null), ('الملابس', 'محل لينا', 'لينا')) v(c, m, p),
       generate_series(1, 9) g;
insert into public.zad_obligations (user_id, title, kind) values
  (:mum, 'إيجار المكتب', 'rent'), (:mum, 'قسط المستشفى', 'installment'), (:mum, 'حاجة خاصة', 'other'),
  (:kid, 'إيجار', 'rent');
insert into public.zad_subscriptions (user_id, title) values (:mum, 'نتفليكس'), (:mum, 'تأمين صحي');
insert into public.zad_appointments (user_id, title, kind, recurrence, place_label) values
  (:mum, 'تمرين السباحة', 'personal', 'weekly', 'نادي المعادي'), (:mum, 'جلسة الدكتور', 'personal', 'weekly', null),
  (:mum, 'متابعة', 'medical', 'monthly', null);
insert into public.zad_appointments (user_id, title, kind, recurrence, family_member_id) values
  (:dad, 'توصيل ماما الشغل', 'work', 'daily', :mmum);
insert into public.zad_household_members (id, user_id, display_name, kind) values
  ('00000000-0000-0000-0000-00000000aa01', :mum, 'أنا', 'self'),
  ('00000000-0000-0000-0000-00000000aa02', :kid, 'أنا', 'self');
insert into public.zad_member_facts (user_id, member_id, key, value, source) values
  (:mum, '00000000-0000-0000-0000-00000000aa01', 'likes:شاي', 'بتحب الشاي', 'said'),
  (:mum, '00000000-0000-0000-0000-00000000aa01', 'x', 'استنتاج قديم', 'inferred'),
  (:kid, '00000000-0000-0000-0000-00000000aa02', 'y', 'قالها الطفل', 'said');
\set QUIET 0

-- ── البالغ شايف سماته ────────────────────────────────────────────────────────
select pg_temp.who(:mum);
select pg_temp.check(public.zad_member_traits(:mmum) ->> 'inference' = 'self', 'adult sees own inference without approval');
select pg_temp.check((select array_agg(distinct t ->> 'kind' order by t ->> 'kind') from jsonb_array_elements(public.zad_member_traits(:mmum) -> 'traits') t)
  = array['appointment', 'commitment', 'interest', 'spending'], 'own traits: spending, interest, commitment, appointment');
select pg_temp.check(public.zad_member_traits(:mmum)::text !~ 'صيدلية|Clinic|مركز النور|الرعاية|المستشفى|تأمين صحي|الدكتور|متابعة|محل لينا|حاجة خاصة',
  'no health, other-person or «other kind» data in traits');
select pg_temp.check(public.zad_member_traits(:mmum)::text !~ 'المعادي', 'no place label');
select pg_temp.check(public.zad_member_traits(:mmum)::text ~ 'توصيل ماما الشغل', 'appointment the holder tagged on her counts');
select pg_temp.check((select bool_and(t ->> 'source' is not null and t ->> 'date' is not null) from jsonb_array_elements(public.zad_member_traits(null) -> 'traits') t),
  'every inferred trait has source and date');
select pg_temp.check((select count(*) from jsonb_array_elements(public.zad_member_traits(null) -> 'facts') f where f ->> 'source' = 'said') = 1,
  'own confirmed chat fact shown, the inferred one is not');

-- ── قبل الموافقة: الأدمن مايشوفش أي استنتاج ──────────────────────────────────
select pg_temp.who(:dad);
select pg_temp.check(public.zad_member_traits(:mmum) ->> 'inference' = 'not_approved', 'admin: not approved');
select pg_temp.check(public.zad_member_traits(:mmum) -> 'traits' = '[]'::jsonb and public.zad_member_traits(:mmum) -> 'muted' = '[]'::jsonb
  and public.zad_member_traits(:mmum) -> 'facts' = '[]'::jsonb, 'admin sees nothing of her data before approval');
select pg_temp.check(public.zad_member_trait_verdict(:mmum, 'sub:x', 'wrong') ->> 'reason' = 'not_allowed', 'admin cannot judge before approval');
select pg_temp.check((public.zad_member_trait_add(:mmum, 'بتحب القهوة سادة') ->> 'ok')::boolean, 'admin adds a fact about her');
select pg_temp.check(jsonb_array_length(public.zad_member_traits(:mmum) -> 'facts') = 1, 'admin sees what he added, not her own chat facts');

-- ── الاستنتاج والحساب الخاص للأدمن ───────────────────────────────────────────
select pg_temp.check(public.zad_member_traits(null) ->> 'inference' = 'self' and jsonb_array_length(public.zad_member_traits(null) -> 'traits') > 0,
  'account holder sees own traits with no extra approval');
select pg_temp.who(:mum);
select pg_temp.check(public.zad_member_traits(:mdad) ->> 'reason' = 'not_allowed', 'non-admin cannot read another member');

-- ── القاصر: صفر استنتاج ──────────────────────────────────────────────────────
select pg_temp.who(:dad);
select pg_temp.check(public.zad_member_traits(:mkid) ->> 'inference' = 'minor' and public.zad_member_traits(:mkid) -> 'traits' = '[]'::jsonb,
  'child account: no inference for the holder');
select pg_temp.check(public.zad_member_traits(:mteen) ->> 'inference' = 'minor' and public.zad_member_traits(:mteen) -> 'traits' = '[]'::jsonb,
  'birth year under 18: no inference');
select pg_temp.check((public.zad_member_trait_add(:mkid, 'بيحب الرسم') ->> 'ok')::boolean, 'holder adds a fact about the child');
select pg_temp.check((select jsonb_agg(f ->> 'text') from jsonb_array_elements(public.zad_member_traits(:mkid) -> 'facts') f) = '["بيحب الرسم"]'::jsonb,
  'child: only what the holder added');
select pg_temp.who(:kid);
select pg_temp.check(public.zad_member_traits(null) ->> 'inference' = 'minor' and public.zad_member_traits(null) -> 'traits' = '[]'::jsonb,
  'child sees no inference about self');
select pg_temp.check(public.zad_member_traits(null)::text !~ 'قالها الطفل', 'child: own chat facts not turned into traits');
select pg_temp.check(public.zad_member_trait_add(null, 'x') ->> 'reason' = 'not_allowed', 'child cannot add');
select pg_temp.check(public.zad_member_trait_consent_set('approved') ->> 'reason' = 'minor_no_inference', 'child cannot approve');
select pg_temp.check(public.zad_member_trait_delete((public.zad_member_traits(null) -> 'facts' -> 0 ->> 'id')::uuid) ->> 'reason' = 'not_found',
  'child cannot delete the holder''s note');
select pg_temp.check(public.zad_member_traits(:mmum) ->> 'reason' = 'not_allowed', 'child cannot read an adult');
reset role;
update public.family_members set role = 'admin' where id = :mteen;
select pg_temp.who(:teen);
select pg_temp.check(public.zad_member_traits(:mmum) ->> 'reason' = 'not_allowed', 'a minor admin cannot read an adult');
reset role;
update public.family_members set role = 'member' where id = :mteen;

-- ── فرد من غير حساب ─────────────────────────────────────────────────────────
select pg_temp.who(:dad);
select pg_temp.check(public.zad_member_traits(:mnone) ->> 'inference' = 'no_account' and public.zad_member_traits(:mnone) -> 'traits' = '[]'::jsonb,
  'no account: no inference');
select pg_temp.check((public.zad_member_trait_add(:mnone, 'بيصحى بدري') ->> 'ok')::boolean, 'no account: holder adds');
select pg_temp.check(jsonb_array_length(public.zad_member_traits(:mnone) -> 'facts') = 1, 'no account: holder facts only');

-- ── الموافقة ─────────────────────────────────────────────────────────────────
select pg_temp.who(:mum);
select pg_temp.check((public.zad_member_trait_consent_set('approved') ->> 'ok')::boolean, 'adult approves');
select pg_temp.who(:dad);
select pg_temp.check(public.zad_member_traits(:mmum) ->> 'inference' = 'shared' and jsonb_array_length(public.zad_member_traits(:mmum) -> 'traits') > 0,
  'after approval the admin sees her traits');
select pg_temp.who(:other);
select pg_temp.check(public.zad_member_traits(:mmum) ->> 'reason' = 'not_allowed', 'another family''s admin never sees');
select pg_temp.check(public.zad_member_trait_add(:mmum, 'x') ->> 'reason' = 'not_allowed', 'another family''s admin cannot write');

-- ── صح / غلط / رجّعها ────────────────────────────────────────────────────────
select pg_temp.who(:mum);
select set_config('t.key', (select t ->> 'key' from jsonb_array_elements(public.zad_member_traits(null) -> 'traits') t where t ->> 'kind' = 'interest'), false);
select pg_temp.check((public.zad_member_trait_verdict(null, current_setting('t.key'), 'right') ->> 'ok')::boolean, 'right saved');
select pg_temp.check((select (t ->> 'confirmed')::boolean from jsonb_array_elements(public.zad_member_traits(null) -> 'traits') t where t ->> 'key' = current_setting('t.key')), 'right confirms');
select pg_temp.check((public.zad_member_trait_verdict(null, current_setting('t.key'), 'wrong') ->> 'ok')::boolean, 'wrong saved');
select pg_temp.check(position(current_setting('t.key') in (public.zad_member_traits(null) -> 'traits')::text) = 0
  and position(current_setting('t.key') in (public.zad_member_traits(null) -> 'muted')::text) > 0, 'wrong hides and lists it as muted');
select pg_temp.who(:dad);
select pg_temp.check(position(current_setting('t.key') in public.zad_member_traits(:mmum)::text) = 0, 'her «wrong» hides it from the admin too');
reset role;
update public.zad_member_trait_verdicts set decided_at = now() - interval '29 days';
select pg_temp.who(:mum);
select pg_temp.check(position(current_setting('t.key') in (public.zad_member_traits(null) -> 'traits')::text) = 0, 'still hidden at 29 days');
reset role;
update public.zad_member_trait_verdicts set decided_at = now() - interval '31 days';
select pg_temp.who(:mum);
select pg_temp.check(position(current_setting('t.key') in (public.zad_member_traits(null) -> 'traits')::text) > 0, 'back after 30 days');
select pg_temp.check((public.zad_member_trait_verdict(null, current_setting('t.key'), 'wrong') ->> 'ok')::boolean, 'wrong again');
select pg_temp.check((public.zad_member_trait_verdict(null, current_setting('t.key'), 'clear') ->> 'ok')::boolean, 'clear saved');
select pg_temp.check(position(current_setting('t.key') in (public.zad_member_traits(null) -> 'traits')::text) > 0, 'clear restores');
select pg_temp.check(public.zad_member_trait_verdict(null, 'spend:nothing', 'wrong') ->> 'reason' = 'not_found', 'unknown key refused');
select pg_temp.who(:dad);
select pg_temp.check((public.zad_member_trait_verdict(:mmum, current_setting('t.key'), 'wrong') ->> 'ok')::boolean, 'admin judges after approval');
select pg_temp.check(position(current_setting('t.key') in (public.zad_member_traits(:mmum) -> 'traits')::text) = 0, 'admin «wrong» hides it for him');
select pg_temp.who(:mum);
select pg_temp.check(position(current_setting('t.key') in (public.zad_member_traits(null) -> 'traits')::text) > 0, 'but not for her');

-- ── الإيقاف ──────────────────────────────────────────────────────────────────
select pg_temp.check((public.zad_member_trait_consent_set('stopped') ->> 'ok')::boolean, 'adult stops');
select pg_temp.check(public.zad_member_traits(null) -> 'traits' = '[]'::jsonb and public.zad_member_traits(null) ->> 'inference' = 'stopped', 'stop: nothing computed for her');
select pg_temp.who(:dad);
select pg_temp.check(public.zad_member_traits(:mmum) -> 'traits' = '[]'::jsonb, 'stop: nothing for the admin');

select pg_temp.who(:mum);
select pg_temp.check((public.zad_member_trait_consent_set('clear') ->> 'ok')::boolean, 'clear: back to private');
select pg_temp.check(jsonb_array_length(public.zad_member_traits(null) -> 'traits') > 0, 'she sees her own again');
select pg_temp.who(:dad);
select pg_temp.check(public.zad_member_traits(:mmum) ->> 'inference' = 'not_approved', 'and the admin does not');

-- موافقة مربوطة بالعضوية: خرجت ورجعت = من أول وجديد.
select pg_temp.who(:mum);
select pg_temp.check((public.zad_member_trait_consent_set('approved') ->> 'ok')::boolean, 'approve again');
reset role;
update public.zad_member_trait_consent set approved_member_id = :mother where user_id = :mum;
select pg_temp.who(:dad);
select pg_temp.check(public.zad_member_traits(:mmum) ->> 'inference' = 'not_approved', 'approval for another membership does not carry');

-- ── الأبواب المقفولة ─────────────────────────────────────────────────────────
select pg_temp.who(:dad);
select pg_temp.check(pg_temp.fails('select * from public.zad_member_trait_facts'), 'no direct read of facts');
select pg_temp.check(pg_temp.fails($q$insert into public.zad_member_trait_consent (user_id, status) values ('00000000-0000-0000-0000-0000000000a1', 'approved')$q$), 'nobody approves for her directly');
select pg_temp.check(pg_temp.fails($q$select * from public.zad_member_trait_inferred('00000000-0000-0000-0000-0000000000a1', null)$q$), 'the inference function is not callable');
select pg_temp.check(pg_temp.fails($q$select public.zad_trait_scope(null)$q$), 'helpers are not callable');
reset role;
select set_config('request.jwt.claims', '', false);
set role authenticated;
select pg_temp.check(pg_temp.fails('select public.zad_member_traits(null)'), 'signed out refused');

-- ── التصدير ──────────────────────────────────────────────────────────────────
select pg_temp.who(:mum);
select pg_temp.check(public.zad_export_my_data() -> 'data' -> 'member_traits_about_me' @> '[{"text":"بتحب القهوة سادة"}]'::jsonb, 'export: what the holder wrote about me');
select pg_temp.check(public.zad_export_my_data() -> 'data' ? 'zad_member_trait_consent', 'export: my consent');
select pg_temp.who(:dad);
select pg_temp.check(public.zad_export_my_data() -> 'data' ?& array['zad_member_trait_facts', 'zad_member_trait_verdicts'], 'export: facts and verdicts I wrote');
select pg_temp.check(public.zad_export_my_data()::text !~ 'بتحب الشاي|صيدلية العزبي', 'export: nothing of her own data in his');

-- ── مسح الحساب ───────────────────────────────────────────────────────────────
reset role;
delete from public.family_members where user_id = :mum;
delete from auth.users where id = :mum;
select pg_temp.check(not exists (select 1 from public.zad_member_trait_facts where subject_user_id = :mum)
  and not exists (select 1 from public.zad_member_trait_verdicts where subject_user_id = :mum or user_id = :mum)
  and not exists (select 1 from public.zad_member_trait_consent where user_id = :mum), 'deleting her account removes everything about her');
delete from public.family_members where user_id = :dad;
delete from auth.users where id = :dad;
select pg_temp.check((select count(*) from public.zad_member_trait_facts) = 0, 'deleting the author removes what he wrote');
