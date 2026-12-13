-- Run this entire file in Supabase Dashboard > SQL Editor > New query.
create extension if not exists pgcrypto;

create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  full_name text,
  email text,
  role text not null default 'customer' check (role in ('customer','admin')),
  created_at timestamptz not null default now()
);
create table if not exists public.dogs (
  id uuid primary key default gen_random_uuid(),
  owner_id uuid not null references public.profiles(id) on delete cascade,
  name text not null,
  breed text,
  notes text,
  created_at timestamptz not null default now()
);
create table if not exists public.bookings (
  id uuid primary key default gen_random_uuid(),
  customer_id uuid not null references public.profiles(id) on delete cascade,
  dog_id uuid not null references public.dogs(id) on delete cascade,
  service text not null check (service in ('15-minute walk','30-minute walk','45-minute walk','60-minute walk','Drop-in pet sitting')),
  preferred_date date not null,
  preferred_time time not null,
  special_instructions text,
  status text not null default 'pending' check (status in ('pending','approved','declined','completed','cancellation_requested','cancelled')),
  admin_note text,
  created_at timestamptz not null default now()
);
create table if not exists public.walk_updates (
  id uuid primary key default gen_random_uuid(),
  booking_id uuid not null references public.bookings(id) on delete cascade,
  owner_id uuid not null references public.profiles(id),
  note text,
  media_path text,
  created_at timestamptz not null default now()
);
create table if not exists public.reviews (
  id uuid primary key default gen_random_uuid(),
  customer_id uuid not null references public.profiles(id) on delete cascade,
  rating int not null check (rating between 1 and 5),
  body text not null,
  approved boolean not null default false,
  created_at timestamptz not null default now()
);
create table if not exists public.payment_records (
  id uuid primary key default gen_random_uuid(),
  booking_id uuid not null references public.bookings(id) on delete cascade,
  customer_id uuid not null references public.profiles(id) on delete cascade,
  amount_cents int not null default 0,
  method text check (method in ('cash','cash_app')),
  status text not null default 'unpaid' check (status in ('unpaid','paid')),
  paid_at timestamptz,
  created_at timestamptz not null default now()
);
create table if not exists public.business_settings (
  key text primary key,
  value jsonb not null default '{}'::jsonb,
  updated_at timestamptz not null default now()
);

create or replace function public.is_admin()
returns boolean language sql stable security definer set search_path=public
as $$ select exists(select 1 from public.profiles where id=auth.uid() and role='admin'); $$;

-- Create a profile automatically on sign-up.
create or replace function public.handle_new_user()
returns trigger language plpgsql security definer set search_path=public
as $$
begin
  insert into public.profiles(id, full_name, email)
  values(new.id, coalesce(new.raw_user_meta_data->>'full_name',''), new.email)
  on conflict (id) do nothing;
  return new;
end;
$$;
drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created after insert on auth.users
for each row execute procedure public.handle_new_user();

alter table public.profiles enable row level security;
alter table public.dogs enable row level security;
alter table public.bookings enable row level security;
alter table public.walk_updates enable row level security;
alter table public.reviews enable row level security;
alter table public.payment_records enable row level security;
alter table public.business_settings enable row level security;

create policy "profiles read own or admin" on public.profiles for select to authenticated using (id=auth.uid() or public.is_admin());
create policy "profiles update own or admin" on public.profiles for update to authenticated using (id=auth.uid() or public.is_admin()) with check (id=auth.uid() or public.is_admin());
-- Customers cannot promote themselves: role is protected by a trigger below.
create or replace function public.prevent_role_change()
returns trigger language plpgsql as $$
begin
 if new.role is distinct from old.role and not public.is_admin() then
   raise exception 'Only an administrator can change account roles';
 end if;
 return new;
end; $$;
drop trigger if exists protect_profile_role on public.profiles;
create trigger protect_profile_role before update on public.profiles
for each row execute procedure public.prevent_role_change();

create policy "dogs owner or admin" on public.dogs for all to authenticated
using (owner_id=auth.uid() or public.is_admin()) with check (owner_id=auth.uid() or public.is_admin());
create policy "bookings customer read own admin all" on public.bookings for select to authenticated
using (customer_id=auth.uid() or public.is_admin());
create policy "customer create own pending bookings" on public.bookings for insert to authenticated
with check (customer_id=auth.uid() and status='pending' and exists(select 1 from public.dogs d where d.id=dog_id and d.owner_id=auth.uid()));
create policy "customer cancellation request or admin update" on public.bookings for update to authenticated
using (customer_id=auth.uid() or public.is_admin())
with check ((public.is_admin()) or (customer_id=auth.uid() and status='cancellation_requested'));
create policy "walk updates customer read own or admin" on public.walk_updates for select to authenticated
using (public.is_admin() or exists(select 1 from public.bookings b where b.id=booking_id and b.customer_id=auth.uid()));
create policy "admin add walk updates" on public.walk_updates for insert to authenticated
with check (public.is_admin() and owner_id=auth.uid());
create policy "reviews customer read own or approved public" on public.reviews for select
using (approved=true or customer_id=auth.uid() or public.is_admin());
create policy "customer create own review" on public.reviews for insert to authenticated
with check (customer_id=auth.uid() and approved=false);
create policy "admin manage reviews" on public.reviews for update to authenticated
using (public.is_admin()) with check (public.is_admin());
create policy "payment owner or admin" on public.payment_records for select to authenticated
using (customer_id=auth.uid() or public.is_admin());
create policy "admin manage payments" on public.payment_records for all to authenticated
using (public.is_admin()) with check (public.is_admin());
create policy "admin manage business settings" on public.business_settings for all to authenticated
using (public.is_admin()) with check (public.is_admin());

-- Private storage bucket for walk photos/videos.
insert into storage.buckets(id,name,public,file_size_limit,allowed_mime_types)
values('walk-media','walk-media',false,52428800,array['image/jpeg','image/png','image/webp','video/mp4','video/quicktime'])
on conflict(id) do nothing;
create policy "admin upload walk media" on storage.objects for insert to authenticated
with check (bucket_id='walk-media' and public.is_admin());
create policy "customer or admin view their walk media" on storage.objects for select to authenticated
using (bucket_id='walk-media' and (public.is_admin() or exists(
  select 1 from public.walk_updates u join public.bookings b on b.id=u.booking_id
  where u.media_path=name and b.customer_id=auth.uid()
)));
create policy "admin delete walk media" on storage.objects for delete to authenticated
using (bucket_id='walk-media' and public.is_admin());

-- IMPORTANT: after creating your own account, promote ONLY that account using the SQL
-- in SETUP.md. Never make a public admin registration option.
