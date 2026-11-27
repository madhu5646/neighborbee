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
