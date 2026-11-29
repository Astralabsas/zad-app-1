-- P3.8: إشارات فترات الشرا لكل صنف عند البيت، للعقل والبوت (service role بس). قراية بس، مفيش كتابة.
-- الحساب (وسيط الفترات، الدقة المقاسة، وعد الـ٤٨ ساعة) في `_shared/or/purchaseIntervals.ts`.
--
-- مرات الشرا = قرايات المخزن بـsource='purchase' (الفاتورة والبنك كلاهما بيعدّي من باب الشرا ويكتب قراية)، آخر ١٨٠ يوم
-- من كل أفراد البيت، بنفس اسم الصنف أو اسمه الموحّد. القايمة إشارة قرب بس: الصنف مفتوح (is_purchased = false) عليها.
-- نفس نطاق البيت والأصناف اللي `zad_pantry_forecast_inputs` بتستعمله.

create or replace function public.zad_pantry_purchase_signals(p_user uuid)
returns table (item_name text, purchases jsonb, on_list boolean)
language sql
stable
security definer
set search_path = public
as $$
  with fam as (
    select f.family_id from public.family_members f where f.user_id = p_user
  ),
  home as (
    select p_user as uid
    union
    select m.user_id from public.family_members m where m.family_id in (select family_id from fam) and m.user_id is not null
  ),
  inv as (
    select i.id, i.item_name,
           private.zad_product_canonical_for(p_user, i.item_name) as canon
      from public.zad_inventory i
     where (i.user_id = p_user or (i.family_id is not null and i.family_id in (select family_id from fam)))
       and i.quantity > 0
       and i.restock_mode is distinct from 'occasional'
     order by i.id
     limit 400
  )
  select inv.item_name,
         coalesce((
           select jsonb_agg(o.observed_at order by o.observed_at)
             from public.zad_inventory_observations o
            where o.user_id in (select uid from home)
              and o.source = 'purchase'
              and o.item_name in (inv.canon, inv.item_name)
              and o.observed_at > now() - interval '180 days'
         ), '[]'::jsonb),
         exists (
           select 1 from public.zad_shopping_list s
            where s.user_id in (select uid from home)
              and not coalesce(s.is_purchased, false)
              and s.item_name in (inv.canon, inv.item_name)
         )
    from inv;
$$;

revoke all on function public.zad_pantry_purchase_signals(uuid) from public, anon, authenticated;
grant execute on function public.zad_pantry_purchase_signals(uuid) to service_role;
