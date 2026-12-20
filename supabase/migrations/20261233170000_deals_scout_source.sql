-- zad-scout (plan 7.9): offers read from official store pages by the owner's own assistant enter zad_deals as
-- source_kind 'scout'. Only widens the allowed kinds. 'scout' is not a trusted kind (dealFreshness TRUSTED_KINDS),
-- and zad_deal_paused_sources pauses any kind by its own wrong-report rate, so it needs nothing else.
alter table public.zad_deals drop constraint if exists zad_deals_source_kind_check;
alter table public.zad_deals add constraint zad_deals_source_kind_check
  check (source_kind = any (array['receipt', 'search', 'flyer', 'partner', 'youtube', 'instagram', 'email', 'tiktok', 'scout']));
