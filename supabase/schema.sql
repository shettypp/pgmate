-- =====================================================================
-- PGMate – Supabase database schema
-- ---------------------------------------------------------------------
-- HOW TO USE: Supabase Dashboard → SQL Editor → New query → paste this
-- whole file → Run. Run it ONCE on a fresh project.
-- (To start over, run reset.sql first, then this file again.)
--
-- What this file creates:
--   1. Tables      – profiles, pgs, photos, wifi_tests, noise_tests,
--                    visit_requests, messages, deposit_reports,
--                    favourites, notifications, localities, colleges
--   2. Triggers    – server-side logic that the phone cannot fake:
--                    distance checks, score calculation, notifications
--   3. RLS         – Row Level Security: who may read/write each row
--   4. Storage     – the public "pg-photos" bucket and its rules
--   5. Realtime    – tables that push live changes to the app
--   6. Reference data – real Bengaluru localities and colleges
-- =====================================================================


-- =====================================================================
-- 1. HELPER FUNCTIONS
-- =====================================================================

-- Great-circle (haversine) distance in metres between two GPS points.
-- Used by the server to re-check that a photo / test was taken at the PG.
create or replace function public.distance_m(
  lat1 double precision, lng1 double precision,
  lat2 double precision, lng2 double precision
) returns double precision
language sql immutable as $$
  select 2 * 6371000 * asin(sqrt(
           power(sin(radians(lat2 - lat1) / 2), 2) +
           cos(radians(lat1)) * cos(radians(lat2)) *
           power(sin(radians(lng2 - lng1) / 2), 2)));
$$;


-- =====================================================================
-- 2. TABLES
-- =====================================================================

-- One profile row per signed-up user (auto-created by a trigger below).
create table public.profiles (
  id           uuid primary key references auth.users (id) on delete cascade,
  name         text not null default '',
  email        text not null default '',
  role         text check (role in ('student', 'owner')),  -- null until chosen
  phone        text,
  -- student-only fields
  college      text,
  college_lat  double precision,
  college_lng  double precision,
  gender       text check (gender in ('male', 'female', 'other')),
  budget       integer,
  created_at   timestamptz not null default now()
);

-- Real reference data: Bengaluru localities around RV University with an
-- indicative monthly PG rent band (used to tell students if a rent is fair).
create table public.localities (
  id        serial primary key,
  name      text unique not null,
  lat       double precision not null,
  lng       double precision not null,
  rent_min  integer not null,
  rent_max  integer not null
);

-- Real reference data: colleges a student can pick (used for distance).
create table public.colleges (
  id    serial primary key,
  name  text unique not null,
  lat   double precision not null,
  lng   double precision not null
);

-- PG listings created by owners.
create table public.pgs (
  id                uuid primary key default gen_random_uuid(),
  owner_id          uuid not null default auth.uid()
                    references public.profiles (id) on delete cascade,
  name              text not null check (length(name) between 3 and 80),
  address           text not null,
  locality          text,
  lat               double precision not null,
  lng               double precision not null,
  rent              integer not null check (rent > 0),
  deposit           integer not null check (deposit >= 0),
  sharing           integer not null check (sharing in (1, 2, 3)),
  gender            text not null check (gender in ('male', 'female', 'any')),
  food_included     boolean not null default false,
  amenities         text[] not null default '{}',
  description       text,
  claimed_wifi_mbps numeric,             -- what the owner CLAIMS
  claimed_quiet     boolean not null default false,
  is_active         boolean not null default true,
  -- ↓↓ computed ONLY by triggers (clients are not allowed to write these)
  cover_photo_url      text,
  photo_count          integer not null default 0,
  avg_wifi_mbps        numeric,          -- what phones MEASURED
  wifi_test_count      integer not null default 0,
  avg_noise_db         numeric,
  noise_test_count     integer not null default 0,
  avg_return_percent   numeric,          -- deposit refund score
  avg_refund_days      integer,
  still_waiting        integer not null default 0,
  deposit_report_count integer not null default 0,
  created_at        timestamptz not null default now()
);
create index pgs_owner_idx on public.pgs (owner_id);

