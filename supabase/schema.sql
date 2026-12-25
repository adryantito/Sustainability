-- Sustainability PWA V1.0 — Supabase / PostgreSQL
-- Jalankan sekali melalui Supabase Dashboard > SQL Editor.
create extension if not exists pgcrypto;

create table if not exists public.tenants (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  industry text not null default 'Multi-industry',
  language text not null default 'id' check (language in ('id','en')),
  created_at timestamptz not null default now()
);

create table if not exists public.profiles (
  user_id uuid primary key references auth.users(id) on delete cascade,
  full_name text not null default '',
  email text not null default '',
  created_at timestamptz not null default now()
);

create table if not exists public.tenant_memberships (
  id uuid primary key default gen_random_uuid(),
  tenant_id uuid not null references public.tenants(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  role text not null default 'Viewer',
  company_id text,
  org_node_id text,
  status text not null default 'active' check (status in ('active','inactive')),
  created_at timestamptz not null default now(),
  unique (tenant_id,user_id)
);

create table if not exists public.companies (
  id text not null,
  tenant_id uuid not null references public.tenants(id) on delete cascade,
  name text not null,
  code text,
  industry text,
  location text,
  parent_id text,
  status text not null default 'Active',
  payload jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  primary key (tenant_id,id)
);

create table if not exists public.org_units (
  id text not null,
  tenant_id uuid not null references public.tenants(id) on delete cascade,
  company_id text not null,
  parent_id text,
  name text not null,
  code text,
  unit_type text,
  payload jsonb not null default '{}'::jsonb,
  primary key (tenant_id,id)
);

create table if not exists public.esg_indicators (
  id text not null,
  tenant_id uuid not null references public.tenants(id) on delete cascade,
  name text not null,
  pillar text not null check (pillar in ('Environmental','Social','Governance')),
  module text,
  unit text,
  target numeric,
  periodicity text,
  method text,
  payload jsonb not null default '{}'::jsonb,
  primary key (tenant_id,id)
);

create table if not exists public.esg_measurements (
  id text not null,
  tenant_id uuid not null references public.tenants(id) on delete cascade,
  company_id text,
  org_node_id text,
  location_id text,
  indicator_id text,
  period text not null,
  value numeric,
  unit text,
  status text not null default 'Draft',
  submitted_by uuid references auth.users(id),
  reviewed_by uuid references auth.users(id),
  evidence_path text,
  payload jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  primary key (tenant_id,id)
);

create table if not exists public.programs (
  id text not null,
  tenant_id uuid not null references public.tenants(id) on delete cascade,
  company_id text,
  name text not null,
  owner text,
  status text,
  progress numeric default 0,
  due_date date,
  payload jsonb not null default '{}'::jsonb,
  primary key (tenant_id,id)
);

create table if not exists public.approval_workflows (
  id uuid primary key default gen_random_uuid(),
  tenant_id uuid not null references public.tenants(id) on delete cascade,
  name text not null default 'Alur Persetujuan Default',
  stages jsonb not null default '[]'::jsonb,
  is_active boolean not null default true,
  updated_at timestamptz not null default now()
);

create table if not exists public.audit_logs (
  id uuid primary key default gen_random_uuid(),
  tenant_id uuid not null references public.tenants(id) on delete cascade,
  actor_id uuid references auth.users(id),
  action text not null,
  entity_type text,
  entity_id text,
  detail jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now()
);

-- Adapter V1.0 awal: menyimpan snapshot workspace agar UI V0.9.1 dapat
-- beralih ke database terpusat tanpa menghilangkan struktur data yang sudah ada.
create table if not exists public.workspace_snapshots (
  tenant_id uuid primary key references public.tenants(id) on delete cascade,
  payload jsonb not null,
  updated_by uuid references auth.users(id),
  updated_at timestamptz not null default now()
);

create index if not exists idx_memberships_user on public.tenant_memberships(user_id,status);
create index if not exists idx_measurements_tenant_period on public.esg_measurements(tenant_id,period);
create index if not exists idx_measurements_tenant_status on public.esg_measurements(tenant_id,status);
create index if not exists idx_audit_tenant_created on public.audit_logs(tenant_id,created_at desc);

create or replace function public.is_tenant_member(target_tenant uuid)
returns boolean language sql stable security definer set search_path=public
as $$
  select exists (
    select 1 from public.tenant_memberships m
    where m.tenant_id=target_tenant and m.user_id=auth.uid() and m.status='active'
  );
$$;

create or replace function public.is_tenant_admin(target_tenant uuid)
returns boolean language sql stable security definer set search_path=public
as $$
  select exists (
    select 1 from public.tenant_memberships m
    where m.tenant_id=target_tenant and m.user_id=auth.uid()
      and m.status='active' and m.role in ('Administrator Holding','Tenant Admin')
  );
$$;

alter table public.tenants enable row level security;
alter table public.profiles enable row level security;
alter table public.tenant_memberships enable row level security;
alter table public.companies enable row level security;
alter table public.org_units enable row level security;
alter table public.esg_indicators enable row level security;
alter table public.esg_measurements enable row level security;
alter table public.programs enable row level security;
alter table public.approval_workflows enable row level security;
alter table public.audit_logs enable row level security;
alter table public.workspace_snapshots enable row level security;

drop policy if exists "tenant members can read own tenant" on public.tenants;
create policy "tenant members can read own tenant" on public.tenants for select using (public.is_tenant_member(id));
drop policy if exists "users read own profile" on public.profiles;
create policy "users read own profile" on public.profiles for select using (user_id=auth.uid());
drop policy if exists "users update own profile" on public.profiles;
create policy "users update own profile" on public.profiles for update using (user_id=auth.uid()) with check (user_id=auth.uid());
drop policy if exists "members read tenant memberships" on public.tenant_memberships;
create policy "members read tenant memberships" on public.tenant_memberships for select using (user_id=auth.uid() or public.is_tenant_admin(tenant_id));

-- Tenant-scoped access policies. All rows are isolated by tenant_id.
do $$
declare t text;
begin
  foreach t in array array['companies','org_units','esg_indicators','esg_measurements','programs','approval_workflows','audit_logs','workspace_snapshots']
  loop
    execute format('drop policy if exists %I on public.%I', t||'_tenant_select', t);
    execute format('create policy %I on public.%I for select using (public.is_tenant_member(tenant_id))', t||'_tenant_select', t);
    execute format('drop policy if exists %I on public.%I', t||'_tenant_insert', t);
    execute format('create policy %I on public.%I for insert with check (public.is_tenant_member(tenant_id))', t||'_tenant_insert', t);
    execute format('drop policy if exists %I on public.%I', t||'_tenant_update', t);
    execute format('create policy %I on public.%I for update using (public.is_tenant_member(tenant_id)) with check (public.is_tenant_member(tenant_id))', t||'_tenant_update', t);
    execute format('drop policy if exists %I on public.%I', t||'_tenant_delete', t);
    execute format('create policy %I on public.%I for delete using (public.is_tenant_admin(tenant_id))', t||'_tenant_delete', t);
  end loop;
end $$;

-- Storage bucket untuk bukti pengukuran. Path file wajib diawali tenant UUID.
insert into storage.buckets(id,name,public,file_size_limit,allowed_mime_types)
values ('esg-evidence','esg-evidence',false,10485760,
  array['application/pdf','image/png','image/jpeg','text/csv','application/vnd.openxmlformats-officedocument.spreadsheetml.sheet'])
on conflict (id) do nothing;

drop policy if exists "tenant members upload evidence" on storage.objects;
create policy "tenant members upload evidence" on storage.objects for insert to authenticated
with check (bucket_id='esg-evidence' and public.is_tenant_member((storage.foldername(name))[1]::uuid));
drop policy if exists "tenant members read evidence" on storage.objects;
create policy "tenant members read evidence" on storage.objects for select to authenticated
using (bucket_id='esg-evidence' and public.is_tenant_member((storage.foldername(name))[1]::uuid));
drop policy if exists "tenant admins delete evidence" on storage.objects;
create policy "tenant admins delete evidence" on storage.objects for delete to authenticated
using (bucket_id='esg-evidence' and public.is_tenant_admin((storage.foldername(name))[1]::uuid));
