-- ANAM GLOW: isolated first release, explicit grants and row-level security.
create schema if not exists private;
revoke all on schema private from public;
grant usage on schema private to authenticated;
create table public.memberships (
 user_id uuid primary key references auth.users(id) on delete cascade,
 role text not null check(role in ('owner','manager','staff')),
 permissions text[] not null default '{}',
 active boolean not null default true,
 created_at timestamptz not null default now()
);
create function private.can(p text) returns boolean language sql stable security definer set search_path = '' as $$
 select exists(select 1 from public.memberships m where m.user_id=(select auth.uid()) and m.active and (m.role='owner' or p=any(m.permissions)))
$$;
revoke all on function private.can(text) from public;
grant execute on function private.can(text) to authenticated;
create table public.profiles (
 id uuid primary key references auth.users(id) on delete cascade,
 name text not null check(length(name)<=100),
 phone text check(length(phone)<=32),
 created_at timestamptz not null default now()
);
create table public.products (
 id uuid primary key default gen_random_uuid(),
 name text not null check(length(name) between 1 and 140),
 category text not null check(category in ('Makeup','Skincare','Perfume','Accessories')),
 description text not null default '',
 price integer not null check(price between 0 and 1000000),
 original_price integer check(original_price>=price),
 stock integer not null default 0 check(stock>=0),
 photo integer not null default 1 check(photo between 0 and 5),
 image_url text check(image_url is null or length(image_url)<=1000),
 featured boolean not null default false,
 active boolean not null default true,
 created_at timestamptz not null default now()
);
create table public.store_settings (
 id int primary key check(id=1),
 announcement text not null default 'Preview collection — online sales coming soon',
 test_mode boolean not null default true,
 shipping_fee integer not null default 150 check(shipping_fee>=0),
 free_shipping_threshold integer not null default 3000 check(free_shipping_threshold>=0)
);
create table public.orders (
 id uuid primary key default gen_random_uuid(),
 order_no text unique not null default ('AG-'||upper(substr(replace(gen_random_uuid()::text,'-',''),1,10))),
 user_id uuid not null references auth.users(id),
 customer_name text not null check(length(customer_name) between 2 and 100),
 phone text not null check(length(phone) between 7 and 32),
 city text not null check(length(city) between 2 and 100),
 address text not null check(length(address) between 5 and 500),
 items jsonb not null,
 subtotal integer not null default 0,
 shipping integer not null default 0,
 total integer not null default 0,
 payment_method text not null default 'Test COD' check(payment_method in ('Test COD','COD')),
 status text not null default 'Pending' check(status in ('Pending','Confirmed','Packed','Shipped','Delivered','Cancelled','Returned','Refunded')),
 tracking_number text not null default '',
 is_test boolean not null default true,
 created_at timestamptz not null default now()
);
create table public.staff_applications (
 user_id uuid primary key references auth.users(id) on delete cascade,
 full_name text not null check(length(full_name) between 2 and 100),
 phone text not null check(length(phone) between 7 and 32),
 desired_role text not null default 'Staff',
 status text not null default 'Pending' check(status in ('Pending','Approved','Rejected')),
 created_at timestamptz not null default now()
);
create table public.activity_log (
 id bigint generated always as identity primary key,
 actor_id uuid references auth.users(id) on delete set null,
 action text not null,
 entity_id text not null,
 created_at timestamptz not null default now()
);
create function private.prepare_order() returns trigger language plpgsql set search_path='' as $$
declare line jsonb; p public.products%rowtype; qty integer; total_amount bigint:=0; normalized jsonb:='[]'::jsonb; s public.store_settings%rowtype;
begin
 if (select auth.uid()) is null or new.user_id<>(select auth.uid()) then raise exception 'Sign in required'; end if;
 if jsonb_typeof(new.items)<>'array' or jsonb_array_length(new.items) not between 1 and 30 then raise exception 'Invalid cart'; end if;
 for line in select value from jsonb_array_elements(new.items) loop
  qty := (line->>'qty')::integer;
  if qty not between 1 and 20 or qty is null then raise exception 'Invalid quantity'; end if;
  select * into p from public.products where id=(line->>'id')::uuid and active;
  if not found or p.stock<qty then raise exception 'Product unavailable'; end if;
  if exists (select 1 from jsonb_array_elements(normalized) x where x->>'id'=p.id::text) then raise exception 'Duplicate item'; end if;
  total_amount:=total_amount+p.price::bigint*qty;
  normalized:=normalized||jsonb_build_array(jsonb_build_object('id',p.id,'name',p.name,'price',p.price,'qty',qty));
 end loop;
 if total_amount>10000000 then raise exception 'Order total exceeds limit'; end if;
 select * into s from public.store_settings where id=1;
 if not found then raise exception 'Store unavailable'; end if;
 new.items:=normalized; new.subtotal:=total_amount; new.shipping:=case when total_amount>=s.free_shipping_threshold then 0 else s.shipping_fee end;
 new.total:=new.subtotal+new.shipping; new.status:='Pending'; new.tracking_number:=''; new.is_test:=s.test_mode;
 new.payment_method:=case when s.test_mode then 'Test COD' else 'COD' end;
 new.created_at:=now();
 return new;
