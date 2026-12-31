-- Uji hak akses database (RLS) — jalankan: npx supabase test db
-- Memastikan aturan SRS ditegakkan di server, bukan hanya di aplikasi.
begin;
create extension if not exists pgtap with schema extensions;
select plan(104);

-- id akun demo (lihat supabase/seed.sql)
\set rani   '''10000000-0000-4000-8000-000000000001'''
\set dina   '''10000000-0000-4000-8000-000000000004'''
\set irfan  '''10000000-0000-4000-8000-000000000011'''
\set sarah  '''10000000-0000-4000-8000-000000000014'''
\set candra '''10000000-0000-4000-8000-000000000016'''
\set admin  '''10000000-0000-4000-8000-000000000099'''

-- ------------------------------------------------------------ Orang tua (Rani)
set local role authenticated;
select set_config('request.jwt.claims', json_build_object('sub', :rani, 'role', 'authenticated')::text, true);

select is((select count(*)::int from public.children), 2, 'orang tua hanya melihat 2 anaknya sendiri');
select is((select count(*)::int from public.consult_threads), 2, 'orang tua melihat 2 percakapannya');
select lives_ok($$ insert into public.consult_messages (thread_id, sender_id, body)
                   values ('t_seed', '10000000-0000-4000-8000-000000000001', 'Baik dok, terima kasih') $$,
                'orang tua pemilik percakapan boleh bertanya');
select throws_ok($$ insert into public.measurements (child_id, measured_on, weight_kg, height_cm) values ('c_rafa', current_date, 9.8, 78) $$,
                 '42501', null, 'orang tua tidak bisa mencatat pengukuran anak orang lain');
select throws_ok($$ insert into public.measurements (child_id, measured_on, weight_kg, height_cm) values ('c_abiyu', current_date + 3, 6.8, 63) $$,
                 '23514', null, 'tanggal ukur di masa depan ditolak (ER-6.2)');
select throws_ok($$ insert into public.consult_threads (parent_id, doctor_id) values ('10000000-0000-4000-8000-000000000001', '10000000-0000-4000-8000-000000000016') $$,
                 '42501', null, 'tidak bisa konsultasi ke nakes yang STR-nya belum diverifikasi');
select throws_ok($$ update public.profiles set role = 'admin' where id = '10000000-0000-4000-8000-000000000001' $$,
                 '42501', null, 'orang tua tidak bisa menjadikan dirinya admin');
update public.profiles set verified = true where id = '10000000-0000-4000-8000-000000000016';

-- ------------------------------------------------------------ Remaja (Dina)
select set_config('request.jwt.claims', json_build_object('sub', :dina, 'role', 'authenticated')::text, true);
select is((select count(*)::int from public.children), 0, 'remaja tidak melihat data baduta');
select throws_ok($$ insert into public.consult_messages (thread_id, sender_id, body) values ('t_seed', '10000000-0000-4000-8000-000000000004', 'Jawaban') $$,
                 '42501', null, 'TC-03: remaja ditolak memberi jawaban medis');
select throws_ok($$ insert into public.quiz_scores (user_id, display_name, points) values ('10000000-0000-4000-8000-000000000004', 'Dina Ayu', 700) $$,
                 '42501', null, 'v0.6: skor kuis tidak bisa ditulis aplikasi (hanya server)');

-- ------------------------------------------------------------ Dokter lain (Irfan) dan nakes belum terverifikasi (Candra)
select set_config('request.jwt.claims', json_build_object('sub', :irfan, 'role', 'authenticated')::text, true);
select throws_ok($$ insert into public.consult_messages (thread_id, sender_id, body) values ('t_seed', '10000000-0000-4000-8000-000000000011', 'Jawaban') $$,
                 '42501', null, 'TC-03: dokter yang tidak ditunjuk ditolak menjawab');

select set_config('request.jwt.claims', json_build_object('sub', :candra, 'role', 'authenticated')::text, true);
select is((select count(*)::int from public.children), 0, 'nakes belum terverifikasi tidak melihat dashboard baduta');

