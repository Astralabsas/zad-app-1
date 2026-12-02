-- E26d: الأب يعرف مخزون العيلة، ويشوف فرد بعيد (طالب بره / مغترب): دواه وصرفه ومخزنه. قراية بس، ومابتكتبش في أي جدول.
--
-- القواعد (نفس zad_member_card وzad_view_family):
--  * family_id عمره ما بييجي من العميل: عيلة المنادي من get_my_family_ids()، والفرد لازم يبقى في إحداها.
--  * القاصر مايشوفش حاجة عن غيره (ok=false, reason='minor_no_access').
--  * فرد role='child': لولي أمره (admin في عيلته) بس، وغير كده نفس رد «مش موجود» (مانأكدش وجوده). فلوس الطفل مخفية
--    كلها (spending مابيطلعش خالص، مش بس بدون موافقة).
--  * بالغ: الدوا = موافقة 'medicines' (كل أدويته) أو الصيدلية المنزلية المفتوحة للبالغين (اللي مش is_private بس)؛
--    الصرف = موافقة 'spending' بس، وإجمالي ٣٠ يوم وأعلى ٣ فئات، عمره ما بيطلع معاملات. اللي من غير موافقة بيرجع في locked[]
--    (الشاشة تقول «محتاج موافقته»، مش «مفيش»).
--  * المخزن: صفوف zad_inventory اللي RLS بتفتحها أصلاً لأفراد العيلة (family_id في عيلة المنادي). مفيش أسعار.
-- أرقام الشاشة كلها من هنا: Dart بيعرض.

create or replace function public.zad_safe_date(p text)
returns date language plpgsql immutable as $$
begin
  if p is null or p !~ '^\d{4}-\d{2}-\d{2}' then return null; end if;
  return left(p, 10)::date;
exception when others then return null;
end $$;

-- ملخص مخزون عيلة المنادي + توزيعه على الأفراد (اللي يتشاف منهم بس).
create or replace function public.zad_view_family_stock()
returns jsonb language plpgsql stable security definer set search_path = public, pg_temp as $$
declare
  v_me uuid := auth.uid();
  v_total int; v_low int; v_out int; v_exp int;
  v_low_items jsonb; v_members jsonb;
begin
  if v_me is null then raise exception 'not_authenticated' using errcode = '42501'; end if;
  if public.zad_is_minor_user(v_me) then
    return jsonb_build_object('ok', false, 'reason', 'minor_no_access');
  end if;
  select count(*),
         count(*) filter (where i.low_stock_threshold is not null and i.quantity <= i.low_stock_threshold and i.quantity > 0),
         count(*) filter (where coalesce(i.quantity, 0) <= 0),
         count(*) filter (where public.zad_safe_date(i.expiry_date) between current_date and current_date + 7)
    into v_total, v_low, v_out, v_exp
    from public.zad_inventory i
   where i.family_id in (select public.get_my_family_ids());

  select coalesce(jsonb_agg(jsonb_build_object('name', x.item_name, 'quantity', x.quantity, 'owner_id', x.user_id)
                            order by x.quantity, x.item_name), '[]'::jsonb)
    into v_low_items
    from (select i.item_name, i.quantity, i.user_id from public.zad_inventory i
           where i.family_id in (select public.get_my_family_ids())
             and i.low_stock_threshold is not null and i.quantity <= i.low_stock_threshold
           order by i.quantity, i.item_name limit 8) x;

  -- توزيع على الأفراد: الطفل لولي أمره بس (نفس قاعدة zad_member_card).
  select coalesce(jsonb_agg(jsonb_build_object('user_id', m.user_id, 'is_me', m.user_id = v_me, 'items', m.items, 'low', m.low)
                            order by (m.user_id = v_me) desc, m.items desc), '[]'::jsonb)
    into v_members
    from (
      select i.user_id, count(*) as items,
             count(*) filter (where i.low_stock_threshold is not null and i.quantity <= i.low_stock_threshold) as low
        from public.zad_inventory i
       where i.family_id in (select public.get_my_family_ids())
         and (i.user_id = v_me
              or not exists (select 1 from public.family_members c
                              where c.user_id = i.user_id and c.role = 'child'
                                and c.family_id in (select public.get_my_family_ids()))
              or public.zad_i_guard(i.user_id))
       group by i.user_id
    ) m;

  return jsonb_build_object('ok', true, 'view', 'family_stock',
    'items', v_total, 'low', v_low, 'out', v_out, 'expiring_7d', v_exp,
    'low_items', v_low_items, 'members', v_members);
end $$;
revoke all on function public.zad_view_family_stock() from public, anon;
grant execute on function public.zad_view_family_stock() to authenticated;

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
  v_n numeric;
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

  return jsonb_build_object('ok', true, 'view', 'remote_member', 'user_id', p_subject,
    'kind', case when v_child then 'child' else 'adult' end,
    'sections', to_jsonb(v_sections), 'locked', to_jsonb(v_locked),
    -- عملة الفرد نفسه (المغترب بيصرف بعملة بلده): الرقم من غيرها مضلل.
    'currency', (select u.currency from public.zad_users u where u.id = p_subject),
    'stock', v_stock, 'medicines', v_meds, 'spending', v_spending);
end $$;
revoke all on function public.zad_view_remote_member(uuid) from public, anon;
grant execute on function public.zad_view_remote_member(uuid) to authenticated;
