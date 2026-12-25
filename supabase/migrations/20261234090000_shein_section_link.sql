-- A SHEIN card with an idea («ستاير») opens the owner's newest dashboard link. The newest one (one second newer) is a
-- `campaign=goods` link: it lands on one unrelated product. The coupon link is `campaign=main_campaign`: the store's front with
-- the same commission id. It becomes the newest, so every section card and the chat open the store, not a random product.
-- Undo: set its created_at back to '2026-12-01 16:06:00.020085+00'.
update public.zad_affiliate_offers
   set created_at = now()
 where affiliate_url = 'https://onelink.shein.com/62/69xfgvffb9m1' and is_active;
