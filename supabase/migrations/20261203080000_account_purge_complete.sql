-- مسح الحساب بعد المهلة كان ناقص (وعلى الحي ماكانش بيشتغل خالص).
--
-- • `delete from chat_messages where sender_id = r.user_id`: العمود text ⇒ «operator does not exist: text = uuid»،
--   فكل حساب مستحق كان بيقع ويفضل pending (٣ حسابات مستحقة من ٢٨/١١). وsender_id هو family_members.id مش المستخدم.
-- • جداول من غير مفتاح أجنبي كانت بتفضل: zad_user_budget والطاقة والـbandit وعروض الأهداف وسجل الدعم وسلة المحذوفات.
-- • مراجع للحساب جوه بيانات العيلة (created_by وأخواتها) كانت بتفضل.
-- • ملفات التخزين (avatars وfamily-chat) بتتمسح من الفانكشن account-storage-purge عبر Storage API؛ مسح صفوف
--   storage.objects بالـSQL مابيمسحش الملف نفسه.
--
-- القاعدة: بيانات الحساب اللي بيتمسح بس. بيانات العيلة اللي لسه فيها حساب تاني تفضل (تتنقل له أو يتفضّى المرجع).
-- الحارس على أي جدول جديد: supabase/functions/_schema/account_purge_test.ts.

-- رابط البيتين الشغال بيفضل للبيتين حتى لو صاحب الدعوة مسح حسابه.
alter table public.zad_family_links alter column invited_by drop not null;

create or replace function public.zad_purge_account_data(p_user uuid)
returns void
language plpgsql
security definer
set search_path = public, auth
as $fn$
declare
  v_members uuid[];
  v_families uuid[];
  v_chores uuid[];
  v_email text;
  v_family uuid;
  v_heir uuid;
  v_dead uuid[] := '{}';
  t text;
