-- NeighborBee database schema for Supabase (PostgreSQL)
-- Run once in Supabase: SQL Editor -> New query -> paste -> Run.
-- Safe to re-run: drops and recreates functions/policies, keeps tables if present.

-- ============ TABLES ============

create table if not exists public.profiles (
  id          uuid primary key references auth.users(id) on delete cascade,
  full_name   text not null check (char_length(full_name) between 2 and 60),
  area        text not null default '' check (char_length(area) <= 60),
  created_at  timestamptz not null default now()
);

-- Phone numbers are private: only you can read your own row.
-- The other person on a job gets it through get_job_contact().
create table if not exists public.contacts (
  user_id  uuid primary key references auth.users(id) on delete cascade,
  phone    text not null check (phone ~ '^[0-9+ ]{10,15}$')
);

create table if not exists public.jobs (
  id            bigint generated always as identity primary key,
  poster_id     uuid not null references public.profiles(id) on delete cascade,
  worker_id     uuid references public.profiles(id) on delete set null,
  title         text not null check (char_length(title) between 3 and 80),
  category      text not null check (category in ('home','garden','pets','errand','repair','beauty','tech','tutor','other')),
  pay           integer not null check (pay between 50 and 100000),
  duration      text not null default '' check (char_length(duration) <= 30),
  schedule      text not null default '' check (char_length(schedule) <= 40),
  description   text not null default '' check (char_length(description) <= 500),
  area          text not null check (char_length(area) between 2 and 80),
  lat           double precision not null check (lat between -90 and 90),
  lng           double precision not null check (lng between -180 and 180),
  status        text not null default 'open' check (status in ('open','accepted','done','completed','cancelled')),
  created_at    timestamptz not null default now(),
  accepted_at   timestamptz,
  done_at       timestamptz,
  completed_at  timestamptz
);
create index if not exists jobs_status_idx on public.jobs(status);
create index if not exists jobs_poster_idx on public.jobs(poster_id);
create index if not exists jobs_worker_idx on public.jobs(worker_id);

create table if not exists public.ratings (
  id          bigint generated always as identity primary key,
  job_id      bigint not null references public.jobs(id) on delete cascade,
  rater_id    uuid not null references public.profiles(id) on delete cascade,
  ratee_id    uuid not null references public.profiles(id) on delete cascade,
  stars       smallint not null check (stars between 1 and 5),
  comment     text not null default '' check (char_length(comment) <= 300),
  created_at  timestamptz not null default now(),
  unique (job_id, rater_id)
);

-- ============ TABLE PERMISSIONS ============
-- Explicit grants (the project does not auto-grant API access to new tables).
grant usage on schema public to anon, authenticated;
revoke all on public.profiles, public.contacts, public.jobs, public.ratings from anon;
grant select, insert, update on public.profiles to authenticated;
grant select, insert, update on public.contacts to authenticated;
grant select, insert on public.jobs to authenticated;
grant select on public.ratings to authenticated;

-- ============ ROW LEVEL SECURITY ============

alter table public.profiles enable row level security;
alter table public.contacts enable row level security;
alter table public.jobs     enable row level security;
alter table public.ratings  enable row level security;

drop policy if exists "profiles readable by signed-in users" on public.profiles;
drop policy if exists "insert own profile" on public.profiles;
drop policy if exists "update own profile" on public.profiles;
create policy "profiles readable by signed-in users" on public.profiles for select to authenticated using (true);
create policy "insert own profile" on public.profiles for insert to authenticated with check (id = auth.uid());
create policy "update own profile" on public.profiles for update to authenticated using (id = auth.uid()) with check (id = auth.uid());

drop policy if exists "read own contact" on public.contacts;
drop policy if exists "insert own contact" on public.contacts;
drop policy if exists "update own contact" on public.contacts;
create policy "read own contact" on public.contacts for select to authenticated using (user_id = auth.uid());
create policy "insert own contact" on public.contacts for insert to authenticated with check (user_id = auth.uid());
create policy "update own contact" on public.contacts for update to authenticated using (user_id = auth.uid()) with check (user_id = auth.uid());

-- Jobs: everyone signed in can read; you can only create jobs as yourself.
-- All status changes go through the functions below (no direct UPDATE/DELETE).
drop policy if exists "jobs readable by signed-in users" on public.jobs;
drop policy if exists "post own jobs" on public.jobs;
create policy "jobs readable by signed-in users" on public.jobs for select to authenticated using (true);
create policy "post own jobs" on public.jobs for insert to authenticated
  with check (poster_id = auth.uid() and status = 'open' and worker_id is null);

drop policy if exists "ratings readable by signed-in users" on public.ratings;
create policy "ratings readable by signed-in users" on public.ratings for select to authenticated using (true);
-- ratings are inserted only through rate_job()

