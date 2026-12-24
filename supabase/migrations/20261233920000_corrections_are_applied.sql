-- تصحيح العميل بيتطبّق المرة الجاية (ZAD_ONE_PRODUCT_PLAN ٣).
--
-- العميل يغيّر فئة «كارفور» من «أخرى» لـ«البقالة»، والتصحيح يتسجل في zad_corrections — وبعدها كان بيتقري في الامتحان
-- الليلي والإحصائيات بس. إشعار البنك الجاي من نفس المحل كان بيرجع «أخرى» تاني. دلوقتي آخر تصحيح للمحل (أو للاسم لو
-- مفيش محل) بيتحط على الحركة الجديدة وهي بتتكتب، في مكان واحد لكل القنوات: الشات، وتليجرام، والفاتورة، وإشعار البنك.
--
-- بيتطبق بس لو الحركة جاية من غير فئة أو بنفس الغلطة اللي العميل صلّحها. فئة تالتة بتفضل زي ما هي: ممكن العميل يكون
-- قالها في الرسالة نفسها. واللي العميل كاتبه بإيده في التطبيق (auth.uid() ومن غير source_type) مابيتلمسش.
-- الاسم «learned» بعد «canonical» في الترتيب، فالمقارنة بتحصل بعد توحيد اسم الفئة.
--
-- الرجوع: drop trigger zad_transactions_learned_category on public.zad_transactions;

create or replace function public.zad_transactions_learned_category()
returns trigger
language plpgsql
security definer
set search_path to 'public'
as $$
declare
  v_wrong text;
  v_right text;
begin
  if auth.uid() is not null and new.source_type is null then
    return new;
  end if;
  select c.wrong, c.right_answer into v_wrong, v_right
    from public.zad_corrections c
   where c.user_id = new.user_id and c.kind = 'category'
     and public.zad_arabic_norm(c.subject) = public.zad_arabic_norm(
           left(public.zad_redact_lesson(coalesce(nullif(btrim(new.merchant_name), ''), new.title)), 120))
   order by c.created_at desc
   limit 1;
  if found and (coalesce(new.category, 'أخرى') = 'أخرى' or new.category = v_wrong) then
    new.category := public.zad_canonical_category(v_right);
  end if;
  return new;
exception when others then
  -- الحركة هي الأصل: درس مكسور مايمنعش تسجيل فلوس.
  raise warning 'learned category skipped: %', sqlerrm;
  return new;
end;
$$;

revoke all on function public.zad_transactions_learned_category() from public, anon, authenticated;

drop trigger if exists zad_transactions_learned_category on public.zad_transactions;
create trigger zad_transactions_learned_category
  before insert on public.zad_transactions
  for each row execute function public.zad_transactions_learned_category();
