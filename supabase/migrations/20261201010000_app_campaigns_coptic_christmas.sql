-- =====================================================
-- عيد الميلاد المجيد في مصر (E9): ٠٥/٠١ ← ٠٧/٠١، ذروته ٧ يناير، لحسابات مصر بس.
--
-- نفس جو آخر السنة (ثلج وشجر صنوبر)، من غير إيموجي ولا حكايات، والنص عن تجهيز البيت والعزومات من المتاح.
-- من غير event_name = من غير عدّاد. أولوية 0 فيكسب أجواء آخر السنة (-5) والشتا (-10) في أيامه.
-- on conflict do nothing: اللي اتعدّل من اللوحة مايرجعش لأصله لو الميجريشن اتعادت.
-- =====================================================

insert into public.app_campaigns
  (event_key, target_country, dialect, from_md, to_md, peak_md, season_slug, theme_primary, theme_secondary,
   badge, particles, decor, banner_title, banner_body, cta_text, cta_prompt, priority)
values
  ('coptic_christmas', 'EG', null, '01-05', '01-07', '01-07', null, '#0F3D3E', '#1E3A8A', '', 'snow', 'pines',
   'عيد ميلاد مجيد',
   'جهّز البيت والعزومات من المتاح: اعرف اللي ناقص وحدد مبلغ قبل ما تنزل تشتري.',
   'جهّزني للعزومات',
   'عيد الميلاد قرب: رتّبلي طلبات البيت والعزومات من المتاح، وقول لي اللي ناقص وأصرف كام.',
   0)
on conflict (event_key, coalesce(target_country, '*'), coalesce(dialect, '*')) do nothing;