-- Live-captured photos (taken in the in-app camera at the PG).
create table public.photos (
  id            uuid primary key default gen_random_uuid(),
  pg_id         uuid not null references public.pgs (id) on delete cascade,
  user_id       uuid not null default auth.uid()
                references public.profiles (id) on delete cascade,
  user_role     text not null default 'student',
  url           text not null,
  storage_path  text not null,
  room          text not null check (room in ('bedroom', 'bathroom', 'kitchen', 'common')),
  lat           double precision not null,
  lng           double precision not null,
  accuracy_m    double precision not null,
  distance_m    double precision,        -- filled by the server
  created_at    timestamptz not null default now()
);
create index photos_pg_idx on public.photos (pg_id);

-- Wi-Fi speed tests (Truth Meter).
create table public.wifi_tests (
  id          uuid primary key default gen_random_uuid(),
  pg_id       uuid not null references public.pgs (id) on delete cascade,
  user_id     uuid not null default auth.uid()
              references public.profiles (id) on delete cascade,
  user_role   text not null default 'student',
  mbps        numeric not null check (mbps >= 0 and mbps < 5000),
  runs        numeric[] not null default '{}',
  lat         double precision not null,
  lng         double precision not null,
  accuracy_m  double precision not null,
  distance_m  double precision,
  created_at  timestamptz not null default now()
);
create index wifi_pg_idx on public.wifi_tests (pg_id, created_at desc);

-- Noise tests (Truth Meter).
create table public.noise_tests (
  id          uuid primary key default gen_random_uuid(),
  pg_id       uuid not null references public.pgs (id) on delete cascade,
  user_id     uuid not null default auth.uid()
              references public.profiles (id) on delete cascade,
  user_role   text not null default 'student',
  avg_db      numeric not null check (avg_db between 0 and 140),
  peak_db     numeric not null check (peak_db between 0 and 160),
  hour_of_day integer,                   -- filled by the server (IST)
  lat         double precision not null,
  lng         double precision not null,
  accuracy_m  double precision not null,
  distance_m  double precision,
  created_at  timestamptz not null default now()
);
create index noise_pg_idx on public.noise_tests (pg_id, created_at desc);

-- Visit requests: student → owner. Status flow:
-- pending → accepted → visited → moved_in   (or declined / cancelled)
create table public.visit_requests (
  id          uuid primary key default gen_random_uuid(),
  pg_id       uuid not null references public.pgs (id) on delete cascade,
  student_id  uuid not null default auth.uid()
              references public.profiles (id) on delete cascade,
  owner_id    uuid references public.profiles (id) on delete cascade,
  pg_name      text,                    -- copied by trigger (for list screens)
  student_name text,                    -- copied by trigger (for list screens)
  visit_date  date not null,
  time_slot   text not null,
  note        text,
  status      text not null default 'pending'
              check (status in ('pending', 'accepted', 'declined',
                                'visited', 'moved_in', 'cancelled')),
  created_at  timestamptz not null default now(),
  updated_at  timestamptz not null default now()
);
-- A student can have only ONE active request per PG.
create unique index visit_one_active_idx on public.visit_requests (student_id, pg_id)
  where status in ('pending', 'accepted', 'visited', 'moved_in');

-- Chat messages inside a visit request (real-time).
create table public.messages (
  id          uuid primary key default gen_random_uuid(),
  request_id  uuid not null references public.visit_requests (id) on delete cascade,
  sender_id   uuid not null default auth.uid()
              references public.profiles (id) on delete cascade,
  body        text not null check (length(trim(body)) between 1 and 2000),
  created_at  timestamptz not null default now()
);
create index messages_request_idx on public.messages (request_id, created_at);

