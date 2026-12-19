-- العميل اللي بيترقى لباقة مدفوعة بيتقاله إيه اللي معاه (طلب المالك ١٩/١٢): ترحيب، يعني إيه محاولة وبتتخصم إزاي، والمزايا.
--
-- تريجر على zad_entitlements، لأن كل طرق الترقية (جوجل بلاي، إشعار التجديد، ترقية المالك بإيده) بتعدّي من zad_set_tier.
-- التجديد بنفس الباقة والنزول لأقل = من غير رسالة. الرسالة صف في app_notifications بـbot_push، فبتوصل التطبيق وتليجرام من
-- نفس المسار الموجود. عدد المحاولات من zad_tiers؛ خصم الصورة والتحليل (٢ و٣) مكتوب في النص زي zad_attempt_cost، والتست بيقارنهم. أي خطأ هنا مايوقفش الترقية.
--
-- الرجوع: drop trigger zad_plan_welcome on public.zad_entitlements;

create or replace function public.zad_plan_welcome_text(p_tier text, p_lang text default 'ar')
returns jsonb language sql stable security definer set search_path = public as $$
  select case p_lang
    when 'en' then jsonb_build_object(
      'title', 'Welcome to Zad ' || n.en,
      'body', 'Your plan is active, thank you. Here is what you have now:' || E'\n\n' ||
        '• ' || t.chat_monthly || ' attempts a month. A message to Zad takes 1, a photo takes 2, a deep analysis takes 3, and voice notes take none.' || E'\n' ||
        '• No ads' || E'\n' || '• Photos and voice notes in the Telegram bot' || E'\n' ||
        '• Your place is kept when it is busy, and Zad remembers more of your conversation' || E'\n\n' ||
        'Try it: send a photo of a receipt, or say «remind me tomorrow at 9 to call the doctor».')
    when 'tr' then jsonb_build_object(
      'title', 'Zad ' || n.en || ' paketine hoş geldin',
      'body', 'Paketin açıldı, teşekkürler. Artık sende olanlar:' || E'\n\n' ||
        '• Ayda ' || t.chat_monthly || ' deneme. Zad''a bir mesaj 1, fotoğraf 2, derin analiz 3 deneme; sesli mesaj deneme harcamaz.' || E'\n' ||
        '• Reklam yok' || E'\n' || '• Telegram botunda fotoğraf ve sesli mesaj' || E'\n' ||
        '• Yoğun saatlerde yerin ayrılı, Zad konuşmanızı daha uzun hatırlar' || E'\n\n' ||
        'Dene: bir fiş fotoğrafı gönder ya da «yarın 9''da doktoru aramamı hatırlat» de.')
    else jsonb_build_object(
      'title', 'أهلاً بيك في الباقة ' || n.ar,
      'body', 'باقتك اتفعّلت، وشكراً على ثقتك. ده اللي معاك دلوقتي:' || E'\n\n' ||
        '• ' || t.chat_monthly || ' محاولة في الشهر. الرسالة لزاد بمحاولة، والصورة باتنين، والتحليل العميق بتلاتة، والفويس مش بيخصم.' || E'\n' ||
        '• من غير إعلانات' || E'\n' || '• صور وفويس في بوت تليجرام' || E'\n' ||
        '• مكانك محجوز وقت الزحمة، وزاد بيفتكر كلامكم أطول' || E'\n\n' ||
        'جرّب: ابعت صورة فاتورة، أو قول «فكّرني بكرة الساعة ٩ أكلم الدكتور».')
    end
    from public.zad_tiers t
   cross join lateral (select case t.tier when 'starter' then 'الأساسية' when 'plus' then 'المتقدمة' else 'العيلة' end as ar,
                              case t.tier when 'starter' then 'Basic' when 'plus' then 'Plus' else 'Family' end as en) n
   where t.tier = p_tier and t.tier <> 'free';
$$;
revoke all on function public.zad_plan_welcome_text(text, text) from public, anon, authenticated;
grant execute on function public.zad_plan_welcome_text(text, text) to service_role;

create or replace function public.zad_plan_welcome()
returns trigger language plpgsql security definer set search_path = public as $$
declare
  v_old int;
  v_new int;
  v_text jsonb;
begin
  begin
    select sort_order into v_old from public.zad_tiers where tier = old.tier;
    select sort_order into v_new from public.zad_tiers where tier = new.tier;
    if coalesce(v_new, 0) > coalesce(v_old, 0) then
      v_text := public.zad_plan_welcome_text(new.tier,
        (select u.ui_language from public.zad_users u where u.id = new.user_id));
      insert into public.app_notifications (user_id, title, message, bot_push, dedupe_key)
      values (new.user_id, v_text ->> 'title', v_text ->> 'body', true, 'plan_welcome:' || new.tier || ':' || now()::date)
      on conflict do nothing;
    end if;
  exception when others then
    raise warning 'zad_plan_welcome: %', sqlerrm;
  end;
  return new;
end;
$$;
revoke all on function public.zad_plan_welcome() from public, anon, authenticated;

drop trigger if exists zad_plan_welcome on public.zad_entitlements;
create trigger zad_plan_welcome
  after update of tier on public.zad_entitlements
  for each row when (old.tier is distinct from new.tier)
  execute function public.zad_plan_welcome();
