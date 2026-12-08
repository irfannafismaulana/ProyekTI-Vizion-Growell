-- GroWell v0.7 — fitur tenaga kesehatan dari desain "GROWELL DASHBOARD TENAKES"
-- (port growell_frontend): jadwal konsultasi video/telepon & kontrol dengan status,
-- rekomendasi gizi per anak, permintaan perbaikan dokumen STR, dan nakes boleh
-- memulai percakapan dengan orang tua anak binaan.

-- ============================================================ Jadwal (appointments)
alter table public.appointments
  add column kind text not null default 'kontrol' check (kind in ('kontrol', 'video', 'telepon')),
  add column location text not null default '' check (char_length(location) <= 200),
  add column note text not null default '' check (char_length(note) <= 1000),
  add column status text not null default 'terjadwal' check (status in ('terjadwal', 'selesai', 'dibatalkan')),
  add column updated_at timestamptz not null default now();
create index on public.appointments (doctor_id, scheduled_at);

-- Bentrok: satu nakes tidak boleh punya dua sesi terjadwal berjarak < 30 menit.
create function public.validate_appointment() returns trigger
language plpgsql set search_path = ''
as $$
begin
  new.updated_at := now();
  if new.status = 'terjadwal' and exists (
    select 1 from public.appointments a
    where a.doctor_id = new.doctor_id
      and a.id <> new.id
      and a.status = 'terjadwal'
      and abs(extract(epoch from (a.scheduled_at - new.scheduled_at))) < 1800
  ) then
    raise exception 'Jadwal berdekatan dengan sesi lain. Beri jeda 30 menit.' using errcode = '23514';
  end if;
  if tg_op = 'UPDATE' and old.status <> 'terjadwal' and new.status is distinct from old.status then
    raise exception 'Jadwal yang sudah selesai atau dibatalkan tidak dapat diubah.' using errcode = '23514';
  end if;
  return new;
end;
$$;

create trigger validate_appointment
  before insert or update on public.appointments
  for each row execute function public.validate_appointment();

-- Nakes pembuat jadwal boleh mengubah waktu/lokasi/catatan, membatalkan, atau menyelesaikan.
create policy "nakes mengubah jadwal sendiri" on public.appointments for update to authenticated
  using (doctor_id = auth.uid() and public.is_verified_health())
  with check (doctor_id = auth.uid() and public.is_verified_health());

-- ============================================================ Rekomendasi gizi
create table public.child_recommendations (
  id text primary key default gen_random_uuid()::text,
  child_id text not null references public.children (id) on delete cascade,
  doctor_id uuid not null default auth.uid() references public.profiles (id) on delete cascade,
  body text not null check (char_length(btrim(body)) between 1 and 2000),
  created_at timestamptz not null default now()
);
create index on public.child_recommendations (child_id, created_at desc);
alter table public.child_recommendations enable row level security;

create policy "rekomendasi terlihat orang tua dan nakes" on public.child_recommendations for select to authenticated
  using (public.is_parent_of(child_id) or public.is_verified_health() or public.is_admin());
create policy "nakes menulis rekomendasi" on public.child_recommendations for insert to authenticated
  with check (doctor_id = auth.uid() and public.is_verified_health());
revoke all on public.child_recommendations from anon;

-- ============================================================ Perbaikan dokumen STR
alter table public.profiles add column str_review_note text check (char_length(str_review_note) <= 500);
comment on column public.profiles.str_review_note is
  'Diisi admin bila dokumen STR perlu diperbaiki; dikosongkan saat nakes mengunggah ulang.';

-- Admin saja yang boleh mengisi catatan perbaikan; pemilik hanya boleh mengosongkannya
-- (saat mengunggah dokumen baru).
create or replace function public.protect_profile_columns() returns trigger
language plpgsql security definer set search_path = ''
as $$
begin
  if coalesce(auth.role(), '') in ('authenticated', 'anon') and not public.is_admin() then
    if new.role is distinct from old.role or new.verified is distinct from old.verified
       or new.id is distinct from old.id or new.email is distinct from old.email then
      raise exception 'Hanya admin yang dapat mengubah peran atau status verifikasi STR.' using errcode = '42501';
    end if;
    if new.str_review_note is distinct from old.str_review_note and new.str_review_note is not null then
      raise exception 'Hanya admin yang dapat meminta perbaikan dokumen STR.' using errcode = '42501';
    end if;
  end if;
  return new;
end;
$$;

-- ============================================================ Percakapan dimulai nakes
-- Nakes terverifikasi boleh menghubungi orang tua anak binaan (tindak lanjut jadwal/rekomendasi).
create policy "nakes membuka percakapan dengan orang tua" on public.consult_threads for insert to authenticated
  with check (
    doctor_id = auth.uid()
    and public.is_verified_health()
    and exists (select 1 from public.profiles p where p.id = parent_id and p.role = 'parent')
  );

-- ============================================================ Realtime
alter publication supabase_realtime add table public.child_recommendations;