-- Deposit refund reports by past tenants (one per tenant per PG).
create table public.deposit_reports (
  id                   uuid primary key default gen_random_uuid(),
  pg_id                uuid not null references public.pgs (id) on delete cascade,
  user_id              uuid not null default auth.uid()
                       references public.profiles (id) on delete cascade,
  deposit_paid         integer not null check (deposit_paid > 0),
  amount_returned      integer not null default 0 check (amount_returned >= 0),
  days_to_refund       integer check (days_to_refund >= 0), -- null = still waiting
  stayed_from          date not null,
  stayed_to            date not null,
  deductions_explained boolean not null default false,
  deductions_reason    text,
  comment              text,
  owner_reply          text,
  owner_replied_at     timestamptz,
  created_at           timestamptz not null default now(),
  unique (user_id, pg_id),
  check (amount_returned <= deposit_paid),
  check (stayed_to >= stayed_from)
);

-- Favourites (saved PGs), synced across the user's devices.
create table public.favourites (
  user_id     uuid not null default auth.uid()
              references public.profiles (id) on delete cascade,
  pg_id       uuid not null references public.pgs (id) on delete cascade,
  created_at  timestamptz not null default now(),
  primary key (user_id, pg_id)
);

-- In-app notifications (created by triggers, pushed live to the app).
create table public.notifications (
  id          uuid primary key default gen_random_uuid(),
  user_id     uuid not null references public.profiles (id) on delete cascade,
  title       text not null,
  body        text not null,
  link        text,              -- where the app navigates, e.g. 'chat:<id>'
  is_read     boolean not null default false,
  created_at  timestamptz not null default now()
);
create index notifications_user_idx on public.notifications (user_id, created_at desc);


-- =====================================================================
-- 3. SECURITY-DEFINER HELPERS (run with admin rights, used by RLS)
-- =====================================================================

-- Role of the logged-in user ('student' / 'owner' / null).
create or replace function public.my_role() returns text
language sql stable security definer set search_path = public as $$
  select role from public.profiles where id = auth.uid();
$$;

-- May the logged-in user add photos / tests for this PG?
-- Yes if they own it, or they are a student whose visit was accepted.
create or replace function public.can_verify_pg(p_pg uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.pgs where id = p_pg and owner_id = auth.uid())
      or exists (select 1 from public.visit_requests
                 where pg_id = p_pg and student_id = auth.uid()
                   and status in ('accepted', 'visited', 'moved_in'));
$$;

-- Is the logged-in user a participant (student/owner) of this request?
create or replace function public.is_request_member(p_request uuid) returns boolean
language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.visit_requests
                 where id = p_request and auth.uid() in (student_id, owner_id));
$$;

-- Recalculate every computed column of one PG (photos, Truth Meter,
-- Deposit Refund Score). Called from triggers after any change.
create or replace function public.refresh_pg_stats(p_pg uuid) returns void
language plpgsql security definer set search_path = public as $$
begin
  update public.pgs set
    photo_count     = (select count(*) from photos where pg_id = p_pg),
    -- cover = newest owner photo, otherwise newest resident photo
    cover_photo_url = (select url from photos where pg_id = p_pg
                       order by (user_role = 'owner') desc, created_at desc limit 1),
    -- Truth Meter uses the latest 20 tests so old results fade out
    wifi_test_count = (select count(*) from wifi_tests where pg_id = p_pg),
    avg_wifi_mbps   = (select round(avg(mbps), 1) from
                        (select mbps from wifi_tests where pg_id = p_pg
                         order by created_at desc limit 20) t),
    noise_test_count = (select count(*) from noise_tests where pg_id = p_pg),
    avg_noise_db     = (select round(avg(avg_db), 1) from
                        (select avg_db from noise_tests where pg_id = p_pg
                         order by created_at desc limit 20) t),
    -- Deposit Refund Score (only refunded reports count towards the %)
    deposit_report_count = (select count(*) from deposit_reports where pg_id = p_pg),
    still_waiting        = (select count(*) from deposit_reports
                            where pg_id = p_pg and days_to_refund is null),
    avg_return_percent   = (select round(avg(amount_returned * 100.0 / deposit_paid), 1)
                            from deposit_reports
                            where pg_id = p_pg and days_to_refund is not null),
    avg_refund_days      = (select round(avg(days_to_refund))::int
                            from deposit_reports
                            where pg_id = p_pg and days_to_refund is not null)
  where id = p_pg;