-- ------------------------------------------------------------ Dokter yang ditunjuk (Sarah)
select set_config('request.jwt.claims', json_build_object('sub', :sarah, 'role', 'authenticated')::text, true);
select is((select count(*)::int from public.children), 10, 'nakes terverifikasi melihat 10 baduta (dashboard)');
select lives_ok($$ insert into public.consult_messages (thread_id, sender_id, body) values ('t_seed', '10000000-0000-4000-8000-000000000014', 'Sama-sama, Bu') $$,
                'TC-03: nakes terverifikasi yang ditunjuk boleh menjawab');
select throws_ok($$ insert into public.measurements (child_id, measured_on, weight_kg, height_cm) values ('c_abiyu', current_date, 6.8, 63) $$,
                 '42501', null, 'nakes hanya membaca data pengukuran');
select throws_ok($$ insert into public.quiz_scores (user_id, display_name, points) values ('10000000-0000-4000-8000-000000000014', 'dr. Sarah', 100) $$,
                 '42501', null, 'nakes tidak ikut kuis');

-- ------------------------------------------------------------ Admin
select set_config('request.jwt.claims', json_build_object('sub', :admin, 'role', 'authenticated')::text, true);
select is((select verified from public.profiles where id = :candra), false, 'update verifikasi oleh orang tua tidak berpengaruh');
update public.profiles set verified = true where id = '10000000-0000-4000-8000-000000000016';
select is((select verified from public.profiles where id = :candra), true, 'admin dapat memverifikasi STR');

-- ------------------------------------------------------------ Video edukasi (v0.4)
select set_config('request.jwt.claims', json_build_object('sub', :sarah, 'role', 'authenticated')::text, true);
select lives_ok($$ insert into public.edu_videos (id, title, audience, storage_path, duration_seconds, size_bytes)
                   values ('v_uji', 'MPASI hati ayam', '{parent,teen}', '10000000-0000-4000-8000-000000000014/v_uji.mp4', 45, 1000) $$,
                'nakes terverifikasi boleh mengunggah video edukasi');
select throws_ok($$ insert into public.edu_videos (id, title, storage_path, duration_seconds, size_bytes)
                   values ('v_lain', 'Folder nakes lain', '10000000-0000-4000-8000-000000000011/v_lain.mp4', 45, 1000) $$,
                 '42501', null, 'nakes tidak bisa menyimpan video di folder nakes lain');
select throws_ok($$ insert into public.edu_videos (id, title, storage_path, duration_seconds, size_bytes)
                   values ('v_panjang', 'Video panjang', '10000000-0000-4000-8000-000000000014/v_panjang.mp4', 600, 1000) $$,
                 '23514', null, 'video lebih dari 3 menit ditolak');

select set_config('request.jwt.claims', json_build_object('sub', :dina, 'role', 'authenticated')::text, true);
select is((select count(*)::int from public.edu_videos where id = 'v_uji'), 1, 'remaja dapat menonton video nakes');
select throws_ok($$ insert into public.edu_videos (id, title, storage_path, duration_seconds, size_bytes)
                   values ('v_dina', 'Video remaja', '10000000-0000-4000-8000-000000000004/v_dina.mp4', 30, 1000) $$,
                 '42501', null, 'remaja tidak bisa mengunggah video');
delete from public.edu_videos where id = 'v_uji';
select is((select count(*)::int from public.edu_videos where id = 'v_uji'), 1, 'remaja tidak bisa menghapus video nakes');

-- ------------------------------------------------------------ Kuis live (v0.6, PRD F5)
create temp table qroom (id uuid);
grant all on qroom to authenticated;
select set_config('request.jwt.claims', json_build_object('sub', :dina, 'role', 'authenticated')::text, true);
insert into qroom select public.quiz_create_room(2, 'mudah', 'campuran', 5, 10, 'remaja');
select is((select count(*)::int from public.quiz_room_players), 1, 'host otomatis menjadi pemain pertama');
select throws_ok($$ select public.quiz_start((select id from qroom), array['u1','u2','u3','u4','u5']) $$,
                 'P0001', null, 'kuis tidak bisa dimulai sebelum ruang penuh');
