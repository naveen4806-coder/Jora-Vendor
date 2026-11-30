-- Apply after 0013. Only orders explicitly assigned to this vendor are visible.
drop policy if exists "orders vendor read" on public.orders;
create policy "orders vendor read" on public.orders for select to authenticated
using (vendor_id = auth.uid() and exists (select 1 from public.profiles where id = auth.uid() and role = 'vendor'));
do $$ begin
  alter publication supabase_realtime add table public.orders;
exception when duplicate_object then null;
end $$;