end $$;

-- Insert a notification for a user (used by the triggers below).
create or replace function public.push_notification(
  p_user uuid, p_title text, p_body text, p_link text
) returns void
language sql security definer set search_path = public as $$
  insert into public.notifications (user_id, title, body, link)
  values (p_user, p_title, p_body, p_link);
$$;


-- =====================================================================
-- 4. TRIGGERS (server-side business rules)
-- =====================================================================

-- 4a. New auth user → create their profile row.
create or replace function public.handle_new_user() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  insert into public.profiles (id, name, email)
  values (new.id, coalesce(new.raw_user_meta_data ->> 'name', ''), coalesce(new.email, ''));
  return new;
end $$;

create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

-- 4b. Role can be chosen once; email/id can never be changed by the client.
create or replace function public.guard_profile() returns trigger
language plpgsql as $$
begin
  if auth.uid() is null then return new; end if;     -- admin / SQL editor
  if old.role is not null and new.role is distinct from old.role then
    raise exception 'Role cannot be changed once chosen';
  end if;
  new.id := old.id;
  new.email := old.email;
  return new;
end $$;

create trigger profiles_guard
  before update on public.profiles
  for each row execute function public.guard_profile();

-- 4c. Evidence (photo / Wi-Fi / noise): the SERVER stamps who took it and
--     re-computes the distance from the PG. Anything > 100 m is rejected.
create or replace function public.stamp_evidence() returns trigger
language plpgsql security definer set search_path = public as $$
declare
  v_pg public.pgs%rowtype;
begin
  select * into v_pg from public.pgs where id = new.pg_id;
  if not found then raise exception 'PG not found'; end if;

  new.user_id    := coalesce(auth.uid(), new.user_id);
  new.user_role  := case when v_pg.owner_id = new.user_id then 'owner' else 'student' end;
  new.distance_m := round(public.distance_m(new.lat, new.lng, v_pg.lat, v_pg.lng)::numeric, 1);
  new.created_at := now();

  if new.distance_m > 100 then
    raise exception 'You are % m away from this PG. It must be captured within 100 m.',
      round(new.distance_m);
  end if;
  if new.accuracy_m > 50 then
    raise exception 'GPS accuracy is too low (% m). Step outside or near a window and retry.',
      round(new.accuracy_m);
  end if;
  return new;
end $$;

create trigger photos_stamp before insert on public.photos
  for each row execute function public.stamp_evidence();
create trigger wifi_stamp before insert on public.wifi_tests
  for each row execute function public.stamp_evidence();
create trigger noise_stamp before insert on public.noise_tests
  for each row execute function public.stamp_evidence();

-- Noise tests also record the hour (IST) so the app can show night tests.
create or replace function public.stamp_noise_hour() returns trigger
language plpgsql as $$
begin
  new.hour_of_day := extract(hour from now() at time zone 'Asia/Kolkata');
  return new;
end $$;

create trigger noise_hour before insert on public.noise_tests
  for each row execute function public.stamp_noise_hour();

-- 4d. After any evidence / report changes → recalculate the PG's scores.
create or replace function public.after_pg_child_change() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  if tg_op = 'DELETE' then
    perform public.refresh_pg_stats(old.pg_id);
  else
    perform public.refresh_pg_stats(new.pg_id);
  end if;
  return null;
end $$;

create trigger photos_stats after insert or delete on public.photos
  for each row execute function public.after_pg_child_change();
create trigger wifi_stats after insert or delete on public.wifi_tests
  for each row execute function public.after_pg_child_change();
create trigger noise_stats after insert or delete on public.noise_tests
  for each row execute function public.after_pg_child_change();
create trigger deposit_stats after insert or update or delete on public.deposit_reports
  for each row execute function public.after_pg_child_change();