-- ============ JOB WORKFLOW FUNCTIONS ============
-- open -> accepted (worker accepts) -> done (worker marks done) -> completed (poster confirms)
-- open -> cancelled (poster cancels); accepted -> open (worker withdraws)

create or replace function public.accept_job(p_job bigint) returns public.jobs
language plpgsql security definer set search_path = public as $$
declare j public.jobs;
begin
  if auth.uid() is null then raise exception 'Not signed in'; end if;
  update public.jobs set status='accepted', worker_id=auth.uid(), accepted_at=now()
   where id=p_job and status='open' and poster_id <> auth.uid()
  returning * into j;
  if j.id is null then raise exception 'This task is no longer available'; end if;
  return j;
end $$;

create or replace function public.withdraw_job(p_job bigint) returns public.jobs
language plpgsql security definer set search_path = public as $$
declare j public.jobs;
begin
  update public.jobs set status='open', worker_id=null, accepted_at=null
   where id=p_job and status='accepted' and worker_id=auth.uid()
  returning * into j;
  if j.id is null then raise exception 'You cannot withdraw from this task'; end if;
  return j;
end $$;

create or replace function public.mark_job_done(p_job bigint) returns public.jobs
language plpgsql security definer set search_path = public as $$
declare j public.jobs;
begin
  update public.jobs set status='done', done_at=now()
   where id=p_job and status='accepted' and worker_id=auth.uid()
  returning * into j;
  if j.id is null then raise exception 'Only the assigned worker can mark this done'; end if;
  return j;
end $$;

create or replace function public.confirm_job(p_job bigint) returns public.jobs
language plpgsql security definer set search_path = public as $$
declare j public.jobs;
begin
  update public.jobs set status='completed', completed_at=now()
   where id=p_job and status in ('accepted','done') and poster_id=auth.uid()
  returning * into j;
  if j.id is null then raise exception 'Only the poster can confirm this task'; end if;
  return j;
end $$;

create or replace function public.cancel_job(p_job bigint) returns public.jobs
language plpgsql security definer set search_path = public as $$
declare j public.jobs;
begin
  update public.jobs set status='cancelled'
   where id=p_job and status='open' and poster_id=auth.uid()
  returning * into j;
  if j.id is null then raise exception 'Only open tasks you posted can be cancelled'; end if;
  return j;
end $$;

create or replace function public.rate_job(p_job bigint, p_stars int, p_comment text default '')
returns public.ratings
language plpgsql security definer set search_path = public as $$
declare j public.jobs; r public.ratings; other uuid;
begin
  select * into j from public.jobs where id=p_job;
  if j.id is null or j.status <> 'completed' then raise exception 'You can rate only completed tasks'; end if;
  if auth.uid() = j.poster_id then other := j.worker_id;
  elsif auth.uid() = j.worker_id then other := j.poster_id;
  else raise exception 'You were not part of this task'; end if;
  insert into public.ratings(job_id, rater_id, ratee_id, stars, comment)
  values (p_job, auth.uid(), other, p_stars, left(coalesce(p_comment,''),300))
  on conflict (job_id, rater_id) do update set stars=excluded.stars, comment=excluded.comment
  returning * into r;
  return r;
end $$;

-- Phone of the other person, only for the poster/worker of an accepted+ job.
create or replace function public.get_job_contact(p_job bigint)
returns table(full_name text, phone text)
language plpgsql security definer set search_path = public as $$
declare j public.jobs; other uuid;
begin
  select * into j from public.jobs where id=p_job;
  if j.id is null or j.status not in ('accepted','done','completed') then return; end if;
  if auth.uid() = j.poster_id then other := j.worker_id;
  elsif auth.uid() = j.worker_id then other := j.poster_id;
  else return; end if;
  return query select p.full_name, c.phone from public.profiles p
    left join public.contacts c on c.user_id = p.id where p.id = other;
end $$;

-- Earnings/stats for any user (public numbers only).
create or replace function public.user_stats(p_user uuid)
returns table(earned bigint, jobs_done bigint, spent bigint, jobs_posted bigint, rating numeric, rating_count bigint)
language sql security definer set search_path = public stable as $$
  select
    coalesce((select sum(pay) from public.jobs where worker_id=p_user and status='completed'),0),
    (select count(*) from public.jobs where worker_id=p_user and status='completed'),
    coalesce((select sum(pay) from public.jobs where poster_id=p_user and status='completed'),0),
    (select count(*) from public.jobs where poster_id=p_user and status<>'cancelled'),
    (select round(avg(stars)::numeric,1) from public.ratings where ratee_id=p_user),
    (select count(*) from public.ratings where ratee_id=p_user)
$$;

