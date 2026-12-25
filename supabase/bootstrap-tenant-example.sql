-- Jalankan setelah:
-- 1) Buat akun pengguna di Supabase Dashboard > Authentication > Users.
-- 2) Ganti email di bawah dengan email pengguna yang dibuat.
-- 3) Ubah nama tenant sesuai holding Anda.
with new_tenant as (
  insert into public.tenants(name,industry,language)
  values ('Nama Holding Anda','Multi-industry','id')
  returning id
)
insert into public.tenant_memberships(tenant_id,user_id,role,status)
select new_tenant.id, auth_user.id, 'Administrator Holding', 'active'
from new_tenant
cross join lateral (
  select id from auth.users where email='admin@perusahaan.com' limit 1
) as auth_user;
