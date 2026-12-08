-- =============================================================================
-- 07: Logo size and an optional dark-mode logo (Cafe Settings)
--
--   logo_size      how big the logo is in the website header: sm / md / lg / xl
--                  (default md)
--   logo_dark_url  optional second logo shown when the website is in dark mode
--                  (empty = the normal logo is used, with a light outline)
--
-- Run this ONCE in the Supabase SQL Editor. Safe to run again: it only adds
-- what's missing and never changes saved data.
-- =============================================================================

alter table public.settings add column if not exists logo_size text not null default 'md';
alter table public.settings drop constraint if exists settings_logo_size_check;
alter table public.settings add constraint settings_logo_size_check
  check (logo_size in ('sm', 'md', 'lg', 'xl'));

alter table public.settings add column if not exists logo_dark_url text;

-- Tell the Supabase API about the new columns straight away.
notify pgrst, 'reload schema';

-- Check: should list both columns.
select column_name, data_type, column_default
from information_schema.columns
where table_schema = 'public' and table_name = 'settings'
  and column_name in ('logo_size', 'logo_dark_url')
order by column_name;