revoke all on function public.accept_job(bigint), public.withdraw_job(bigint), public.mark_job_done(bigint),
  public.confirm_job(bigint), public.cancel_job(bigint), public.rate_job(bigint,int,text),
  public.get_job_contact(bigint), public.user_stats(uuid) from public, anon;
grant execute on function public.accept_job(bigint), public.withdraw_job(bigint), public.mark_job_done(bigint),
  public.confirm_job(bigint), public.cancel_job(bigint), public.rate_job(bigint,int,text),
  public.get_job_contact(bigint), public.user_stats(uuid) to authenticated;

-- ============ LIVE UPDATES ============
do $$ begin
  if not exists (select 1 from pg_publication_tables where pubname='supabase_realtime' and tablename='jobs') then
    alter publication supabase_realtime add table public.jobs;
  end if;
exception when undefined_object then null; end $$;
-- NeighborBee migration 002: UPI ID for direct payments
-- UPI ID is private like the phone number: only the user themself, and the other
-- person on an accepted/done/completed job (via get_job_contact), can see it.

alter table public.contacts add column if not exists upi text;
alter table public.contacts alter column phone drop not null;
alter table public.contacts drop constraint if exists contacts_upi_format;
alter table public.contacts add constraint contacts_upi_format
  check (upi is null or upi ~ '^[A-Za-z0-9._-]{2,200}@[A-Za-z0-9]{2,64}$');

drop function if exists public.get_job_contact(bigint);
create function public.get_job_contact(p_job bigint)
returns table(full_name text, phone text, upi text)
language plpgsql security definer set search_path = public as $$
declare j public.jobs; other uuid;
begin
  select * into j from public.jobs where id=p_job;
  if j.id is null or j.status not in ('accepted','done','completed') then return; end if;
  if auth.uid() = j.poster_id then other := j.worker_id;
  elsif auth.uid() = j.worker_id then other := j.poster_id;
  else return; end if;
  return query select p.full_name, c.phone, c.upi from public.profiles p
    left join public.contacts c on c.user_id = p.id where p.id = other;
end $$;
revoke all on function public.get_job_contact(bigint) from public, anon;
grant execute on function public.get_job_contact(bigint) to authenticated;
-- NeighborBee migration 003: private exact location + address, directions for workers
-- Public jobs table keeps only an approximate location (~500 m grid).
-- Exact pin and house/flat address live in job_private, readable only by the poster
-- and by the worker once they have accepted the job.

create table if not exists public.job_private (
  job_id   bigint primary key references public.jobs(id) on delete cascade,
  lat      double precision not null check (lat between -90 and 90),
  lng      double precision not null check (lng between -180 and 180),
  address  text not null default '' check (char_length(address) <= 200)
);
alter table public.job_private enable row level security;
revoke all on public.job_private from anon;
grant select on public.job_private to authenticated;

drop policy if exists "poster or accepted worker reads exact location" on public.job_private;
create policy "poster or accepted worker reads exact location" on public.job_private
  for select to authenticated using (
    exists (select 1 from public.jobs j where j.id = job_id and (
      j.poster_id = auth.uid()
      or (j.worker_id = auth.uid() and j.status in ('accepted','done','completed'))
    ))
  );

-- Move existing exact pins into job_private, then blur the public copy.
insert into public.job_private(job_id, lat, lng)
  select id, lat, lng from public.jobs
  on conflict (job_id) do nothing;
update public.jobs set lat = round(lat::numeric * 200) / 200, lng = round(lng::numeric * 200) / 200;

-- Jobs are now created only through create_job (stores blurred public + exact private).
revoke insert on public.jobs from authenticated;
drop policy if exists "post own jobs" on public.jobs;

create or replace function public.create_job(
  p_title text, p_category text, p_pay int, p_duration text, p_schedule text,
  p_description text, p_area text, p_lat double precision, p_lng double precision, p_address text default '')
returns public.jobs
language plpgsql security definer set search_path = public as $$
declare j public.jobs;
begin
  if auth.uid() is null then raise exception 'Not signed in'; end if;
  if not exists (select 1 from public.profiles where id = auth.uid()) then raise exception 'Set up your profile first'; end if;
  insert into public.jobs(poster_id, title, category, pay, duration, schedule, description, area, lat, lng)
  values (auth.uid(), p_title, p_category, p_pay, coalesce(p_duration,''), coalesce(p_schedule,''),
          coalesce(p_description,''), p_area, round(p_lat::numeric * 200) / 200, round(p_lng::numeric * 200) / 200)
  returning * into j;
  insert into public.job_private(job_id, lat, lng, address) values (j.id, p_lat, p_lng, left(coalesce(p_address,''),200));
  return j;
end $$;
revoke all on function public.create_job(text,text,int,text,text,text,text,double precision,double precision,text) from public, anon;
grant execute on function public.create_job(text,text,int,text,text,text,text,double precision,double precision,text) to authenticated;