select throws_ok($$ select count(*) from public.quiz_questions $$, '42501', null, 'kunci jawaban tidak bisa dibaca aplikasi');

reset role;
select code as qcode from public.quiz_rooms where id = (select id from qroom) \gset
set local role authenticated;
select set_config('request.jwt.claims', json_build_object('sub', :sarah, 'role', 'authenticated')::text, true);
select throws_ok(format($$ select public.quiz_join_room(%L, 'umum') $$, :'qcode'), '42501', null, 'nakes tidak bisa ikut kuis');
select is((select count(*)::int from public.quiz_rooms), 0, 'bukan anggota tidak melihat ruang');

select set_config('request.jwt.claims', json_build_object('sub', :rani, 'role', 'authenticated')::text, true);
select lives_ok(format($$ select public.quiz_join_room(%L, 'orangTua') $$, :'qcode'), 'orang tua bergabung dengan kode');

select set_config('request.jwt.claims', json_build_object('sub', :dina, 'role', 'authenticated')::text, true);
select throws_ok($$ select public.quiz_start((select id from qroom), array['u1','u2','u3','u4','zz']) $$,
                 'P0001', null, 'daftar soal palsu ditolak');
select lives_ok($$ select public.quiz_start((select id from qroom), array['u1','u2','u3','u4','u5']) $$, 'host memulai saat ruang penuh');
select lives_ok($$ select public.quiz_answer((select id from qroom), 0, 1) $$, 'host menjawab soal 1 (benar)');
select throws_ok($$ insert into public.quiz_answers (room_id, user_id, question_index, choice, elapsed_ms, correct, points)
                   values ((select id from qroom), '10000000-0000-4000-8000-000000000004', 1, 0, 0, true, 1000) $$,
                 '42501', null, 'jawaban tidak bisa ditulis langsung (hanya lewat RPC)');

select set_config('request.jwt.claims', json_build_object('sub', :rani, 'role', 'authenticated')::text, true);
select is((select count(*)::int from public.quiz_answers), 0, 'jawaban pemain lain tidak terlihat');
select lives_ok($$ select public.quiz_answer((select id from qroom), 0, 2) $$, 'pemain menjawab soal 1 (salah)');
select is((select status from public.quiz_rooms), 'reveal', 'semua menjawab → pembahasan');
select ok((select score > 500 from public.quiz_room_players where user_id = :dina), 'jawaban benar mendapat poin dari server');
select is((select score from public.quiz_room_players where user_id = :rani), 0, 'jawaban salah 0 poin');

-- ------------------------------------------------------------ Dokumen STR & push token (v0.6, PRD F2/F8)
select throws_ok($$ update public.profiles set str_document_path = 'orang-lain/str.pdf' where id = '10000000-0000-4000-8000-000000000001' $$,
                 '23514', null, 'jalur dokumen STR harus di folder sendiri');
select lives_ok($$ select public.register_push_token('token-uji-rani', 'web') $$, 'pengguna mendaftarkan token push');
select set_config('request.jwt.claims', json_build_object('sub', :dina, 'role', 'authenticated')::text, true);
select is((select count(*)::int from public.push_tokens), 0, 'token push pengguna lain tidak terlihat');
select throws_ok($$ select public.ai_take_quota('10000000-0000-4000-8000-000000000004', 'chat', 99) $$,
                 '42501', null, 'kuota AI hanya bisa diubah server');

-- ------------------------------------------------------------ Fitur nakes v0.7 (desain Tenakes)
select set_config('request.jwt.claims', json_build_object('sub', :sarah, 'role', 'authenticated')::text, true);
select lives_ok($$ insert into public.appointments (id, child_id, doctor_id, scheduled_at, kind, location)
                   values ('ap_uji', 'c_alya', '10000000-0000-4000-8000-000000000014', date_trunc('hour', now()) + interval '3 days 1 hour', 'video', 'Konsultasi daring') $$,
                'nakes menjadwalkan konsultasi video');
