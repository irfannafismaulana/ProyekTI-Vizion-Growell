-- GroWell v0.8 — foto profil orang tua, tenaga kesehatan, dan anak.
-- Bucket privat `avatars`:
--   u/<id pengguna>/<berkas>  foto profil pengguna (orang tua, remaja, nakes, admin)
--   c/<id anak>/<berkas>      foto anak (diunggah orang tuanya)
-- Berkas ditampilkan lewat signed URL; RLS Storage memeriksa hak lihat.

alter table public.profiles add column avatar_path text;
alter table public.children add column photo_path text;

comment on column public.profiles.avatar_path is 'Jalur foto profil di bucket privat avatars (u/<id>/...).';
comment on column public.children.photo_path is 'Jalur foto anak di bucket privat avatars (c/<id anak>/...).';

-- Jalur hanya boleh menunjuk ke folder pemiliknya sendiri.
alter table public.profiles add constraint avatar_path_own_folder
  check (avatar_path is null or avatar_path like 'u/' || id::text || '/%');
alter table public.children add constraint photo_path_own_folder
  check (photo_path is null or photo_path like 'c/' || id || '/%');

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('avatars', 'avatars', false, 3145728, array['image/jpeg', 'image/png', 'image/webp'])
on conflict (id) do update
  set public = excluded.public,
      file_size_limit = excluded.file_size_limit,
      allowed_mime_types = excluded.allowed_mime_types;

-- Hak lihat profil (sama dengan kebijakan select profiles) untuk dipakai RLS Storage.
create function public.can_see_profile(target text) returns boolean
language sql stable security definer set search_path = ''
as $$
  select target = auth.uid()::text
      or public.is_admin()
      or public.is_verified_health()
      or exists (select 1 from public.profiles p where p.id::text = target and p.role = 'health' and p.verified)
      or exists (select 1 from public.consult_threads t
                 where (t.parent_id = auth.uid() and t.doctor_id::text = target)
                    or (t.doctor_id = auth.uid() and t.parent_id::text = target))
$$;

create policy "lihat foto profil dan anak" on storage.objects for select to authenticated
  using (
    bucket_id = 'avatars'
    and (
      ((storage.foldername(name))[1] = 'u' and public.can_see_profile((storage.foldername(name))[2]))
      or ((storage.foldername(name))[1] = 'c'
          and (public.is_parent_of((storage.foldername(name))[2]) or public.is_verified_health() or public.is_admin()))
    )
  );

create policy "unggah foto profil sendiri atau anak sendiri" on storage.objects for insert to authenticated
  with check (
    bucket_id = 'avatars'
    and (
      ((storage.foldername(name))[1] = 'u' and (storage.foldername(name))[2] = auth.uid()::text)
      or ((storage.foldername(name))[1] = 'c' and public.is_parent_of((storage.foldername(name))[2]))
    )
  );

create policy "hapus foto profil sendiri atau anak sendiri" on storage.objects for delete to authenticated
  using (
    bucket_id = 'avatars'
    and (
      ((storage.foldername(name))[1] = 'u' and (storage.foldername(name))[2] = auth.uid()::text)
      or ((storage.foldername(name))[1] = 'c' and public.is_parent_of((storage.foldername(name))[2]))
    )
  );
