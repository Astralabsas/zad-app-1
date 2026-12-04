-- =====================================================
-- شات العيلة: قواعد القاصر في السيرفر (U2، ٢٠٢٦-١١-٢٩).
-- جرد وضع الأطفال كشف إن الشات مفيهوش أي قاعدة لقاصر. الشات نفسه مفتوح له (رسالة، طلب شراء، SOS)،
-- لكن: ماينفعش يبدأ تصويت، ولا يبعت رسالة أطول من ١٠٠٠ حرف، ولا يثبّت رسالة.
-- نفس تعريف الـguard الأحدث (20261004130000) + القواعد دي بس. اللي بيعيد تعريفه بعد كده لازم ينسخ من الأحدث.
-- =====================================================

create or replace function public.zad_chat_messages_guard()
returns trigger
language plpgsql
security definer
set search_path to 'public'
as $function$
declare
  v_meta jsonb;
begin
  if auth.uid() is null or public.zad_family_ledger_open() then return new; end if;

  if tg_op = 'INSERT' then
    -- باسمك أو باسم زاد بس (ZAD_LIVING_BRAIN.md الشريحة ٣): العقل بيقرا الرسالة على إنها من
    -- صاحب sender_id، وموافقته هو اللي بتسمح.
    if coalesce(new.sender_id, '') <> 'zad_ai' and not exists (
      select 1 from public.family_members
       where id::text = new.sender_id and user_id = auth.uid()
         and family_id = new.family_id
    ) then
      raise exception 'message_in_own_name_only' using errcode = '42501';
    end if;
    if new.message_type = 'PURCHASE_REQUEST' then
      -- In the sender's own name: approval debits the sender.
      if not exists (
        select 1 from public.family_members
        where id::text = new.sender_id and user_id = auth.uid()
          and family_id = new.family_id
      ) then
        raise exception 'request_in_own_name_only' using errcode = '42501';
      end if;
      begin
        v_meta := new.metadata::jsonb;
      exception when others then
        raise exception 'invalid_request' using errcode = '22023';
      end;
      if coalesce(v_meta ->> 'status', '') <> 'PENDING'
         or coalesce((v_meta ->> 'amount')::numeric, 0) <= 0 then
        raise exception 'invalid_request' using errcode = '22023';
      end if;
    end if;
    -- قاصر (٢٠٢٦-١١-٢٩، جرد وضع الأطفال): الشات مفتوح له، بس مايبدأش تصويت ولا يبعت رسالة أطول من ١٠٠٠ حرف.
    -- الطلب (PURCHASE_REQUEST) والرسالة العادية والـSOS تفضل مفتوحة. القفل هنا في السيرفر مش في الواجهة.
    if coalesce(new.sender_id, '') <> 'zad_ai' and public.zad_i_am_minor() then
      if new.message_type = 'POLL' then
        raise exception 'minor_cannot_start_poll' using errcode = '42501';
      end if;
      if char_length(coalesce(new.message, '')) > 1000 then
        raise exception 'message_too_long' using errcode = '22023';
      end if;
    end if;
    -- تصويت العيلة (20261004130000): سؤال واختيارات بحدود، ومن غير أصوات جاهزة ولا نتيجة جاهزة.
    if new.message_type = 'POLL' then
      if not public.zad_family_poll_shape_ok(new.metadata) then
        raise exception 'invalid_poll' using errcode = '22023';
      end if;
    end if;
    return new;
  end if;

  -- قاصر مايثبّتش رسايل (٢٠٢٦-١١-٢٩): التثبيت لولي الأمر والبالغين.
  if new.is_pinned is distinct from old.is_pinned and public.zad_i_am_minor() then
    raise exception 'minor_cannot_pin' using errcode = '42501';
  end if;

  -- What a message says, and who it is from, never change from the app.
  if new.message is distinct from old.message
     or new.sender_id is distinct from old.sender_id
     or new.family_id is distinct from old.family_id
     or new.message_type is distinct from old.message_type then
    raise exception 'messages_are_not_edited' using errcode = '42501';
  end if;

  -- Pins and reactions stay open; what a request says is decided on the server.
  if (old.message_type = 'PURCHASE_REQUEST' or new.message_type = 'PURCHASE_REQUEST')
     and new.metadata is distinct from old.metadata then
    raise exception 'requests_are_decided_on_the_server' using errcode = '42501';
  end if;
  -- A poll's votes and result too (20261004130000): each member votes for themself through
  -- zad_family_poll_vote; nobody rewrites another member's vote, the question or the options.
  if (old.message_type = 'POLL' or new.message_type = 'POLL')
     and new.metadata is distinct from old.metadata then
    raise exception 'polls_change_on_the_server' using errcode = '42501';
  end if;
  return new;
end;
$function$;
