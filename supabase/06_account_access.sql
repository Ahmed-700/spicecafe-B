-- =============================================================================
-- 06: Who can see "My Account" (change password) in the admin panel
--
-- Adds staff_members.can_manage_account (yes/no, default no). Only accounts
-- set to yes see the My Account page; everything else in the admin panel is
-- unchanged.
--
-- 1. Put the email(s) of the accounts that may use My Account in the list below.
-- 2. Run this file in the Supabase SQL Editor. Safe to run again.
--
-- Later: Supabase -> Table Editor -> staff_members -> tick / untick
-- "can_manage_account". (Only the dashboard can change it; a logged-in admin
-- can't switch it on for themselves.)
-- =============================================================================

alter table public.staff_members
  add column if not exists can_manage_account boolean not null default false;

-- Only the Supabase dashboard / SQL Editor may change this column, never an
-- admin through the website's API (role "authenticated").
create or replace function public.protect_can_manage_account()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if new.can_manage_account is distinct from (case when tg_op = 'INSERT' then false else old.can_manage_account end)
     and current_user in ('authenticated', 'anon') then  -- requests from the website / API
    raise exception 'can_manage_account can only be changed in the Supabase dashboard';
  end if;
  return new;
end;
$$;

drop trigger if exists staff_members_protect_can_manage_account on public.staff_members;
create trigger staff_members_protect_can_manage_account
  before insert or update on public.staff_members
  for each row execute function public.protect_can_manage_account();

-- Turn it on for these accounts (by their login email). <-- CHANGE THESE
update public.staff_members s
   set can_manage_account = true
  from auth.users u
 where u.id = s.user_id
   and lower(u.email) in (
     lower('first-person@example.com'),
     lower('second-person@example.com')
   );

-- Check: every admin account and whether it can see My Account.
select u.email, s.name, s.role, s.is_active, s.can_manage_account
  from public.staff_members s
  join auth.users u on u.id = s.user_id
 order by s.can_manage_account desc, u.email;