-- 4e. Visit request created → fill owner, force 'pending', notify owner.
create or replace function public.before_visit_insert() returns trigger
language plpgsql security definer set search_path = public as $$
begin
  select owner_id, name into new.owner_id, new.pg_name
    from public.pgs where id = new.pg_id and is_active;
  if new.owner_id is null then raise exception 'This PG is not available'; end if;
  new.student_id := coalesce(auth.uid(), new.student_id);
  select name into new.student_name from public.profiles where id = new.student_id;
  if new.student_id = new.owner_id then raise exception 'You cannot request your own PG'; end if;
  if new.visit_date < (now() at time zone 'Asia/Kolkata')::date then
    raise exception 'Visit date cannot be in the past';
  end if;
  new.status := 'pending';
  new.created_at := now();
  new.updated_at := now();
  return new;
end $$;

create trigger visit_before_insert before insert on public.visit_requests
  for each row execute function public.before_visit_insert();

create or replace function public.after_visit_insert() returns trigger
language plpgsql security definer set search_path = public as $$
declare
  v_student text; v_pg text;
begin
  select name into v_student from public.profiles where id = new.student_id;
  select name into v_pg from public.pgs where id = new.pg_id;
  perform public.push_notification(new.owner_id, 'New visit request',
    v_student || ' wants to visit ' || v_pg || ' on ' ||
    to_char(new.visit_date, 'DD Mon') || ' (' || new.time_slot || ')',
    'owner_requests');
  return null;
end $$;

create trigger visit_after_insert after insert on public.visit_requests
  for each row execute function public.after_visit_insert();

-- 4f. Visit request updated → only allowed status moves, then notify.
create or replace function public.before_visit_update() returns trigger
language plpgsql as $$
declare
  me uuid := auth.uid();
begin
  if me is null then return new; end if;              -- admin / SQL editor
  -- these never change
  new.pg_id := old.pg_id; new.student_id := old.student_id;
  new.owner_id := old.owner_id; new.created_at := old.created_at;
  new.pg_name := old.pg_name; new.student_name := old.student_name;
  new.updated_at := now();

  if me = old.owner_id then
    -- owner may only move the status forward
    new.visit_date := old.visit_date; new.time_slot := old.time_slot; new.note := old.note;
    if new.status <> old.status and not (
         (old.status = 'pending'  and new.status in ('accepted', 'declined')) or
         (old.status = 'accepted' and new.status in ('visited', 'moved_in', 'declined')) or
         (old.status = 'visited'  and new.status = 'moved_in')) then
      raise exception 'Cannot change status from % to %', old.status, new.status;
    end if;
  elsif me = old.student_id then
    -- student may cancel, or reschedule while still pending
    if new.status <> old.status and not
       (old.status in ('pending', 'accepted') and new.status = 'cancelled') then
      raise exception 'Cannot change status from % to %', old.status, new.status;
    end if;
    if old.status <> 'pending' then
      new.visit_date := old.visit_date; new.time_slot := old.time_slot;
    end if;
  else
    raise exception 'Not allowed';
  end if;
  return new;
end $$;

create trigger visit_before_update before update on public.visit_requests
  for each row execute function public.before_visit_update();

create or replace function public.after_visit_update() returns trigger
language plpgsql security definer set search_path = public as $$
declare
  v_pg text; v_student text;
begin
  if new.status = old.status then return null; end if;
  select name into v_pg from public.pgs where id = new.pg_id;
  select name into v_student from public.profiles where id = new.student_id;
  if new.status = 'cancelled' then
    perform public.push_notification(new.owner_id, 'Visit cancelled',
      v_student || ' cancelled the visit to ' || v_pg, 'owner_requests');
  else
    perform public.push_notification(new.student_id,
      case new.status
        when 'accepted' then 'Visit accepted 🎉'
        when 'declined' then 'Visit declined'
        when 'visited'  then 'Visit marked as done'
        when 'moved_in' then 'Welcome to your new PG 🏠'
        else 'Visit updated' end,
      case new.status
        when 'accepted' then v_pg || ' accepted your visit on ' || to_char(new.visit_date, 'DD Mon') || '. You can chat now.'
        when 'declined' then v_pg || ' declined your visit request.'
        when 'visited'  then 'You can now add photos and run Truth Meter tests for ' || v_pg || '.'
        when 'moved_in' then 'You are now a resident of ' || v_pg || '. You can submit a deposit report when you leave.'
        else v_pg end,
      'student_visits');
  end if;
  return null;
