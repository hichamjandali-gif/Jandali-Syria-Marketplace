-- Additive, backwards-compatible marketplace listing fields.
-- Existing listing rows and existing prices are preserved.

alter table public.market_listings
  add column if not exists seller_name text;

alter table public.market_listings
  drop constraint if exists market_listings_currency_check;

alter table public.market_listings
  add constraint market_listings_currency_check
  check (currency = any (array[
    'SYP','USD','EUR','JOD','SAR','AED','KWD','IQD','EGP',
    'QAR','BHD','OMR','MAD','DZD','TND','LYD','SDG','LBP','YER'
  ]::text[]));

alter table public.market_listings
  add constraint market_listings_seller_name_check
  check (
    seller_name is null
    or char_length(btrim(seller_name)) between 2 and 80
  );