select throws_ok($$ insert into public.appointments (id, child_id, doctor_id, scheduled_at, kind)
                    values ('ap_bentrok', 'c_abiyu', '10000000-0000-4000-8000-000000000014', date_trunc('hour', now()) + interval '3 days 1 hour 15 minutes', 'telepon') $$,
                 '23514', null, 'jadwal bentrok < 30 menit ditolak');
select lives_ok($$ insert into public.child_recommendations (child_id, doctor_id, body) values ('c_alya', '10000000-0000-4000-8000-000000000014', 'Tambah sayur hijau.') $$,
                'nakes menulis rekomendasi gizi');

select set_config('request.jwt.claims', json_build_object('sub', :irfan, 'role', 'authenticated')::text, true);
update public.appointments set status = 'dibatalkan' where id = 'ap_uji';
select set_config('request.jwt.claims', json_build_object('sub', :sarah, 'role', 'authenticated')::text, true);
select is((select status from public.appointments where id = 'ap_uji'), 'terjadwal', 'nakes lain tidak bisa membatalkan jadwal');
update public.appointments set status = 'dibatalkan' where id = 'ap_uji';
select is((select status from public.appointments where id = 'ap_uji'), 'dibatalkan', 'pembuat jadwal membatalkan');
select throws_ok($$ update public.appointments set status = 'selesai' where id = 'ap_uji' $$,
                 '23514', null, 'jadwal yang dibatalkan tidak bisa diubah lagi');

select set_config('request.jwt.claims', json_build_object('sub', :rani, 'role', 'authenticated')::text, true);
select is((select count(*)::int from public.child_recommendations where child_id = 'c_abiyu'), 1, 'orang tua melihat rekomendasi anaknya');
select is((select count(*)::int from public.child_recommendations where child_id = 'c_rafa'), 0, 'orang tua tidak melihat rekomendasi anak lain');
select throws_ok($$ insert into public.child_recommendations (child_id, doctor_id, body) values ('c_abiyu', '10000000-0000-4000-8000-000000000001', 'x') $$,
                 '42501', null, 'orang tua tidak bisa menulis rekomendasi');

select set_config('request.jwt.claims', json_build_object('sub', '10000000-0000-4000-8000-000000000017', 'role', 'authenticated')::text, true);
select throws_ok($$ update public.profiles set str_review_note = 'sudah oke' where id = '10000000-0000-4000-8000-000000000017' $$,
                 '42501', null, 'nakes tidak bisa mengisi catatan perbaikan sendiri');
select lives_ok($$ update public.profiles set str_review_note = null where id = '10000000-0000-4000-8000-000000000017' $$,
                'nakes mengosongkan catatan perbaikan saat unggah ulang');

select set_config('request.jwt.claims', json_build_object('sub', '10000000-0000-4000-8000-000000000015', 'role', 'authenticated')::text, true);
select lives_ok($$ insert into public.consult_threads (parent_id, doctor_id) values ('10000000-0000-4000-8000-000000000002', '10000000-0000-4000-8000-000000000015') $$,
                'nakes terverifikasi membuka percakapan dengan orang tua');
select set_config('request.jwt.claims', json_build_object('sub', :dina, 'role', 'authenticated')::text, true);
select throws_ok($$ insert into public.consult_threads (parent_id, doctor_id) values ('10000000-0000-4000-8000-000000000002', '10000000-0000-4000-8000-000000000004') $$,
                 '42501', null, 'remaja tidak bisa membuka percakapan sebagai nakes');

-- ------------------------------------------------------------ Foto profil & anak (v0.8)
select set_config('request.jwt.claims', json_build_object('sub', :rani, 'role', 'authenticated')::text, true);
select lives_ok($$ update public.profiles set avatar_path = 'u/10000000-0000-4000-8000-000000000001/a.jpg' where id = '10000000-0000-4000-8000-000000000001' $$,
                'orang tua memasang foto profil di foldernya sendiri');