end $$;

create trigger visit_after_update after update on public.visit_requests
  for each row execute function public.after_visit_update();

-- 4g. New chat message → notify the other person.
create or replace function public.after_message_insert() returns trigger
language plpgsql security definer set search_path = public as $$
declare
  r public.visit_requests%rowtype; v_sender text;
begin
  select * into r from public.visit_requests where id = new.request_id;
  select name into v_sender from public.profiles where id = new.sender_id;
  perform public.push_notification(
    case when new.sender_id = r.student_id then r.owner_id else r.student_id end,
    'Message from ' || v_sender, left(new.body, 120), 'chat:' || new.request_id);
  return null;
end $$;

create trigger message_after_insert after insert on public.messages
  for each row execute function public.after_message_insert();

-- 4h. Deposit reports: tenant and owner may each edit only their own part.
create or replace function public.before_deposit_write() returns trigger
language plpgsql security definer set search_path = public as $$
declare
  v_owner uuid;
begin
  if auth.uid() is null then return new; end if;
  select owner_id into v_owner from public.pgs where id = coalesce(new.pg_id, old.pg_id);
  if tg_op = 'INSERT' then
    new.user_id := auth.uid();
    new.owner_reply := null; new.owner_replied_at := null;
    new.created_at := now();
    return new;
  end if;
  -- UPDATE
  new.pg_id := old.pg_id; new.user_id := old.user_id; new.created_at := old.created_at;
  if auth.uid() = v_owner then
    -- owner can only write a reply; keep everything else as it was
    new.deposit_paid := old.deposit_paid; new.amount_returned := old.amount_returned;
    new.days_to_refund := old.days_to_refund; new.stayed_from := old.stayed_from;
    new.stayed_to := old.stayed_to; new.deductions_explained := old.deductions_explained;
    new.deductions_reason := old.deductions_reason; new.comment := old.comment;
    new.owner_replied_at := now();
  else
    -- tenant cannot touch the owner's reply
    new.owner_reply := old.owner_reply; new.owner_replied_at := old.owner_replied_at;
  end if;
  return new;
end $$;

create trigger deposit_before_write before insert or update on public.deposit_reports
  for each row execute function public.before_deposit_write();

create or replace function public.after_deposit_write() returns trigger
language plpgsql security definer set search_path = public as $$
declare
  v_pg public.pgs%rowtype;
begin
  select * into v_pg from public.pgs where id = new.pg_id;
  if tg_op = 'INSERT' then
    perform public.push_notification(v_pg.owner_id, 'New deposit report',
      'A past tenant reported their deposit refund for ' || v_pg.name || '. You can reply.',
      'pg:' || new.pg_id);
  elsif new.owner_reply is distinct from old.owner_reply and new.owner_reply is not null then
    perform public.push_notification(new.user_id, 'Owner replied',
      v_pg.name || ' replied to your deposit report.', 'pg:' || new.pg_id);
  end if;
  return null;
end $$;

create trigger deposit_after_write after insert or update on public.deposit_reports
  for each row execute function public.after_deposit_write();


-- =====================================================================
-- 5. PRIVILEGES – which API roles may touch which tables.
--    (RLS below then decides WHICH ROWS each user may touch.)
-- =====================================================================
grant usage on schema public to anon, authenticated;
grant select, insert, update, delete on all tables in schema public to authenticated;
grant select on public.localities, public.colleges, public.pgs, public.photos,
                public.wifi_tests, public.noise_tests, public.deposit_reports to anon;
grant usage, select on all sequences in schema public to authenticated;

