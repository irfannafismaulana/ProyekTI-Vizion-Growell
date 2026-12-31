-- Growell v0.9.3 — chat (tanda dibaca, foto, hapus pesan), laporan komentar, kelola posyandu, 60 soal kuis baru.

-- ============================================================ Chat: tanda dibaca
alter table public.consult_threads
  add column parent_read_at timestamptz,
  add column doctor_read_at timestamptz;
-- Percakapan lama dianggap sudah dibaca agar tidak semuanya muncul sebagai pesan baru.
update public.consult_threads set parent_read_at = now(), doctor_read_at = now();

create function public.mark_thread_read(p_thread text) returns void
language sql security definer set search_path = ''
as $$
  update public.consult_threads
     set parent_read_at = case when parent_id = auth.uid() then now() else parent_read_at end,
         doctor_read_at = case when doctor_id = auth.uid() then now() else doctor_read_at end
   where id = p_thread and auth.uid() in (parent_id, doctor_id)
$$;
revoke all on function public.mark_thread_read(text) from public, anon;
grant execute on function public.mark_thread_read(text) to authenticated;

-- ============================================================ Chat: foto & hapus pesan
alter table public.consult_messages
  add column image_path text,
  add column deleted_at timestamptz,
  -- Foto hanya boleh menunjuk ke folder pengirimnya di percakapan itu.
  add constraint image_path_own_folder
    check (image_path is null or image_path like thread_id || '/' || sender_id::text || '/%');

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('chat-photos', 'chat-photos', false, 3145728, array['image/jpeg', 'image/png', 'image/webp'])
on conflict (id) do update
  set public = excluded.public,
      file_size_limit = excluded.file_size_limit,
      allowed_mime_types = excluded.allowed_mime_types;

create policy "lihat foto chat" on storage.objects for select to authenticated
  using (bucket_id = 'chat-photos' and public.is_thread_member((storage.foldername(name))[1]));
create policy "kirim foto chat" on storage.objects for insert to authenticated
  with check (
    bucket_id = 'chat-photos'
    and public.is_thread_member((storage.foldername(name))[1])
    and (storage.foldername(name))[2] = auth.uid()::text
  );
create policy "hapus foto chat sendiri" on storage.objects for delete to authenticated
  using (bucket_id = 'chat-photos' and (storage.foldername(name))[2] = auth.uid()::text);

-- Isi pesan dikosongkan, tetapi barisnya tetap ada supaya lawan bicara tahu ada pesan yang dihapus.
create function public.delete_consult_message(p_id text) returns void
language plpgsql security definer set search_path = ''
as $$
begin
  update public.consult_messages
     set body = 'Pesan ini telah dihapus', image_path = null, deleted_at = now()
   where id = p_id and sender_id = auth.uid() and deleted_at is null;
  if not found then
    raise exception 'Hanya pengirim yang dapat menghapus pesannya.' using errcode = '42501';
  end if;
end;
$$;
revoke all on function public.delete_consult_message(text) from public, anon;
grant execute on function public.delete_consult_message(text) to authenticated;

-- ============================================================ Laporan komentar Reels
create table public.comment_reports (
  comment_id uuid not null references public.reel_comments (id) on delete cascade,
  reporter_id uuid not null default auth.uid() references public.profiles (id) on delete cascade,
  reason text not null check (reason in ('salah', 'kasar', 'spam', 'privasi')),
  created_at timestamptz not null default now(),
  primary key (comment_id, reporter_id)
);
alter table public.comment_reports enable row level security;
revoke all on public.comment_reports from anon;

create policy "melapor komentar orang lain" on public.comment_reports for insert to authenticated
  with check (
    reporter_id = auth.uid()
    and exists (select 1 from public.reel_comments c where c.id = comment_id and c.user_id <> auth.uid())
  );
-- Pelapor hanya melihat laporannya sendiri; admin menindaklanjuti.
create policy "laporan terlihat pelapor dan admin" on public.comment_reports for select to authenticated
  using (reporter_id = auth.uid() or public.is_admin());