end $$;
revoke all on function private.prepare_order() from public;
create trigger prepare_order before insert on public.orders for each row execute function private.prepare_order();
create function private.log_action() returns trigger language plpgsql security definer set search_path='' as $$
begin
 insert into public.activity_log(actor_id,action,entity_id) values ((select auth.uid()), TG_TABLE_NAME||':'||TG_OP,case when TG_OP='DELETE' then coalesce(to_jsonb(old)->>'id',to_jsonb(old)->>'user_id','') else coalesce(to_jsonb(new)->>'id',to_jsonb(new)->>'user_id','') end);
 if TG_OP='DELETE' then return old; end if;
 return new;
end $$;
revoke all on function private.log_action() from public;
create trigger product_activity after insert or update or delete on public.products for each row execute function private.log_action();
create trigger order_activity after update on public.orders for each row execute function private.log_action();
create trigger membership_activity after insert or update or delete on public.memberships for each row execute function private.log_action();
create trigger settings_activity after update on public.store_settings for each row execute function private.log_action();
alter table public.memberships enable row level security;
alter table public.profiles enable row level security;
alter table public.products enable row level security;
alter table public.store_settings enable row level security;
alter table public.orders enable row level security;
alter table public.staff_applications enable row level security;
alter table public.activity_log enable row level security;
revoke all on public.memberships,public.profiles,public.products,public.store_settings,public.orders,public.staff_applications,public.activity_log from anon,authenticated;
grant select on public.products,public.store_settings to anon,authenticated;
grant select on public.memberships,public.profiles,public.orders,public.staff_applications,public.activity_log to authenticated;
grant insert,update,delete on public.products,public.memberships to authenticated;
grant insert,update on public.profiles to authenticated;
grant insert(user_id,customer_name,phone,city,address,items) on public.orders to authenticated;
grant update(status,tracking_number) on public.orders to authenticated;
grant insert(user_id,full_name,phone,desired_role) on public.staff_applications to authenticated;
grant update(status) on public.staff_applications to authenticated;
grant update(announcement,shipping_fee,free_shipping_threshold) on public.store_settings to authenticated;
create policy "role read" on public.memberships for select to authenticated using(user_id=(select auth.uid()) or (select private.can('manage_staff')));
create policy "role add" on public.memberships for insert to authenticated with check((select private.can('manage_staff')) and role<>'owner' and user_id<>(select auth.uid()));
create policy "role change" on public.memberships for update to authenticated using((select private.can('manage_staff')) and role<>'owner' and user_id<>(select auth.uid())) with check((select private.can('manage_staff')) and role<>'owner' and user_id<>(select auth.uid()));
create policy "role remove" on public.memberships for delete to authenticated using((select private.can('manage_staff')) and role<>'owner' and user_id<>(select auth.uid()));
create policy "profile read" on public.profiles for select to authenticated using(id=(select auth.uid()) or (select private.can('manage_staff')));
create policy "profile create" on public.profiles for insert to authenticated with check(id=(select auth.uid()));
create policy "profile update" on public.profiles for update to authenticated using(id=(select auth.uid())) with check(id=(select auth.uid()));
create policy "public catalog" on public.products for select to anon,authenticated using(active);
create policy "manage catalog read" on public.products for select to authenticated using((select private.can('manage_products')));
create policy "manage catalog insert" on public.products for insert to authenticated with check((select private.can('manage_products')));
create policy "manage catalog update" on public.products for update to authenticated using((select private.can('manage_products'))) with check((select private.can('manage_products')));
create policy "manage catalog delete" on public.products for delete to authenticated using((select private.can('manage_products')));
create policy "settings read" on public.store_settings for select to anon,authenticated using(true);
create policy "settings edit" on public.store_settings for update to authenticated using((select private.can('manage_settings'))) with check((select private.can('manage_settings')));
create policy "order read" on public.orders for select to authenticated using(user_id=(select auth.uid()) or (select private.can('manage_orders')));
create policy "order create" on public.orders for insert to authenticated with check(user_id=(select auth.uid()));
create policy "order update" on public.orders for update to authenticated using((select private.can('manage_orders'))) with check((select private.can('manage_orders')));
create policy "staff application read" on public.staff_applications for select to authenticated using(user_id=(select auth.uid()) or (select private.can('manage_staff')));
create policy "staff application submit" on public.staff_applications for insert to authenticated with check(user_id=(select auth.uid()));
create policy "staff application review" on public.staff_applications for update to authenticated using((select private.can('manage_staff'))) with check((select private.can('manage_staff')));
create policy "audit read" on public.activity_log for select to authenticated using((select private.can('view_audit')));
create index orders_user_id_idx on public.orders(user_id);
create index products_category_idx on public.products(category);
create index audit_actor_idx on public.activity_log(actor_id);
insert into public.store_settings(id) values(1);
insert into public.products(name,category,description,price,original_price,stock,photo,featured) values
('Velvet Matte Lipstick','Makeup','A soft rose-toned sample lipstick for the preview collection.',899,1099,15,1,true),
('Rose Petal Blush','Makeup','A rosy everyday powder blush. Sample product.',1250,null,12,2,true),
('Dew Glow Serum','Skincare','A lightweight serum concept for the preview collection.',1499,1799,10,3,true),
('Floral Eau de Parfum','Perfume','A feminine floral fragrance concept. Sample product.',1850,null,8,4,true),
('Pearl Hair Clip','Accessories','A rose-gold pearl accessory. Sample product.',590,null,20,5,true);