begin
  select coalesce(array_agg(id), '{}'), coalesce(array_agg(distinct family_id) filter (where family_id is not null), '{}')
    into v_members, v_families
    from family_members where user_id = p_user;
  select to_jsonb(u) ->> 'email' into v_email from auth.users u where u.id = p_user;

  -- ١) مخزن ومشتريات البيت المشترك: بينتقلوا لحساب تاني في نفس العيلة (الأدمن الأول، وبعده الأكبر).
  foreach v_family in array v_families loop
    select m.user_id into v_heir
      from family_members m join auth.users a on a.id = m.user_id
     where m.family_id = v_family and m.user_id <> p_user
     order by (m.role = 'admin') desc nulls last, (m.role is distinct from 'child') desc, m.created_at, m.id
     limit 1;
    if v_heir is null then
      v_dead := v_dead || v_family;
      continue;
    end if;
    update zad_inventory set user_id = v_heir, member_id = zad_self_member(v_heir)
     where user_id = p_user and family_id = v_family;
    -- صنف مفتوح عند الوارث بنفس الاسم: صف اللي بيتمسح مكرر ويتمسح تحت.
    update zad_shopping_list s set user_id = v_heir
     where s.user_id = p_user and s.family_id = v_family
       and not (s.is_purchased = false and exists (
             select 1 from zad_shopping_list o
              where o.user_id = v_heir and o.is_purchased = false
                and lower(trim(both from o.item_name)) = lower(trim(both from s.item_name))));
  end loop;

  -- ٢) مهام العيلة: مهمته هو، ومهمة «هات دوا» بتاعة دوا من صيدليته (فيها اسم الدوا)، ورسايل زاد عنهم.
  select coalesce(array_agg(c.id), '{}') into v_chores
    from family_chores c
   where c.assigned_to = any (v_members)
      or (c.source_kind = 'medicine_refill'
          and c.source_ref in (select i.id from zad_pharmacy_items i where i.user_id = p_user));
  delete from chat_messages m
   where m.sender_id = 'zad_ai'
     and exists (select 1 from unnest(v_chores) x where position(x::text in coalesce(m.metadata, '')) > 0);
  delete from family_chores where id = any (v_chores);
  update family_chores set completed_by = null where completed_by = p_user;
  update family_chores set assigned_by = null where assigned_by = any (v_members);
  update family_chores set reward_paid_to = null where reward_paid_to = any (v_members);

  -- ٣) رسايله (sender_id = صف عضويته) ورسايل مرفقاتها في مجلده.
  delete from chat_messages m
   where m.sender_id = p_user::text
      or m.sender_id in (select x::text from unnest(v_members) x)
      or position('/' || p_user::text || '/' in coalesce(m.metadata, '')) > 0;
  delete from zad_family_message_receipts where user_id = p_user;
  delete from zad_sos_acks where user_id = p_user;
  delete from family_school_timetable where member_id = any (v_members);

  -- ٤) مراجع للحساب جوه صفوف بتاعة غيره: تتفضّى، والصف يفضل.
  update shared_grocery_list set added_by = null where added_by = p_user or added_by = any (v_members);
  update family_groups set created_by = null where created_by = p_user;
  update family_groups set invite_issued_by = null where invite_issued_by = p_user;
  update family_members set invited_by = null where invited_by = p_user;
  delete from family_pending_invites where invited_by = p_user or used_by = p_user;
  delete from zad_family_links where invited_by = p_user and status <> 'active';
  update zad_family_links set invited_by = null where invited_by = p_user;
  update zad_family_links set accepted_by = null where accepted_by = p_user;
  update zad_family_links set revoked_by = null where revoked_by = p_user;
  update zad_guardian_proposals set decided_by = null where decided_by = p_user;
  -- منطقة عملها لطفل: تتنقل لأدمن تاني بدل ما تتمسح مع حسابه (created_by عليه cascade).
  update zad_family_zones z set created_by = h.user_id
    from (select distinct on (m.family_id) m.family_id, m.user_id
            from family_members m join auth.users a on a.id = m.user_id
           where m.role = 'admin' and m.user_id <> p_user
           order by m.family_id, m.created_at, m.id) h
   where z.created_by = p_user and z.member_id <> p_user and h.family_id = z.family_id and h.user_id <> z.member_id;

  -- ٥) صفوفه هو في جداول من غير مفتاح أجنبي على auth.users؛ الباقي بيتمسح مع المستخدم.
  delete from zad_inventory where user_id = p_user;
  delete from zad_transactions where user_id = p_user;
  delete from zad_subscriptions where user_id = p_user;
  delete from zad_shopping_list where user_id = p_user;
  delete from app_notifications where user_id = p_user;
  delete from affiliate_clicks where user_id = p_user;
  delete from affiliate_catalog_requests where user_id = p_user;
  delete from zad_deal_reports where user_id = p_user;
  delete from zad_family_join_attempts where user_id = p_user;
  delete from zad_health_daily where user_id = p_user;
  delete from zad_energy_ledger where user_id = p_user;
  delete from zad_bandit_state where user_id = p_user;
  delete from zad_bandit_shown where user_id = p_user;
  delete from zad_goal_offers where user_id = p_user;
  delete from zad_support_access_log
   where user_id = p_user or query = p_user::text or lower(query) = lower(v_email);

  -- ٦) العيلة: عضويته، ولو مابقاش فيها أي حساب تاني تتمسح كلها (جداول من غير مفتاح على family_groups الأول).
  delete from chat_messages where family_id = any (v_dead);
  delete from family_chores where family_id = any (v_dead);
  delete from family_goals where family_id = any (v_dead);
  delete from shared_grocery_list where family_id = any (v_dead);
  delete from family_school_timetable where family_id = any (v_dead);
  delete from family_members where user_id = p_user;
  delete from family_groups where id = any (v_dead);

  delete from zad_users where id = p_user;
  delete from zad_user_budget where user_id = p_user;

  -- ٧) نسخ ميجريشنز التنظيف القديمة (schema zad_backup)، لو موجودة.
  foreach t in array array[
    'family_members_20261102:user_id', 'family_tasbiha_empty_fam_20261102:user_id',
    'chat_messages_empty_fam_20261102:sender_id', 'shared_grocery_list_20261113:added_by',
    'shared_grocery_list_empty_fam_20261102:added_by'] loop
    if to_regclass('zad_backup.' || split_part(t, ':', 1)) is not null then
      execute format('delete from zad_backup.%I where %I::text = any ($1)', split_part(t, ':', 1), split_part(t, ':', 2))
        using array_append(v_members::text[], p_user::text);
    end if;
  end loop;
  if to_regclass('zad_backup.family_groups_20261102') is not null then
    execute 'update zad_backup.family_groups_20261102 set created_by = null where created_by = $1' using p_user;
  end if;

  -- ٨) سلة المحذوفات (٣٠ يوم) فيها نسخ كاملة من صفوفه.
  delete from zad_trash where user_id = p_user;
  delete from auth.users where id = p_user;