create policy "admin menutup laporan" on public.comment_reports for delete to authenticated
  using (public.is_admin());

-- ============================================================ Kelola posyandu (admin)
alter table public.posyandu
  add constraint posyandu_isian check (char_length(btrim(name)) between 3 and 80 and char_length(btrim(region)) between 3 and 80);
create policy "admin menambah posyandu" on public.posyandu for insert to authenticated with check (public.is_admin());
create policy "admin mengubah posyandu" on public.posyandu for update to authenticated
  using (public.is_admin()) with check (public.is_admin());

-- ============================================================ Soal kuis tambahan (kunci server)
insert into public.quiz_questions (id, category, difficulty, answer) values
  ('u13', 'umum', 'mudah', 1),
  ('u14', 'umum', 'mudah', 2),
  ('u15', 'umum', 'mudah', 0),
  ('u16', 'umum', 'mudah', 1),
  ('u17', 'umum', 'mudah', 0),
  ('u18', 'umum', 'mudah', 1),
  ('u19', 'umum', 'mudah', 2),
  ('u20', 'umum', 'sedang', 0),
  ('u21', 'umum', 'sedang', 1),
  ('u22', 'umum', 'sedang', 2),
  ('u23', 'umum', 'sedang', 0),
  ('u24', 'umum', 'sedang', 1),
  ('u25', 'umum', 'sedang', 1),
  ('u26', 'umum', 'sedang', 1),
  ('u27', 'umum', 'sulit', 2),
  ('u28', 'umum', 'sulit', 1),
  ('u29', 'umum', 'sulit', 0),
  ('u30', 'umum', 'sulit', 2),
  ('u31', 'umum', 'sulit', 0),
  ('u32', 'umum', 'sulit', 1),
  ('u33', 'umum', 'sulit', 1),
  ('u34', 'umum', 'sulit', 0),
  ('r13', 'remaja', 'mudah', 1),
  ('r14', 'remaja', 'mudah', 0),
  ('r15', 'remaja', 'mudah', 2),
  ('r16', 'remaja', 'mudah', 0),
  ('r17', 'remaja', 'mudah', 1),
  ('r18', 'remaja', 'mudah', 2),
  ('r19', 'remaja', 'mudah', 0),
  ('r20', 'remaja', 'sedang', 2),
  ('r21', 'remaja', 'sedang', 1),
  ('r22', 'remaja', 'sedang', 1),
  ('r23', 'remaja', 'sedang', 0),
  ('r24', 'remaja', 'sedang', 1),
  ('r25', 'remaja', 'sedang', 0),
  ('r26', 'remaja', 'sedang', 0),
  ('r27', 'remaja', 'sulit', 2),
  ('r28', 'remaja', 'sulit', 3),
  ('r29', 'remaja', 'sulit', 0),
  ('r30', 'remaja', 'sulit', 1),
  ('r31', 'remaja', 'sulit', 1),
  ('r32', 'remaja', 'sulit', 0),
  ('r33', 'remaja', 'sulit', 1),
  ('o17', 'orangTua', 'mudah', 1),
  ('o18', 'orangTua', 'mudah', 0),
  ('o19', 'orangTua', 'mudah', 2),
  ('o20', 'orangTua', 'mudah', 1),
  ('o21', 'orangTua', 'mudah', 1),
  ('o22', 'orangTua', 'sedang', 1),
  ('o23', 'orangTua', 'sedang', 1),
  ('o24', 'orangTua', 'sedang', 0),
  ('o25', 'orangTua', 'sedang', 1),
  ('o26', 'orangTua', 'sedang', 1),
  ('o27', 'orangTua', 'sedang', 2),
  ('o28', 'orangTua', 'sulit', 1),
  ('o29', 'orangTua', 'sulit', 0),
  ('o30', 'orangTua', 'sulit', 1),
  ('o31', 'orangTua', 'sulit', 1),
  ('o32', 'orangTua', 'sulit', 1),
  ('o33', 'orangTua', 'sulit', 0);
