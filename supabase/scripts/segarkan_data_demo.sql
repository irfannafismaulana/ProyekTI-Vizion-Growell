-- ============================================================================
-- Segarkan data demo Growell (dijalankan manual, BUKAN migrasi)
-- ============================================================================
-- Masalah: data contoh di seed.sql memakai tanggal relatif terhadap HARI SAAT
-- seed dijalankan. Beberapa minggu kemudian semua data terlihat "lampau":
-- ukuran terakhir > 30 hari, jadwal kontrol sudah lewat, dan anak contoh yang
-- tertua bisa melewati 24 bulan sehingga keluar dari cakupan pemantauan.
--
-- Skrip ini menggeser SEMUA tanggal milik akun demo (@demo.id) maju sebanyak
-- hari yang sudah berlalu sejak seed, sehingga datanya kembali seperti baru
-- dimasukkan hari ini. Akun pengguna sungguhan TIDAK disentuh.
--
-- Cara pakai: Supabase Dashboard -> SQL Editor -> tempel seluruh isi file -> Run.
-- Aman dijalankan berkali-kali: bila data sudah segar, tidak ada yang berubah.
--
-- Patokan: anak contoh "Abiyu" (c_abiyu) dibuat berumur 198 hari di seed.sql.
-- ============================================================================

do $$
declare
  hari integer;
  hari_ini date := public.today_wib();
  geser interval;
begin
  select (hari_ini - 198) - c.birth_date into hari
  from public.children c
  where c.id = 'c_abiyu';

  if hari is null then
    raise exception 'Anak demo c_abiyu tidak ditemukan. Jalankan seed.sql terlebih dahulu.';
  end if;
  if hari <= 0 then
    raise notice 'Data demo sudah segar, tidak ada yang diubah.';
    return;
  end if;
  geser := make_interval(days => hari);

  create temp table anak_demo on commit drop as
    select c.id
    from public.children c
    join public.profiles p on p.id = c.parent_id
    where p.email like '%@demo.id';

  create temp table utas_demo on commit drop as
    select t.id
    from public.consult_threads t
    join public.profiles p on p.id = t.parent_id
    where p.email like '%@demo.id';

  -- 1. Tanggal lahir dulu: pemicu validasi pengukuran membaca tanggal lahir terbaru.
  update public.children set birth_date = birth_date + hari
  where id in (select id from anak_demo);

  -- 2. Catatan bertanggal. least(...) menjaga catatan yang dibuat saat uji coba
  --    (tanggalnya sudah baru) agar tidak terdorong ke masa depan.
  update public.measurements set measured_on = least(measured_on + hari, hari_ini)
  where child_id in (select id from anak_demo);

  update public.food_entries set eaten_on = least(eaten_on + hari, hari_ini)
  where child_id in (select id from anak_demo);

  update public.consult_notes set created_at = least(created_at + geser, now())
  where child_id in (select id from anak_demo);

  update public.child_recommendations set created_at = least(created_at + geser, now())
  where child_id in (select id from anak_demo);

  update public.consult_messages set sent_at = least(sent_at + geser, now())
  where thread_id in (select id from utas_demo);

  -- 3. Jadwal kontrol boleh berada di masa depan: digeser apa adanya.
  update public.appointments set scheduled_at = scheduled_at + geser
  where child_id in (select id from anak_demo);

  raise notice 'Data demo digeser % hari ke depan (patokan: %).', hari, hari_ini;
end
$$;
