-- =============================================================================
-- 05: Settings columns for the logo, home page photo and postal code
--
-- Databases created from an early version of 01_schema.sql are missing the
-- logo / home photo columns, so uploading them in Cafe Settings fails with
-- "Could not find the 'logo_url' column of 'settings' in the schema cache".
--
-- Run this ONCE in the Supabase SQL Editor. Safe to run again: it only adds
-- what's missing and never changes saved data.
-- =============================================================================

-- photos uploaded in Cafe Settings (placeholder shown while empty)
alter table public.settings add column if not exists logo_url       text;
alter table public.settings add column if not exists hero_image_url text;

-- optional postal code for the address (used in Google's business info); empty = left out
alter table public.settings add column if not exists postal_code text;
alter table public.settings drop constraint if exists settings_postal_code_check;
alter table public.settings add constraint settings_postal_code_check
  check (postal_code is null or postal_code ~ '^[0-9A-Za-z -]{3,12}$');

-- Tell the Supabase API about the new columns straight away
-- (this is the "schema cache" in the error message).
notify pgrst, 'reload schema';

-- Check: should list all three columns.
select column_name
from information_schema.columns
where table_schema = 'public' and table_name = 'settings'
  and column_name in ('logo_url', 'hero_image_url', 'postal_code')
order by column_name;