select throws_ok($$ update public.profiles set avatar_path = 'u/10000000-0000-4000-8000-000000000014/a.jpg' where id = '10000000-0000-4000-8000-000000000001' $$,
                 '23514', null, 'jalur foto profil harus di folder pemilik');
select lives_ok($$ update public.children set photo_path = 'c/c_abiyu/a.jpg' where id = 'c_abiyu' $$, 'orang tua memasang foto anaknya');
select throws_ok($$ update public.children set photo_path = 'c/c_alya/a.jpg' where id = 'c_abiyu' $$,
                 '23514', null, 'jalur foto anak harus di folder anak tersebut');
select lives_ok($$ insert into storage.objects (bucket_id, name) values ('avatars', 'u/10000000-0000-4000-8000-000000000001/a.jpg') $$,
                'orang tua mengunggah foto profil sendiri');
select lives_ok($$ insert into storage.objects (bucket_id, name) values ('avatars', 'c/c_abiyu/a.jpg') $$,
                'orang tua mengunggah foto anaknya');
select throws_ok($$ insert into storage.objects (bucket_id, name) values ('avatars', 'u/10000000-0000-4000-8000-000000000014/x.jpg') $$,
                 '42501', null, 'tidak bisa mengunggah ke folder foto pengguna lain');
select throws_ok($$ insert into storage.objects (bucket_id, name) values ('avatars', 'c/c_rafa/x.jpg') $$,
                 '42501', null, 'tidak bisa mengunggah foto anak orang lain');

select set_config('request.jwt.claims', json_build_object('sub', :sarah, 'role', 'authenticated')::text, true);
select lives_ok($$ insert into storage.objects (bucket_id, name) values ('avatars', 'u/10000000-0000-4000-8000-000000000014/s.jpg') $$,
                'nakes mengunggah foto profil sendiri');
select is((select count(*)::int from storage.objects where bucket_id = 'avatars' and name = 'c/c_abiyu/a.jpg'), 1,
          'nakes terverifikasi melihat foto anak binaan');

select set_config('request.jwt.claims', json_build_object('sub', '10000000-0000-4000-8000-000000000002', 'role', 'authenticated')::text, true);
select is((select count(*)::int from storage.objects where bucket_id = 'avatars' and name like 'c/%'), 0,
          'orang tua lain tidak melihat foto anak orang lain');
select is((select count(*)::int from storage.objects where bucket_id = 'avatars' and name like 'u/10000000-0000-4000-8000-000000000014/%'), 1,
          'orang tua melihat foto nakes terverifikasi (daftar Konsultasi)');
select is((select count(*)::int from storage.objects where bucket_id = 'avatars' and name like 'u/10000000-0000-4000-8000-000000000001/%'), 0,
          'orang tua tidak melihat foto profil orang tua lain');

select set_config('request.jwt.claims', json_build_object('sub', :sarah, 'role', 'authenticated')::text, true);
select is((select count(*)::int from storage.objects where bucket_id = 'avatars' and name like 'u/10000000-0000-4000-8000-000000000001/%'), 1,
          'nakes melihat foto profil orang tua');

-- ------------------------------------------------------------ Persetujuan & komentar Reels (v0.9)
select set_config('request.jwt.claims', json_build_object('sub', :rani, 'role', 'authenticated')::text, true);
select lives_ok($$ update public.profiles set consent_version = '2026-12-31', consent_at = now() where id = '10000000-0000-4000-8000-000000000001' $$,
                'pengguna mencatat persetujuan privasinya');
select lives_ok($$ insert into public.reel_comments (reel_id, body) values ('r_mpasi', '  Terima kasih infonya  ') $$,
                'orang tua menulis komentar reels');