-- Clients cannot write the computed score columns of pgs
revoke insert, update on public.pgs from anon, authenticated;
grant insert (name, address, locality, lat, lng, rent, deposit, sharing, gender,
              food_included, amenities, description, claimed_wifi_mbps, claimed_quiet)
  on public.pgs to authenticated;
grant update (name, address, locality, lat, lng, rent, deposit, sharing, gender,
              food_included, amenities, description, claimed_wifi_mbps, claimed_quiet,
              is_active)
  on public.pgs to authenticated;

revoke insert, update on public.notifications from anon, authenticated;
grant update (is_read) on public.notifications to authenticated;


-- =====================================================================
-- 6. ROW LEVEL SECURITY (RLS)
-- =====================================================================
alter table public.profiles        enable row level security;
alter table public.localities      enable row level security;
alter table public.colleges        enable row level security;
alter table public.pgs             enable row level security;
alter table public.photos          enable row level security;
alter table public.wifi_tests      enable row level security;
alter table public.noise_tests     enable row level security;
alter table public.visit_requests  enable row level security;
alter table public.messages        enable row level security;
alter table public.deposit_reports enable row level security;
alter table public.favourites      enable row level security;
alter table public.notifications   enable row level security;

-- profiles: any logged-in user can see names; you edit only yourself
create policy "profiles readable" on public.profiles
  for select to authenticated using (true);
create policy "edit own profile" on public.profiles
  for update to authenticated using (id = auth.uid()) with check (id = auth.uid());

-- reference data: read-only for everyone
create policy "localities readable" on public.localities for select using (true);
create policy "colleges readable"   on public.colleges   for select using (true);

-- pgs: active listings are public; owners manage their own
create policy "pgs readable" on public.pgs
  for select using (is_active or owner_id = auth.uid());
create policy "owners create pgs" on public.pgs
  for insert to authenticated
  with check (owner_id = auth.uid() and public.my_role() = 'owner');
create policy "owners update own pgs" on public.pgs
  for update to authenticated using (owner_id = auth.uid()) with check (owner_id = auth.uid());
create policy "owners delete own pgs" on public.pgs
  for delete to authenticated using (owner_id = auth.uid());

-- photos / tests: public to read; add only if allowed to verify this PG
create policy "photos readable" on public.photos for select using (true);
create policy "verified users add photos" on public.photos
  for insert to authenticated with check (public.can_verify_pg(pg_id));
create policy "delete own or own-pg photos" on public.photos
  for delete to authenticated using (
    user_id = auth.uid() or
    exists (select 1 from public.pgs where id = pg_id and owner_id = auth.uid()));

create policy "wifi readable" on public.wifi_tests for select using (true);
create policy "verified users add wifi" on public.wifi_tests
  for insert to authenticated with check (public.can_verify_pg(pg_id));
create policy "delete own wifi" on public.wifi_tests
  for delete to authenticated using (user_id = auth.uid());

create policy "noise readable" on public.noise_tests for select using (true);
create policy "verified users add noise" on public.noise_tests
  for insert to authenticated with check (public.can_verify_pg(pg_id));
create policy "delete own noise" on public.noise_tests
  for delete to authenticated using (user_id = auth.uid());

-- visit requests: only the student and the owner involved can see them
create policy "members read requests" on public.visit_requests
  for select to authenticated using (auth.uid() in (student_id, owner_id));
create policy "students create requests" on public.visit_requests
  for insert to authenticated
  with check (student_id = auth.uid() and public.my_role() = 'student');
create policy "members update requests" on public.visit_requests
  for update to authenticated using (auth.uid() in (student_id, owner_id));

-- messages: only members; sending only after the visit is accepted
create policy "members read messages" on public.messages
  for select to authenticated using (public.is_request_member(request_id));
create policy "members send messages" on public.messages
  for insert to authenticated with check (
    sender_id = auth.uid() and exists (
      select 1 from public.visit_requests r
      where r.id = request_id and auth.uid() in (r.student_id, r.owner_id)
        and r.status in ('accepted', 'visited', 'moved_in')));

