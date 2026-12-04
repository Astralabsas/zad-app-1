-- E26d (تكملة): الفرد «البعيد» حالة حقيقية من السيرفر، وطلب الإذن من الكارت.
--  * remote = السمة المفتوحة student_abroad أو travelling (E26a) على فرد البيت اللي هو الفرد نفسه (kind='self') أو
--    المربوط بحسابه (linked_user_id) من بيت واحد من أفراد عيلة المنادي. الشاشة بتقول «بعيد» بس لما remote=true.
--  * pending = النطاقات اللي المنادي طلبها وفيه رد مستني، askable = المقفول منها واللي لسه ماتطلبش، والبالغ بس:
--    الطفل مالوش askable أبداً. الطلب نفسه بيروح لـzad_family_request_share الموجودة (مفيش كتابة جديدة).
-- باقي الجسم نسخة 20261202070000 بالحرف.

-- فرد واحد بعين المنادي: مخزنه، دواه، صرفه (حسب الموافقة والقواعد فوق).
create or replace function public.zad_view_remote_member(p_subject uuid)
returns jsonb language plpgsql stable security definer set search_path = public, pg_temp as $$
declare
  v_me uuid := auth.uid();
  fm public.family_members%rowtype;
  v_child boolean;
  v_meds_all boolean; v_meds_open boolean; v_spend boolean;
  v_sections text[] := '{}'; v_locked text[] := '{}';
  v_stock jsonb; v_meds jsonb; v_spending jsonb;
  v_n numeric; v_remote boolean; v_pending text[]; v_askable text[];
begin
  if v_me is null then raise exception 'not_authenticated' using errcode = '42501'; end if;
  if public.zad_is_minor_user(v_me) then
    return jsonb_build_object('ok', false, 'reason', 'minor_no_access');
  end if;
  if p_subject is null or p_subject = v_me then
    return jsonb_build_object('ok', false, 'reason', 'member_not_found');
  end if;
  select f.* into fm from public.family_members f
   where f.user_id = p_subject and f.family_id in (select public.get_my_family_ids())
   order by f.created_at, f.id limit 1;
  if not found then return jsonb_build_object('ok', false, 'reason', 'member_not_found'); end if;
  v_child := fm.role = 'child';
  if v_child and not public.zad_i_guard(p_subject) then
    return jsonb_build_object('ok', false, 'reason', 'member_not_found');
  end if;

  -- المخزن
  select jsonb_build_object(
           'items', count(*),
           'low', count(*) filter (where i.low_stock_threshold is not null and i.quantity <= i.low_stock_threshold),
           'low_items', coalesce((
              select jsonb_agg(jsonb_build_object('name', l.item_name, 'quantity', l.quantity) order by l.quantity, l.item_name)
                from (select item_name, quantity from public.zad_inventory z
                       where z.user_id = p_subject and z.family_id in (select public.get_my_family_ids())
                         and z.low_stock_threshold is not null and z.quantity <= z.low_stock_threshold
                       order by quantity, item_name limit 8) l), '[]'::jsonb))
    into v_stock
    from public.zad_inventory i
   where i.user_id = p_subject and i.family_id in (select public.get_my_family_ids());
  v_sections := array_append(v_sections, 'stock');

  -- الدوا
  if v_child then
    v_meds_all := public.zad_family_share_granted(v_me, p_subject, 'medicines');
    v_meds_open := false;
  else
    v_meds_all := public.zad_family_share_granted(v_me, p_subject, 'medicines');
    v_meds_open := public.zad_family_adults_together(p_subject);
  end if;
  if v_meds_all or v_meds_open then
    select jsonb_build_object(
             'active', count(*),
             'low', count(*) filter (where coalesce(p.remaining_quantity, 0) <= 3),
             'missed_7d', (select count(*) from public.zad_pharmacy_doses d
                            join public.zad_pharmacy_items pi on pi.id = d.item_id
                           where d.user_id = p_subject and d.status = 'missed' and d.scheduled_at >= now() - interval '7 days'
                             and (v_meds_all or not coalesce(pi.is_private, false))))
      into v_meds
      from public.zad_pharmacy_items p
     where p.user_id = p_subject and coalesce(p.remaining_quantity, 1) > 0
       and (v_meds_all or not coalesce(p.is_private, false));
    v_sections := array_append(v_sections, 'medicines');
  else
    v_locked := array_append(v_locked, 'medicines');
  end if;

  -- الصرف: مش للطفل أبداً.
  if not v_child then
    v_spend := public.zad_family_share_granted(v_me, p_subject, 'spending');
    if v_spend then
      select coalesce(sum(amount), 0) into v_n from public.zad_transactions
       where user_id = p_subject and txn_kind = 'expense' and created_at >= now() - interval '30 days';
      select jsonb_build_object('spent_30d', round(v_n, 2), 'top', coalesce((
               select jsonb_agg(jsonb_build_object('category', c.category, 'amount', round(c.total, 2)) order by c.total desc)
                 from (select coalesce(category, 'أخرى') as category, sum(amount) as total
                         from public.zad_transactions
                        where user_id = p_subject and txn_kind = 'expense' and created_at >= now() - interval '30 days'
                        group by 1 order by 2 desc limit 3) c), '[]'::jsonb))
        into v_spending;
      v_sections := array_append(v_sections, 'spending');
    else
      v_locked := array_append(v_locked, 'spending');
    end if;
  end if;

  v_remote := exists (
    select 1 from public.zad_household_traits t
      join public.zad_household_members h on h.id = t.member_id and h.user_id = t.user_id
     where t.trait in ('student_abroad', 'travelling') and t.starts_on <= current_date
       and (t.ends_on is null or t.ends_on >= current_date) and h.archived_at is null
       and ((h.kind = 'self' and h.user_id = p_subject)
            or (h.linked_user_id = p_subject
                and h.user_id in (select f.user_id from public.family_members f
                                   where f.family_id in (select public.get_my_family_ids())))));
  select coalesce(array_agg(s.scope order by s.scope), '{}') into v_pending
    from public.zad_family_shares s
   where s.owner_id = p_subject and s.viewer_id = v_me and s.status = 'pending'
     and s.family_id in (select public.get_my_family_ids());
  v_askable := case when v_child then '{}'
    else coalesce((select array_agg(x order by x) from unnest(v_locked) x where x <> all (v_pending)), '{}') end;

  return jsonb_build_object('ok', true, 'view', 'remote_member', 'user_id', p_subject,
    'remote', v_remote, 'pending', to_jsonb(v_pending), 'askable', to_jsonb(v_askable),
    'kind', case when v_child then 'child' else 'adult' end,
    'sections', to_jsonb(v_sections), 'locked', to_jsonb(v_locked),
    -- عملة الفرد نفسه (المغترب بيصرف بعملة بلده): الرقم من غيرها مضلل.
    'currency', (select u.currency from public.zad_users u where u.id = p_subject),
    'stock', v_stock, 'medicines', v_meds, 'spending', v_spending);
end $$;
revoke all on function public.zad_view_remote_member(uuid) from public, anon;
grant execute on function public.zad_view_remote_member(uuid) to authenticated;