select is((select author_name || '|' || body from public.reel_comments where reel_id = 'r_mpasi'), 'Rani Lestari|Terima kasih infonya',
          'nama penulis diisi server dan isi dirapikan');
select throws_ok($$ insert into public.reel_comments (reel_id, body) values ('r_mpasi', '   ') $$,
                 '23514', null, 'komentar kosong ditolak');
insert into public.reel_comments (reel_id, user_id, author_name, body) values ('r_mpasi', '10000000-0000-4000-8000-000000000002', 'Fitri', 'palsu');
select is((select user_id::text || '|' || author_name from public.reel_comments where body = 'palsu'),
          '10000000-0000-4000-8000-000000000001|Rani Lestari', 'menulis atas nama orang lain dipaksa menjadi akun sendiri');
select is((select likes::int || '/' || comments::int from public.reel_stats() where reel_id = 'r_mpasi'), '0/2', 'statistik reels dihitung server');

select set_config('request.jwt.claims', json_build_object('sub', '10000000-0000-4000-8000-000000000002', 'role', 'authenticated')::text, true);
select lives_ok($$ insert into public.reel_likes (reel_id) values ('r_mpasi') $$, 'orang tua lain menyukai reel');
select is((select count(*)::int from public.reel_comments where reel_id = 'r_mpasi'), 2, 'komentar terlihat pengguna lain');
select is((select count(*)::int from public.reel_likes where reel_id = 'r_mpasi'), 1, 'suka orang lain tidak terlihat, hanya miliknya');
select is((select likes::int from public.reel_stats() where reel_id = 'r_mpasi'), 1, 'jumlah suka total tetap terhitung');
delete from public.reel_comments where reel_id = 'r_mpasi';
select is((select count(*)::int from public.reel_comments where reel_id = 'r_mpasi'), 2, 'orang tua lain tidak bisa menghapus komentar orang');

select set_config('request.jwt.claims', json_build_object('sub', '10000000-0000-4000-8000-000000000017', 'role', 'authenticated')::text, true);
select throws_ok($$ insert into public.reel_comments (reel_id, body) values ('r_mpasi', 'halo') $$,
                 '42501', null, 'nakes belum terverifikasi tidak bisa berkomentar');

select set_config('request.jwt.claims', json_build_object('sub', :sarah, 'role', 'authenticated')::text, true);
delete from public.reel_comments where reel_id = 'r_mpasi';
select is((select count(*)::int from public.reel_comments where reel_id = 'r_mpasi'), 0, 'nakes terverifikasi memoderasi komentar');

-- ------------------------------------------------------------ v0.9.3: chat, laporan, posyandu
reset role;
insert into public.reel_comments (id, reel_id, user_id, body) values ('30000000-0000-4000-8000-000000000001', 'r_ukur', :rani, 'x');
update public.reel_comments set user_id = :rani, author_name = 'Rani' where id = '30000000-0000-4000-8000-000000000001';
insert into public.consult_messages (id, thread_id, sender_id, body) values ('uji_m1', 't_seed', :rani, 'Pesan uji');
update public.consult_threads set parent_read_at = '2020-01-01', doctor_read_at = '2020-01-01' where id = 't_seed';
set local role authenticated;

select set_config('request.jwt.claims', json_build_object('sub', :sarah, 'role', 'authenticated')::text, true);
select throws_ok($$ select public.delete_consult_message('uji_m1') $$, '42501', null, 'lawan bicara tidak bisa menghapus pesan orang');
select lives_ok($$ select public.mark_thread_read('t_seed') $$, 'nakes menandai percakapan terbaca');
select ok((select doctor_read_at > '2026-01-01' and parent_read_at = '2020-01-01' from public.consult_threads where id = 't_seed'), 'hanya tanda baca milik nakes yang berubah');
select lives_ok($$ insert into public.consult_messages (id, thread_id, sender_id, body, image_path)
                   values ('uji_m2', 't_seed', auth.uid(), 'Foto', 't_seed/' || auth.uid() || '/a.jpg') $$, 'foto di folder sendiri diterima');