-- deposit reports: public to read; only tenants who moved in may report
create policy "deposit readable" on public.deposit_reports for select using (true);
create policy "tenants create deposit report" on public.deposit_reports
  for insert to authenticated with check (
    user_id = auth.uid() and exists (
      select 1 from public.visit_requests r
      where r.pg_id = deposit_reports.pg_id and r.student_id = auth.uid()
        and r.status = 'moved_in'));
create policy "tenant or owner update report" on public.deposit_reports
  for update to authenticated using (
    user_id = auth.uid() or
    exists (select 1 from public.pgs where id = pg_id and owner_id = auth.uid()));
create policy "tenant deletes own report" on public.deposit_reports
  for delete to authenticated using (user_id = auth.uid());

-- favourites & notifications: strictly your own
create policy "own favourites" on public.favourites
  for all to authenticated using (user_id = auth.uid()) with check (user_id = auth.uid());
create policy "read own notifications" on public.notifications
  for select to authenticated using (user_id = auth.uid());
create policy "mark own notifications" on public.notifications
  for update to authenticated using (user_id = auth.uid());
create policy "delete own notifications" on public.notifications
  for delete to authenticated using (user_id = auth.uid());


-- =====================================================================
-- 7. STORAGE – public bucket for live-captured photos
--    Files go to  pg-photos/<user-id>/<pg-id>/<timestamp>.jpg
-- =====================================================================
insert into storage.buckets (id, name, public)
values ('pg-photos', 'pg-photos', true)
on conflict (id) do nothing;

create policy "pg photos public read" on storage.objects
  for select using (bucket_id = 'pg-photos');
create policy "upload into own folder" on storage.objects
  for insert to authenticated
  with check (bucket_id = 'pg-photos' and (storage.foldername(name))[1] = auth.uid()::text);
create policy "delete own files" on storage.objects
  for delete to authenticated
  using (bucket_id = 'pg-photos' and (storage.foldername(name))[1] = auth.uid()::text);


-- =====================================================================
-- 8. REALTIME – these tables push live INSERT/UPDATE/DELETE events
-- =====================================================================
alter publication supabase_realtime add table
  public.pgs, public.photos, public.wifi_tests, public.noise_tests,
  public.visit_requests, public.messages, public.deposit_reports,
  public.favourites, public.notifications;


-- =====================================================================
-- 9. REAL REFERENCE DATA (Bengaluru, around RV University)
--    Coordinates are approximate area centres. Rent bands are indicative
--    monthly PG rents (₹) seen on public listing sites in 2026.
-- =====================================================================
insert into public.localities (name, lat, lng, rent_min, rent_max) values
  ('RV Vidyaniketan / Mysuru Road', 12.9237, 77.4987, 8000, 16000),
  ('Kengeri',                       12.9077, 77.4826, 7000, 16000),
  ('Kengeri Satellite Town',        12.9180, 77.4830, 7000, 14000),
  ('Pattanagere',                   12.9246, 77.5070, 8000, 15000),
  ('Rajarajeshwari Nagar',          12.9274, 77.5155, 7500, 15000),
  ('Nayandahalli',                  12.9420, 77.5240, 7000, 13000),
  ('Jnana Bharathi',                12.9480, 77.5040, 6500, 12000),
  ('Banashankari',                  12.9255, 77.5468, 8000, 16000),
  ('Kumaraswamy Layout',            12.9080, 77.5640, 7500, 14000),
  ('Basavanagudi',                  12.9406, 77.5738, 9000, 18000)
on conflict (name) do nothing;

insert into public.colleges (name, lat, lng) values
  ('RV University',                          12.9237, 77.4987),
  ('RV College of Engineering',              12.9210, 77.4931),
  ('PES University (RR Campus)',             12.9346, 77.5346),
  ('Bangalore University (Jnana Bharathi)',  12.9480, 77.5040),
  ('BMS College of Engineering',             12.9414, 77.5651),
  ('Dayananda Sagar College of Engineering', 12.9077, 77.5659),
  ('Christ University',                      12.9352, 77.6052)
on conflict (name) do nothing;

-- Done ✅
