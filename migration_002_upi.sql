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
