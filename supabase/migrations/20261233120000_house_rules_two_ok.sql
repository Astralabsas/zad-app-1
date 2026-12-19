-- 9.2 دستور البيت (أول قاعدة): طلب شرا أو مصروف من مبلغ معيّن وطالع محتاج موافقة مسؤولين اتنين.
-- مقفولة افتراضياً (two_ok_above = null): مفيش بيت سلوكه بيتغيّر من غير ما يختار. الحارس في باب الموافقة نفسه،
-- فنسخة قديمة من التطبيق مابتعدّيهاش. zad_decide_purchase_request نسخة 20261005231147 والفرق بلوك «دستور البيت» بس.
-- الموافقة الأولى في جدول مقفول مش في metadata، لأن صاحب الطلب هو اللي بيكتب الـmetadata.
-- المستهلك: إعداد جنب «وقفة التفكير» في شاشة العيلة (نفس الـPR).
-- الرجوع: update public.family_groups set two_ok_above = null;

alter table public.family_groups add column if not exists two_ok_above numeric;
alter table public.family_groups drop constraint if exists family_groups_two_ok_above_check;
alter table public.family_groups add constraint family_groups_two_ok_above_check check (two_ok_above > 0);

create table if not exists public.zad_purchase_approvals (
  message_id uuid not null references public.chat_messages(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  approved_at timestamptz not null default now(),
  primary key (message_id, user_id)
);
alter table public.zad_purchase_approvals enable row level security;
revoke all on public.zad_purchase_approvals from public, anon, authenticated;

-- المسؤول بس، لبيته هو، ولازم مسؤولين اتنين. null = قفل القاعدة. باقي المسؤولين بيتبلّغوا بأي تغيير،
-- عشان محدش يفك القاعدة لوحده في السر.
create or replace function public.zad_set_two_ok_above(p_amount numeric)
returns jsonb language plpgsql security definer set search_path = public as $$
declare v_family uuid; v_old numeric;
begin
  if auth.uid() is null then raise exception 'authentication required' using errcode = '42501'; end if;
  if p_amount = 'NaN'::numeric or p_amount <= 0 or p_amount > 1000000000 then
    return jsonb_build_object('ok', false, 'reason', 'invalid_input');
  end if;
  select family_id into v_family from public.family_members where user_id = auth.uid() and is_home;
  if v_family is null then return jsonb_build_object('ok', false, 'reason', 'no_family'); end if;
  if not public.zad_is_family_admin(v_family) then return jsonb_build_object('ok', false, 'reason', 'not_an_admin'); end if;
  if p_amount is not null and (select count(distinct user_id) from public.family_members
      where family_id = v_family and role = 'admin' and user_id is not null) < 2 then
    return jsonb_build_object('ok', false, 'reason', 'need_two_admins');
  end if;
  select two_ok_above into v_old from public.family_groups where id = v_family for update;
  if v_old is distinct from p_amount then
    update public.family_groups set two_ok_above = p_amount where id = v_family;
    insert into public.app_notifications (user_id, title, message)
    select distinct m.user_id, 'قاعدة الصرف اتغيّرت',
           case when p_amount is null then 'موافقة اتنين على الصرف اتقفلت.'
                else 'أي طلب من ' || p_amount || ' وطالع محتاج موافقة مسؤولين اتنين.' end
      from public.family_members m
     where m.family_id = v_family and m.role = 'admin' and m.user_id is not null and m.user_id <> auth.uid();
  end if;
  return jsonb_build_object('ok', true, 'amount', p_amount);
end;
$$;
revoke all on function public.zad_set_two_ok_above(numeric) from public, anon;
grant execute on function public.zad_set_two_ok_above(numeric) to authenticated;

create or replace function public.zad_decide_purchase_request(p_message uuid, p_approve boolean)
returns jsonb language plpgsql security definer set search_path = public as $$
declare
  v_msg public.chat_messages%rowtype;
  v_meta jsonb;
  v_amount numeric;
  v_status text;
  v_allowance boolean;
  v_sender uuid;
  v_sender_user uuid;
  v_balance numeric;
  v_pause smallint;
begin
  if auth.uid() is null then
    raise exception 'authentication required' using errcode = '42501';
  end if;
  if p_approve is null then
    return jsonb_build_object('ok', false, 'reason', 'invalid_input');
  end if;

  select * into v_msg from public.chat_messages where id = p_message for update;
  if not found or not exists (
    select 1 from public.family_members
    where user_id = auth.uid() and family_id = v_msg.family_id
  ) then
    return jsonb_build_object('ok', false, 'reason', 'not_found');
  end if;
  if not public.zad_is_family_admin(v_msg.family_id) then
    return jsonb_build_object('ok', false, 'reason', 'not_an_admin');
  end if;
  if v_msg.message_type is distinct from 'PURCHASE_REQUEST' then
    return jsonb_build_object('ok', false, 'reason', 'not_a_request');
  end if;

  begin
    v_meta := v_msg.metadata::jsonb;
    v_amount := (v_meta ->> 'amount')::numeric;
  exception when others then
    return jsonb_build_object('ok', false, 'reason', 'invalid_request');
  end;
  if coalesce(v_meta ->> 'status', '') <> 'PENDING' then
    return jsonb_build_object('ok', true, 'already', true, 'status', v_meta ->> 'status');
  end if;
  if v_amount is null or v_amount <= 0 then
    return jsonb_build_object('ok', false, 'reason', 'invalid_request');
  end if;

  v_allowance := coalesce(v_meta ->> 'kind', 'purchase') = 'allowance';

  select id, user_id, balance into v_sender, v_sender_user, v_balance
  from public.family_members
  where id::text = v_msg.sender_id and family_id = v_msg.family_id
  for update;

  -- وقفة التفكير (20261005231147): شرا مش مصروف، والعيلة مشغّلاها، والطلب لسه ماكملش المدة ⇒ يفضل معلّق.
  -- الرفض مسموح في أي وقت، والمسؤول يقدر يقفل الوقفة نفسها (zad_set_purchase_pause).
  select coalesce(purchase_pause_hours, 0) into v_pause from public.family_groups where id = v_msg.family_id;
  if p_approve and not v_allowance and coalesce(v_pause, 0) > 0
     and v_msg.created_at > now() - make_interval(hours => v_pause) then
    return jsonb_build_object(
      'ok', false, 'reason', 'cooling_off',
      'ready_at', v_msg.created_at + make_interval(hours => v_pause));
  end if;

  -- A purchase the child cannot afford stays pending: the parent is told to send
  -- an allowance first, and no balance goes below zero.
  if p_approve and not v_allowance and v_sender is not null
     and coalesce(v_balance, 0) < v_amount then
    return jsonb_build_object(
      'ok', false, 'reason', 'insufficient_balance',
      'balance', coalesce(v_balance, 0), 'amount', v_amount);
  end if;

  -- دستور البيت (9.2): مبلغ من الحد وطالع محتاج مسؤولين اتنين. الأول بيتسجل والطلب يفضل معلّق من غير أي خصم.
  -- لو مابقاش فيه غير مسؤول واحد، موافقته تكفي (الطلب مايتحبسش للأبد).
  if p_approve and v_amount >= (select two_ok_above from public.family_groups where id = v_msg.family_id)
     and (select count(distinct user_id) from public.family_members
           where family_id = v_msg.family_id and role = 'admin' and user_id is not null) >= 2 then
    insert into public.zad_purchase_approvals (message_id, user_id) values (p_message, auth.uid()) on conflict do nothing;
    if not exists (
      select 1 from public.zad_purchase_approvals a
        join public.family_members m on m.user_id = a.user_id and m.family_id = v_msg.family_id and m.role = 'admin'
       where a.message_id = p_message and a.user_id <> auth.uid()) then
      return jsonb_build_object('ok', false, 'reason', 'needs_second_approval', 'amount', v_amount);
    end if;
  end if;

  v_status := case when p_approve then 'APPROVED' else 'REJECTED' end;

  perform set_config('zad.family_ledger', 'on', true);

  update public.chat_messages
  set metadata = (v_meta || jsonb_build_object(
        'status', v_status, 'decided_by', auth.uid(), 'decided_at', now()))::text
  where id = p_message;

  if p_approve and v_sender is not null then
    update public.family_members
    set balance = coalesce(balance, 0)
                  + case when v_allowance then v_amount else -v_amount end
    where id = v_sender
    returning balance into v_balance;
  end if;

  if v_sender_user is not null then
    insert into public.app_notifications (user_id, title, message)
    values (v_sender_user,
            case when p_approve then 'موافق! ✅' else 'الطلب اترفض' end,
            case
              when p_approve and v_allowance
                then 'اتحوّلك ' || v_amount || ' مصروف، ورصيدك بقى ' || v_balance || '.'
              when p_approve
                then 'اتوافق على طلبك واتخصم ' || v_amount || ' من رصيدك.'
              else 'طلبك بـ ' || v_amount || ' ماتوافقش عليه.'
            end);
  end if;

  perform set_config('zad.family_ledger', 'off', true);

  return jsonb_build_object(
    'ok', true, 'already', false, 'status', v_status,
    'kind', case when v_allowance then 'allowance' else 'purchase' end,
    'credited', case when p_approve and v_allowance and v_sender is not null
                     then v_amount else 0 end,
    'debited', case when p_approve and not v_allowance and v_sender is not null
                    then v_amount else 0 end,
    'balance', v_balance);
end;
$$;
revoke all on function public.zad_decide_purchase_request(uuid, boolean) from public, anon;
grant execute on function public.zad_decide_purchase_request(uuid, boolean) to authenticated;
