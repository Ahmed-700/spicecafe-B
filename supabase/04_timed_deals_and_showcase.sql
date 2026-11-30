-- =============================================================================
-- 04: Timed deals + Home page showcase
--
-- Run this ONCE in the Supabase SQL Editor (after 01–03), BEFORE the website
-- update that uses it is deployed. Safe to run again: it only adds what's missing.
--
--   1. Deal hours: optional "available from / until" times (+ optional days)
--      on menu items. Empty = available all day, like before.
--   2. "Happy Hour Deals" category, placed just before Burger Deals.
--   3. Home page showcase: the items/deals the owner picks for the rotating
--      hero card, plus the animation style and speed.
-- =============================================================================


-- -----------------------------------------------------------------------------
-- 1. Deal hours on menu items
-- -----------------------------------------------------------------------------
-- available_from / available_until: local cafe time (settings.timezone).
--   until <= from means it ends after midnight (e.g. 22:00 -> 02:00).
--   "until 00:00" means midnight.
-- available_days: which days the window STARTS on, e.g. {mon,tue,wed,thu,fri}.
--   null = every day.
alter table public.menu_items add column if not exists available_from  time;
alter table public.menu_items add column if not exists available_until time;
alter table public.menu_items add column if not exists available_days  text[];

alter table public.menu_items drop constraint if exists menu_items_available_window_check;
alter table public.menu_items add constraint menu_items_available_window_check check (
  (available_from is null and available_until is null and available_days is null)
  or (
    available_from is not null
    and available_until is not null
    and available_from <> available_until
    and (
      available_days is null
      or (
        cardinality(available_days) between 1 and 7
        and available_days <@ array['mon', 'tue', 'wed', 'thu', 'fri', 'sat', 'sun']
      )
    )
  )
);


-- -----------------------------------------------------------------------------
-- 2. "Happy Hour Deals" category (the owner can rename it in the admin panel)
-- -----------------------------------------------------------------------------
do $$
declare v_sort int;
begin
  if not exists (select 1 from public.categories where slug = 'happy-hour-deals') then
    -- just before Burger Deals (or at the end if that category doesn't exist)
    select sort_order into v_sort from public.categories where slug = 'burger-deals';
    if v_sort is null then
      select coalesce(max(sort_order), 0) + 1 into v_sort from public.categories;
    else
      update public.categories set sort_order = sort_order + 1 where sort_order >= v_sort;
    end if;
    insert into public.categories (name, slug, subtitle, description, sort_order)
    values ('Happy Hour Deals', 'happy-hour-deals', 'Special prices at set times',
            'Each deal is only available at the times shown on it.', v_sort);
  end if;
end $$;


-- -----------------------------------------------------------------------------
-- 3. Home page showcase
-- -----------------------------------------------------------------------------
create table if not exists public.home_showcase (
  id          uuid primary key default gen_random_uuid(),
  item_id     uuid not null unique references public.menu_items(id) on delete cascade,
  label       text check (label is null or char_length(label) <= 24), -- e.g. "LUNCH DEAL"; null = automatic
  sort_order  int  not null default 0,
  created_at  timestamptz not null default now()
);

alter table public.settings add column if not exists showcase_effect text not null default 'fade';
alter table public.settings add column if not exists showcase_seconds int not null default 5;
alter table public.settings drop constraint if exists settings_showcase_effect_check;
alter table public.settings add constraint settings_showcase_effect_check check (showcase_effect in ('fade', 'slide', 'zoom'));
-- how long each photo stays on screen: 2–5 seconds (anything saved outside that is brought into range)
alter table public.settings drop constraint if exists settings_showcase_seconds_check;
update public.settings set showcase_seconds = least(5, greatest(2, showcase_seconds)) where showcase_seconds not between 2 and 5;
alter table public.settings add constraint settings_showcase_seconds_check check (showcase_seconds between 2 and 5);

-- Security: everyone can read the showcase, only the OWNER can change it.
alter table public.home_showcase enable row level security;
drop policy if exists "public read"  on public.home_showcase;
drop policy if exists "owner insert" on public.home_showcase;
drop policy if exists "owner update" on public.home_showcase;
drop policy if exists "owner delete" on public.home_showcase;
create policy "public read"  on public.home_showcase for select to anon, authenticated using (true);
create policy "owner insert" on public.home_showcase for insert to authenticated with check ((select public.is_owner()));
create policy "owner update" on public.home_showcase for update to authenticated
  using ((select public.is_owner())) with check ((select public.is_owner()));
create policy "owner delete" on public.home_showcase for delete to authenticated using ((select public.is_owner()));

revoke all on public.home_showcase from anon, authenticated;
grant select on public.home_showcase to anon, authenticated;
grant insert, update, delete on public.home_showcase to authenticated;
grant all on public.home_showcase to service_role;


-- -----------------------------------------------------------------------------
-- Check: should print the new category and two empty counts the first time.
-- -----------------------------------------------------------------------------
select
  (select name from public.categories where slug = 'happy-hour-deals') as new_category,
  (select count(*) from public.menu_items where available_from is not null) as timed_items,
  (select count(*) from public.home_showcase) as showcase_slides;
