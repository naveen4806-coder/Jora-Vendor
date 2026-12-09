-- Allow authenticated users to read their own role for the login gate.
-- Existing policies and grants are preserved; audit them separately.
alter table public.profiles enable row level security;
grant select (id, role) on public.profiles to authenticated;
drop policy if exists "vendor login read own profile" on public.profiles;
create policy "vendor login read own profile" on public.profiles
  for select to authenticated using (id = auth.uid());
