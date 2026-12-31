-- Growell v0.9 — persetujuan privasi (UU PDP), komentar Reels, statistik suka/komentar.

-- ============================================================ Persetujuan
-- Versi dokumen Kebijakan Privasi & Syarat Penggunaan yang disetujui pengguna.
-- Diisi sendiri oleh pemilik akun lewat aplikasi (halaman Persetujuan).
alter table public.profiles
  add column consent_version text,
  add column consent_at timestamptz;

comment on column public.profiles.consent_version is 'Versi Kebijakan Privasi & Syarat Penggunaan yang disetujui (mis. 2026-12-31).';
comment on column public.profiles.consent_at is 'Waktu persetujuan diberikan; null = belum menyetujui.';

-- ============================================================ Komentar Reels
create table public.reel_comments (
  id uuid primary key default gen_random_uuid(),
  reel_id text not null check (length(reel_id) between 1 and 100),
  user_id uuid not null default auth.uid() references public.profiles (id) on delete cascade,
  -- Nama disalin saat menulis: orang tua lain tidak boleh membaca profil penulis.
  author_name text not null default '',
  author_role public.user_role,
  body text not null check (length(btrim(body)) between 1 and 500),
  created_at timestamptz not null default now()
);
create index on public.reel_comments (reel_id, created_at);
alter table public.reel_comments enable row level security;

create function public.fill_reel_comment() returns trigger
language plpgsql security definer set search_path = ''
as $$
declare
  p record;
begin
  select name, role into p from public.profiles where id = auth.uid();
  new.user_id := auth.uid();
  new.author_name := coalesce(p.name, 'Pengguna');
  new.author_role := p.role;
  new.body := btrim(new.body);
  new.created_at := now();
  return new;
end;
$$;

create trigger fill_reel_comment before insert on public.reel_comments
  for each row execute function public.fill_reel_comment();

create policy "komentar terlihat semua pengguna" on public.reel_comments for select to authenticated using (true);
create policy "menulis komentar" on public.reel_comments for insert to authenticated
  with check (
    user_id = auth.uid()
    and (public.my_role() in ('parent', 'teen') or public.is_verified_health())
  );
-- Penulis menghapus komentarnya; nakes terverifikasi & admin memoderasi.
create policy "hapus komentar" on public.reel_comments for delete to authenticated
  using (user_id = auth.uid() or public.is_verified_health() or public.is_admin());

-- ============================================================ Statistik Reels
-- reel_likes hanya terlihat oleh pemiliknya, jadi jumlah suka dihitung di server.
create function public.reel_stats() returns table (reel_id text, likes bigint, comments bigint)
language sql stable security definer set search_path = ''
as $$
  select coalesce(l.reel_id, c.reel_id), coalesce(l.n, 0), coalesce(c.n, 0)
  from (select r.reel_id, count(*) as n from public.reel_likes r group by r.reel_id) l
  full join (select k.reel_id, count(*) as n from public.reel_comments k group by k.reel_id) c on c.reel_id = l.reel_id
$$;
revoke all on function public.reel_stats() from public, anon;
grant execute on function public.reel_stats() to authenticated;

alter publication supabase_realtime add table public.reel_comments;