end;
$fn$;
revoke all on function public.zad_purge_account_data(uuid) from public, anon, authenticated, service_role;

-- نفس الدالة القديمة: المستحق بس (pending وميعاده عدّى)، وكل حساب في بلوك لوحده.
create or replace function public.zad_purge_due_accounts()
returns integer
language plpgsql
security definer
set search_path = public, auth
as $fn$
declare
  r record;
  v_count integer := 0;
begin
  perform set_config('zad.delete_context', 'account_purge', true);
  for r in
    select user_id from zad_account_deletions where status = 'pending' and purge_at <= now() order by purge_at
  loop
    begin
      -- قفل الصف: استرجاع الحساب في نفس اللحظة يا يسبق يا يستنى.
      perform 1 from zad_account_deletions
        where user_id = r.user_id and status = 'pending' and purge_at <= now() for update;
      if not found then
        continue;
      end if;
      perform zad_purge_account_data(r.user_id);
      update zad_account_deletions
        set status = 'purged', purged_at = now(), telegram_chat_id = null, last_error = null
        where user_id = r.user_id;
      perform zad_audit_write('account_purged', 'zad_account_deletions', r.user_id::text, r.user_id, null);
      v_count := v_count + 1;
    exception when others then
      update zad_account_deletions set last_error = left(sqlerrm, 300) where user_id = r.user_id;
      raise warning '[zad_purge_due_accounts] %: %', r.user_id, sqlerrm;
    end;
  end loop;
  delete from zad_deletion_audit where event = 'row_delete' and at < now() - interval '180 days';
  return v_count;
end;
$fn$;
revoke all on function public.zad_purge_due_accounts() from public, anon, authenticated;
grant execute on function public.zad_purge_due_accounts() to service_role;

-- ملفات الحسابات اللي اتمسحت ولسه في التخزين. `account-storage-purge` بتمسحها بالـStorage API؛ اللي يقع يرجع تاني
-- بكرة لأن القايمة من الملفات الموجودة نفسها. avatars/<user>/…  وfamily-chat/<family>/<user>/…
create or replace function public.zad_purged_storage_objects(p_limit integer default 500)
returns table (bucket_id text, name text)
language plpgsql
stable
security definer
set search_path = public
as $fn$
begin
  return query
    select o.bucket_id::text, o.name::text
      from storage.objects o
      join public.zad_account_deletions d
        on d.status = 'purged'
       and d.user_id::text = case o.bucket_id
             when 'avatars' then split_part(o.name, '/', 1)
             when 'family-chat' then split_part(o.name, '/', 2)
           end
     where o.bucket_id in ('avatars', 'family-chat')
     order by o.bucket_id, o.name
     limit least(greatest(coalesce(p_limit, 500), 1), 1000);
end;
$fn$;
revoke all on function public.zad_purged_storage_objects(integer) from public, anon, authenticated;
grant execute on function public.zad_purged_storage_objects(integer) to service_role;

-- بعد المسح اليومي (03:41) بربع ساعة. السر نفسه بتاع باقي الكرون (ZAD_PROACTIVE_CRON_SECRET).
do $cron$
begin
  if to_regnamespace('cron') is not null then
    perform cron.unschedule(jobid) from cron.job where jobname = 'account-storage-purge-daily';
    perform cron.schedule(
      'account-storage-purge-daily',
      '56 3 * * *',
      $job$
      select net.http_post(
        url := 'https://auuftqncrjsnyylolhbu.supabase.co/functions/v1/account-storage-purge',
        headers := jsonb_build_object(
          'Content-Type', 'application/json',
          'ZAD-PROACTIVE-CRON-SECRET', public.zad_cron_secret('zad_proactive_cron_secret')
        ),
        body := '{}'::jsonb,
        timeout_milliseconds := 55000
      );
      $job$
    );
  end if;
end
$cron$;
