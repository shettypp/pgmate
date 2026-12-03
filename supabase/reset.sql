-- =====================================================================
-- PGMate – RESET (deletes ALL app tables and data!)
-- Run this only if you want to start fresh, then run schema.sql again.
-- Users in Authentication → Users are NOT deleted by this script.
-- =====================================================================
drop trigger if exists on_auth_user_created on auth.users;

drop table if exists public.notifications   cascade;
drop table if exists public.favourites      cascade;
drop table if exists public.deposit_reports cascade;
drop table if exists public.messages        cascade;
drop table if exists public.visit_requests  cascade;
drop table if exists public.noise_tests     cascade;
drop table if exists public.wifi_tests      cascade;
drop table if exists public.photos          cascade;
drop table if exists public.pgs             cascade;
drop table if exists public.colleges        cascade;
drop table if exists public.localities      cascade;
drop table if exists public.profiles        cascade;

drop policy if exists "pg photos public read"  on storage.objects;
drop policy if exists "upload into own folder" on storage.objects;
drop policy if exists "delete own files"       on storage.objects;

drop function if exists public.distance_m, public.my_role, public.can_verify_pg,
  public.is_request_member, public.refresh_pg_stats, public.push_notification,
  public.handle_new_user, public.guard_profile, public.stamp_evidence,
  public.stamp_noise_hour, public.after_pg_child_change,
  public.before_visit_insert, public.after_visit_insert,
  public.before_visit_update, public.after_visit_update,
  public.after_message_insert, public.before_deposit_write,
  public.after_deposit_write cascade;

-- Profiles for existing auth users are re-created by this, after you run
-- schema.sql again:
--   insert into public.profiles (id, name, email)
--   select id, coalesce(raw_user_meta_data->>'name',''), email from auth.users;
