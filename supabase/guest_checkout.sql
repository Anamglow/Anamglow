-- Permit delivery address without a separate city field.
alter table public.orders alter column city drop not null;
-- Guest users may shop but cannot apply for staff roles or obtain privileged access.
alter policy "staff application submit" on public.staff_applications with check (user_id=(select auth.uid()) and not coalesce((select (auth.jwt()->>'is_anonymous')::boolean),false));
create or replace function private.can(p text) returns boolean language sql stable security definer set search_path = '' as $$
 select not coalesce((select (auth.jwt()->>'is_anonymous')::boolean),false) and exists(select 1 from public.memberships m where m.user_id=(select auth.uid()) and m.active and (m.role='owner' or (p<>'manage_staff' and p=any(m.permissions))))
$$;