select throws_ok($$ insert into public.consult_messages (thread_id, sender_id, body, image_path)
                    values ('t_seed', auth.uid(), 'Foto', 't_seed/10000000-0000-4000-8000-000000000001/a.jpg') $$, '23514', null, 'foto di folder orang lain ditolak');
select lives_ok($$ insert into storage.objects (bucket_id, name) values ('chat-photos', 't_seed/' || auth.uid() || '/a.jpg') $$, 'peserta mengunggah foto chat');

select set_config('request.jwt.claims', json_build_object('sub', :irfan, 'role', 'authenticated')::text, true);
select is((select count(*)::int from storage.objects where bucket_id = 'chat-photos'), 0, 'nakes di luar percakapan tidak melihat fotonya');
select throws_ok($$ insert into storage.objects (bucket_id, name) values ('chat-photos', 't_seed/' || auth.uid() || '/b.jpg') $$, '42501', null, 'bukan peserta tidak bisa mengunggah foto');
select public.mark_thread_read('t_seed');

select set_config('request.jwt.claims', json_build_object('sub', :rani, 'role', 'authenticated')::text, true);
select ok((select parent_read_at = '2020-01-01' from public.consult_threads where id = 't_seed'), 'orang luar tidak mengubah tanda baca');
select is((select count(*)::int from storage.objects where bucket_id = 'chat-photos'), 1, 'lawan bicara melihat fotonya');
select lives_ok($$ select public.delete_consult_message('uji_m1') $$, 'pengirim menghapus pesannya');
select is((select body from public.consult_messages where id = 'uji_m1'), 'Pesan ini telah dihapus', 'isi pesan yang dihapus hilang');
select throws_ok($$ insert into public.comment_reports (comment_id, reason) values ('30000000-0000-4000-8000-000000000001', 'spam') $$, '42501', null, 'tidak bisa melaporkan komentar sendiri');
select throws_ok($$ insert into public.posyandu values ('Posyandu Gelap', 'Kel. X') $$, '42501', null, 'orang tua tidak bisa menambah posyandu');

select set_config('request.jwt.claims', json_build_object('sub', :dina, 'role', 'authenticated')::text, true);
select lives_ok($$ insert into public.comment_reports (comment_id, reason) values ('30000000-0000-4000-8000-000000000001', 'salah') $$, 'remaja melaporkan komentar');
select set_config('request.jwt.claims', json_build_object('sub', :rani, 'role', 'authenticated')::text, true);
select is((select count(*)::int from public.comment_reports), 0, 'laporan orang lain tidak terlihat');

select set_config('request.jwt.claims', json_build_object('sub', :admin, 'role', 'authenticated')::text, true);
select is((select count(*)::int from public.comment_reports), 1, 'admin melihat laporan');
select lives_ok($$ insert into public.posyandu values ('Posyandu Anggrek', 'Kel. Bandung') $$, 'admin menambah posyandu');
select lives_ok($$ update public.profiles set verified = false, str_review_note = 'STR habis' where id = '10000000-0000-4000-8000-000000000011' $$, 'admin mencabut verifikasi nakes');

-- ------------------------------------------------------------ Pengguna anonim
reset role;
set local role anon;
select throws_ok($$ select count(*) from public.children $$, '42501', null, 'pengguna tanpa login tidak bisa membaca data');

-- ------------------------------------------------------------ Registrasi
reset role;
insert into auth.users (instance_id, id, aud, role, email, raw_user_meta_data)
values ('00000000-0000-0000-0000-000000000000', '20000000-0000-4000-8000-000000000001', 'authenticated', 'authenticated',
        'penyusup@demo.id', '{"name":"Penyusup","role":"admin"}');
select is(
  (select role::text || '/' || verified::text from public.profiles where email = 'penyusup@demo.id'), 'parent/false',
  'registrasi yang meminta peran admin tetap menjadi orang tua, tidak terverifikasi'
);

select * from finish();
rollback;
