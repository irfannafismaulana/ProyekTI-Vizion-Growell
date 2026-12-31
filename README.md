# Growell

**Growell** adalah aplikasi pendamping tumbuh kembang **baduta (anak usia 0–24 bulan)** untuk mendukung pencegahan stunting. Aplikasi menghubungkan tiga kelompok pengguna, yaitu **orang tua**, **remaja**, dan **tenaga kesehatan (nakes)**, ditambah **admin** yang memverifikasi nakes.

Versi ini adalah **v0.9.3**:
- Tampilan mengikuti desain Figma.
- Dibuat dengan **Flutter** (web + Android).
- Data disimpan di **Supabase (PostgreSQL)**, baik di laptop sendiri lewat Docker maupun **online** (Supabase cloud).

Daftar fitur yang masih simulasi dan rencana menjadikannya live ada di **[docs/PRD.md](docs/PRD.md)**.

**Baru di v0.9.3** (menuntaskan fitur yang setengah jadi):
- **Mode offline untuk orang tua**: data terakhir tetap terbaca tanpa internet; hasil ukur dan catatan makan disimpan di HP lalu dikirim otomatis saat tersambung (pita kuning di bawah layar). Data tidak disimpan di HP tenaga kesehatan. Aplikasi tidak lagi mengeluarkan pengguna saat dibuka tanpa internet.
- **Ubah & hapus data anak**, **perbaiki & hapus pengukuran lama** (z-score dihitung ulang).
- **Chat**: kirim foto (bucket privat `chat-photos`), tanda belum dibaca, hapus pesan sendiri (tekan lama), selalu terbuka di pesan terbaru.
- **Notifikasi tenaga kesehatan** (ikon lonceng): sesi 24 jam ke depan dan pesan yang belum dibalas; push untuk jadwal, rekomendasi, dan STR yang perlu diperbaiki. Pengingat harian melewati jadwal yang dibatalkan.
- **Admin → Kelola**: cari pengguna, cabut verifikasi, tinjau laporan komentar, hapus video, kelola posyandu.
- **Reels**: laporkan komentar; gambar sampul video nakes dibuat otomatis.
- **Bank soal kuis 100 soal** (draf, perlu ditinjau nakes). Kebijakan Privasi diperbarui, jadi pengguna diminta menyetujui ulang sekali.
- Migrasi baru: `20261231000002_v093_chat_laporan_admin.sql`. Sudah diterapkan ke database online (31 Des 2026), termasuk fungsi `account`.

**Baru di v0.9.2** (notifikasi HP lewat Firebase):
- **Push notification tersambung** ke proyek Firebase tim: pesan konsultasi, catatan, jadwal, dan STR terverifikasi. Perlu `firebase_config.json` saat build (minta ke tim).
- **Notifikasi yang diketuk langsung membuka halamannya** (mis. percakapan), termasuk saat aplikasi sebelumnya tertutup.
- **Pengingat harian pukul 07.00 WIB** dijadwalkan di database online: [`supabase/scripts/pasang_pengingat_harian.sql`](supabase/scripts/pasang_pengingat_harian.sql).
- Tidak ada migrasi database baru.

**Baru di v0.9.1** (gabungan v0.9 + "rapikan untuk pameran" dari Irfan):
- **Login, Daftar, dan Lupa password** memakai tampilan v2 (kartu daun, token warna). Tombol akun demo dan rute `/demo/…` dihapus di semua mode: setiap peran masuk lewat email dan password.
- **Layar kuis dipecah** menjadi `lib/ui/quiz/` (beranda, ruang, main, hasil) dan memakai token warna.
- **APK**: opsi `-Lokal` (tanpa internet) dan `-Kecil` (HP 64-bit), serta kunci rilis bersama (lihat [docs/RILIS_APK.md](docs/RILIS_APK.md)). Bawaan tetap versi rilis; `-Demo` untuk build uji.
- **Penyegar data demo**: [`supabase/scripts/segarkan_data_demo.sql`](supabase/scripts/segarkan_data_demo.sql).
- Dokumen dirapikan ke `docs/`. Tidak ada migrasi database baru.

**Baru di v0.9** (siap rekam video demo):
- **Build standar = versi rilis.** Kode OTP contoh, petunjuk sandi, dan alamat database tidak lagi tampil. Untuk build uji internal: `demo.ps1 -Demo` / `build_apk.ps1 -Demo` (atau `--dart-define=GROWELL_DEMO=true`). Mode lokal tanpa database (uji otomatis) tetap menampilkan fitur demo.
- **Kebijakan Privasi, Syarat Penggunaan, dan Persetujuan** (mengacu UU No. 27/2022 PDP): wajib dicentang saat daftar (dokumen + pernyataan sesuai peran, mis. "orang tua/wali sah" untuk data anak); akun lama diminta menyetujui sekali saat masuk; bisa dibuka tanpa login (`/privacy`, `/terms`); tanggal persetujuan tampil di Pengaturan.
- **Hapus akun** dari Pengaturan (ketik HAPUS): akun, data anak, konsultasi, dan foto dihapus permanen lewat Edge Function `account`.
- **Panggilan suara/video sungguhan** lewat Jitsi Meet (menggantikan layar panggilan simulasi): undangan berisi tautan dikirim ke chat; nakes bisa memulai dari chat atau dari jadwal video call/telepon; orang tua bergabung dari kartu jadwal. Pembuat ruang masuk sekali dengan akun Google/GitHub/Facebook (aturan meet.jit.si).
- **Reels**: jumlah suka & komentar dihitung dari database (bukan angka contoh); komentar sungguhan (tulis, hapus milik sendiri, moderasi oleh nakes/admin); kartu edukasi bawaan tidak lagi berpura-pura diputar.
- **Data contoh dirapikan**: tidak ada lagi "Contoh"/"STR-CONTOH" atau pemain "Bot" di papan skor.
- **Akun demo di database online memakai kata sandi kuat** (bukan `demo123`); daftarnya di `supabase/.cloud-accounts.txt` (tidak ikut git). Lokal tetap `demo123`.
- Migrasi baru: `20261231000001_v09_persetujuan_komentar.sql`. Uji ujung-ke-ujung di `tool/e2e/` (lihat [Pengujian](#pengujian)).

**Baru di v0.8** (gabungan redesain v2 Irfan + fitur v0.7):
- **Satu tema untuk seluruh aplikasi**: teal `#1A7A72`, latar sage, font Plus Jakarta Sans, logo tunas baru (aturan di [docs/ATURAN_UI.md](docs/ATURAN_UI.md)). Layar tenaga kesehatan, kuis, konsultasi, resep, dan artikel ikut teal — tidak ada lagi warna biru lama.
- **Fitur v0.7 masuk ke UI v2**: UI nakes Tenakes (dashboard, jadwal kontrol/video/telepon, rekomendasi gizi, ekspor CSV/PDF, revisi STR) kini memakai token v2; kartu **Rekomendasi gizi** dan detail jadwal (jam, tempat) tampil di beranda orang tua.
- **Foto profil**: orang tua, remaja, dan nakes memasang foto sendiri; orang tua memasang **foto tiap anak**. Foto nakes tampil di Konsultasi, chat, dan rekomendasi; foto anak tampil di beranda dan dashboard nakes. Disimpan di bucket privat `avatars` (hanya pemilik, orang tua, dan nakes terverifikasi yang bisa melihat).
- **Beranda orang tua**: foto orang tua + sapaan ("Selamat pagi") + nama, lalu kartu anak dengan foto (ketuk untuk ganti foto / ganti anak).
- **Halaman Pengaturan** (tab Profil orang tua/remaja/admin, menu nakes, atau ketuk foto di kepala halaman): foto & data diri, data anak, **ganti kata sandi**, pengingat jadwal, privasi, tentang, keluar.
- Teks "simulasi", "contoh fiktif", dan label "Draf" dihapus dari tampilan. Halaman login tidak lagi punya tombol akun demo: semua peran masuk lewat email dan password.
- Migrasi baru: `20261210000001_foto_profil_v08.sql`.

**Baru di v0.7:**
- **Tampilan tenaga kesehatan baru** mengikuti desain Figma *GROWELL DASHBOARD TENAKES* (dari proyek `growell_frontend`): tab **Dashboard / Konsultasi / Pesan / Menu** — kini tersambung ke database sungguhan.
  - Dashboard: total anak, **Indikasi stunting**, **Perlu perhatian**, **Sesuai acuan**, belum diukur (dihitung dari z-score WHO), filter posyandu, cari anak/orang tua.
  - **Jadwal konsultasi video call / telepon** dan **jadwal kontrol**: pilih tanggal & jam, tidak boleh waktu lewat, jeda minimal 30 menit, ubah, batalkan, **selesaikan sesi dengan catatan**.
  - **Rekomendasi gizi** per anak — tampil di beranda orang tua.
  - Nakes bisa **memulai percakapan** dengan orang tua, **antrean panggilan**, **ekspor rekap CSV & PDF**.
  - Status STR **"Perlu perbaikan"**: admin bisa meminta nakes memperbaiki dokumen.
- **Pencatatan lewat foto & AI dihapus**: gizi (menu + porsi) dan tinggi/berat badan **diinput manual**. Asisten chat gizi tetap ada.

**Baru di v0.6** (fitur live, lihat PRD fase 1–4):
- **Kuis antar-perangkat sungguhan**: host membuat ruang 2/4 pemain, teman bergabung dengan kode dari HP/laptop lain. Soal, waktu, dan nilai diatur **server** (Supabase Realtime + fungsi database), sehingga skor tidak bisa dipalsukan. Mode **Latihan dengan bot** tetap ada.
- **AI lewat NanoGPT**: *Asisten Ahli Gizi* menjawab dengan model bahasa. Kunci API hanya ada di server (Edge Function `ai`), dengan kuota harian per pengguna. (Deteksi foto makanan dihapus di v0.7.)
- **Dokumen STR asli**: nakes mengunggah PDF/JPG STR saat daftar; admin membuka dokumen aslinya sebelum verifikasi.
- **Foto tersimpan** (v0.6; fitur foto dihapus di v0.7 — data diinput manual).
- **Push notification (Firebase)**: pesan konsultasi, catatan, jadwal kontrol, verifikasi STR, dan pengingat harian. Aktif setelah konfigurasi Firebase diisi.
- **Mode rilis** (v0.9: bawaan; `-Demo` / `GROWELL_DEMO=true` untuk build uji): tanpa kode OTP contoh dan fitur simulasi.
- **Build Android (APK)**.

**Baru di v0.5** (mengikuti desain di folder `update svg`):
- **Kuis multiplayer bertema biru**: pilih mode **2 pemain** (duel) atau **4 pemain** (battle), lobi dengan status "Siap", kartu skor tiap pemain saat bermain, dan layar **Hasil Pertandingan** (pemenang + peringkat).
- **Catat Pertumbuhan Anak** berupa dialog: tanggal, tinggi (40–120 cm), berat (1–30 kg), tombol Simpan aktif bila isian valid, lalu ringkasan "Data Berhasil Disimpan!" (status, perubahan dari pengukuran sebelumnya, *Ubah Data*, *Lihat Detail*).
- Perbaikan: layar error merah setelah menekan **Selesai/Kembali** di akhir kuis.

**Baru di v0.4:**
- Tombol **+** orang tua sekarang untuk **input manual**: makanan anak (pilih menu + porsi) atau tinggi & berat badan.
- Tenaga kesehatan bisa **mengunggah video edukasi singkat** (maks. 3 menit, 50 MB) yang tampil di tab **Reels** orang tua/remaja.
- **Tampilan kuis baru**: hitung mundur melingkar, jawaban berwarna, streak 🔥, papan skor beranimasi, podium, dan konfeti.
- Bisa dijalankan dengan **database online** (`demo.ps1 -Cloud`).

---

## Daftar isi
1. [Fitur utama](#fitur-utama)
2. [Teknologi](#teknologi)
3. [Prasyarat](#prasyarat)
4. [Cara menjalankan](#cara-menjalankan)
5. [Akun demo](#akun-demo)
6. [Alamat lokal](#alamat-lokal)
7. [Tampilan di layar besar](#tampilan-di-layar-besar)
8. [Pengujian](#pengujian)
9. [Struktur proyek](#struktur-proyek)
10. [Masalah umum](#masalah-umum)
11. [Pindah ke Supabase cloud](#pindah-ke-supabase-cloud)
12. [Belum termasuk](#belum-termasuk)

---

## Fitur utama

### Orang tua
- **Profil anak**: satu akun bisa mencatat beberapa anak.
- **Pemantauan pertumbuhan**:
  - Mencatat berat dan panjang/tinggi badan.
  - Menghitung z-score berdasarkan standar WHO dan menampilkan status Normal / Waspada / Kurang / Lebih.
  - Menampilkan grafik pertumbuhan dan riwayat pengukuran.
- **Tombol + (input manual)**:
  - *Makanan Anak*: pilih tanggal & waktu makan, ketuk menu (atau cari), atur porsi dalam gram; total kalori/protein/karbo/lemak langsung terhitung.
  - *Tinggi & Berat Badan*: isi hasil timbang & ukur, dengan pengukuran terakhir sebagai acuan.
- **Rekomendasi gizi dari nakes** tampil di beranda.
- **Catatan makan dan gizi**:
  - Mencatat makan pagi, siang, malam, dan selingan.
  - Merangkum asupan energi dan zat gizi per hari dan per minggu.
- **Resep MPASI** sesuai usia anak.
- **Reels edukasi**: video dari nakes (diputar sungguhan) dan konten bawaan, bisa disukai dan disimpan.
- **Konsultasi dengan nakes**:
  - Chat secara langsung (realtime).
  - Catatan konsultasi yang bisa diunduh sebagai PDF.
  - Jadwal kontrol.
- **Asisten Ahli Gizi (AI)**: tanya-jawab seputar gizi dan tumbuh kembang memakai model bahasa (NanoGPT), memakai usia & status anak. Bila AI tidak tersedia, kembali ke jawaban berbasis aturan.
- **Push notification**: balasan konsultasi, catatan, jadwal kontrol, pengingat kontrol besok & pengingat menimbang.

### Remaja
- Materi edukasi gizi dan pencegahan stunting, termasuk Reels video dari nakes.
- **Kuis antar-perangkat** 2/4 pemain dengan kode ruang, nilai dihitung server, lencana, dan papan peringkat mingguan.

### Tenaga kesehatan (nakes) — desain Tenakes
- **Dashboard**: rekap status baduta binaan (Indikasi stunting / Perlu perhatian / Sesuai acuan / Belum diukur), filter posyandu, prioritas pemantauan.
- **Data baduta**: cari anak/orang tua, filter status, detail anak, grafik WHO, laporan gizi 7 hari vs AKG, rekomendasi gizi.
- **Konsultasi**: jadwal video call/telepon — ubah, batalkan, selesaikan dengan catatan konsultasi.
- **Pesan**: chat realtime dengan orang tua (nakes juga bisa memulai percakapan).
- **Menu**: Data Baduta, Rekomendasi Gizi, Jadwal Kontrol, Video Edukasi (unggah video ke Reels), Antrian Panggilan, Ekspor Rekap (CSV/PDF), Keluar.
- Akun baru mengunggah dokumen STR dan harus diverifikasi admin sebelum bisa dipakai.

### Admin
- Memverifikasi pendaftaran nakes: membuka dokumen STR asli (tautan sementara 5 menit) lalu menekan **Verifikasi** atau **Minta perbaikan** (dengan catatan).

### Umum
- Daftar akun dan masuk.
- Lupa password dengan kode OTP lewat email.
- Hak akses per peran dijaga langsung di database (Row Level Security).

---

## Teknologi

| Bagian | Teknologi |
| --- | --- |
| Aplikasi | Flutter 3.41 (Dart 3.11), target **web/Chrome** dan **Android** |
| State dan navigasi | Riverpod 3, go_router |
| Grafik, PDF, video | fl_chart, pdf, video_player |
| Backend | Supabase: PostgreSQL 17, Auth, Realtime, Storage (video, foto, STR), Edge Functions (Deno), Studio |
| AI | NanoGPT (API kompatibel OpenAI), model bawaan `deepseek/deepseek-v4-flash-latest` |
| Push notification | Firebase Cloud Messaging (HTTP v1) |
| Infrastruktur lokal | Supabase CLI 2.122 di atas Docker Desktop (WSL2 di Windows) |

---

## Prasyarat

| Perangkat lunak | Kegunaan | Unduh |
| --- | --- | --- |
| **Git** | Mengambil kode | https://git-scm.com |
| **Flutter SDK 3.41+** | Menjalankan aplikasi | https://docs.flutter.dev/get-started/install |
| **Google Chrome** | Tempat aplikasi tampil | https://www.google.com/chrome |
| **Node.js LTS (20+)** | Menjalankan Supabase CLI lewat `npx` | https://nodejs.org |
| **Docker Desktop** | Menjalankan database Supabase | https://www.docker.com/products/docker-desktop |

Catatan:
- **Windows:** saat memasang Docker Desktop, pilih **WSL 2 backend**. Bila diminta, jalankan `wsl --install` di PowerShell sebagai Administrator, lalu restart.
- **Docker dan Node.js tidak wajib** bila hanya ingin melihat tampilan (lihat [Mode cepat](#mode-a--mode-cepat-tanpa-database)).

Cek instalasi:
```bash
flutter doctor        # baris "Chrome" harus bercentang
node --version
docker info           # harus berjalan tanpa error (Docker Desktop sudah dibuka)
```

---

## Cara menjalankan

**Cara tercepat untuk mencoba (pilih salah satu):**

| Cara | Yang dibutuhkan | Data |
| --- | --- | --- |
| **HP Android**: pasang APK `Growell-v0.9.3.apk` (minta ke tim) | HP Android, internet | Database online bersama |
| **Laptop, Mode A**: `flutter run -d chrome` | Git + Flutter + Chrome | Data contoh di memori (hilang saat dimuat ulang) |
| **Laptop, Mode C**: database online | Git + Flutter + Chrome + file `supabase_cloud.json` (minta ke tim, tidak ada di GitHub) | Database online bersama |
| **Laptop, Mode B**: database di laptop sendiri | + Docker Desktop + Node.js | Database lokal (paling lengkap untuk uji) |

### 1. Ambil kode dan pasang dependensi
```bash
git clone https://github.com/irfannafismaulana/ProyekTI-Vizion-Growell.git
cd ProyekTI-Vizion-Growell
flutter pub get
```

### Mode A — Mode cepat (tanpa database)

Pilih mode ini untuk mencoba tampilan saja. Data contoh disimpan di memori dan **hilang saat halaman dimuat ulang**.
```bash
flutter run -d chrome
```

### Mode B — Dengan database Supabase lokal (disarankan untuk demo)

Data tersimpan permanen, chat antar-akun berjalan realtime, dan email OTP bisa dicoba.

**Windows (sekali jalan):**
```powershell
# Buka Docker Desktop terlebih dahulu dan tunggu sampai statusnya "running"
powershell -ExecutionPolicy Bypass -File demo.ps1          # pakai data yang sudah ada
powershell -ExecutionPolicy Bypass -File demo.ps1 -Reset   # kembalikan ke data contoh awal
```

**Manual (Windows, macOS, Linux):**
```bash
npx supabase@2.122.1 start   # pertama kali: mengunduh image Docker ±2–3 GB, butuh beberapa menit
flutter run -d chrome --web-port 8093 --dart-define-from-file=supabase_local.json
```

Aplikasi terbuka di Chrome pada **http://localhost:8093**. Masuk dengan salah satu [akun demo](#akun-demo) lewat formulir login.

Perintah lain:
```bash
npx supabase@2.122.1 db reset   # hapus semua data, buat ulang skema + data contoh
npx supabase@2.122.1 stop       # matikan database (data tetap tersimpan)
# Versi CLI dikunci 2.122.1: `npx supabase` tanpa versi kini mengunduh 3.x yang belum diuji.
```

> Port 8093 wajib dipakai pada Mode B karena alamat ini terdaftar di konfigurasi Auth (`supabase/config.toml`).

Bila memperbarui dari versi lama, `demo.ps1` otomatis menerapkan migrasi baru (`npx supabase migration up --local`) tanpa menghapus data.

### Mode C — Dengan database Supabase online (tanpa Docker)

Semua anggota tim memakai **database yang sama** lewat internet; cukup Flutter + Chrome.

1. Minta isi file `supabase_cloud.json` ke tim (URL + *publishable key* proyek Supabase; format di `supabase_cloud.example.json`), simpan di folder proyek. File ini sengaja tidak ada di GitHub.
2. Jalankan:
   ```powershell
   powershell -ExecutionPolicy Bypass -File demo.ps1 -Cloud
   # atau manual:
   flutter run -d chrome --web-port 8093 --dart-define-from-file=supabase_cloud.json
   ```

Halaman login menampilkan alamat database yang sedang dipakai (`…supabase.co` berarti online).

Proyek online GroWell: `growell` (ref `zreumtxexbpufxdfdmpw`, region Singapura), sudah berisi skema, bucket video, dan data contoh yang sama dengan lokal (akun demo, password `demo123`).

Perbedaan dengan lokal:
- **Proyek dijeda** bila 7 hari tidak dipakai. Buka https://supabase.com/dashboard → proyek `growell` → **Restore project** (± 2–5 menit) sebelum demo. Proyek gratis yang dijeda > 90 hari tidak bisa dipulihkan dari dashboard.
- **Lupa password** online butuh SMTP sendiri (PRD F1): paket gratis tanpa SMTP hanya mengirim email ke anggota tim.
- Database online sudah memakai skema **v0.8** (kuis live, AI, STR, jadwal & rekomendasi nakes, foto profil). Migrasi baru berikutnya perlu dikirim dulu — lihat [Pindah ke Supabase cloud](#pindah-ke-supabase-cloud).
- Tanggal data contoh mengikuti hari saat data dimasukkan (3 Nov 2026), jadi lama-lama terlihat "lampau".

### Mode rilis & mode demo
Sejak v0.9 **semua build standar adalah versi rilis**: kode OTP contoh, petunjuk sandi, dan petunjuk khusus demo disembunyikan. Untuk build uji internal tambahkan `-Demo` pada `demo.ps1`/`build_apk.ps1` (atau `--dart-define=GROWELL_DEMO=true`). Mode A (tanpa database) selalu menampilkan petunjuk demo. Tombol akun demo dan rute `/demo/…` sudah dihapus di v0.9.1 pada semua mode. Database produksi dibuat **tanpa** `--include-seed`.

### AI (NanoGPT) — opsional
1. Salin `supabase/functions/.env.example` menjadi `supabase/functions/.env` lalu isi `NANOGPT_API_KEY` (dari https://nano-gpt.com/api). File ini diabaikan git.
2. Lokal: jalankan ulang `demo.ps1` (Supabase lokal membaca `.env` saat dinyalakan; bila sudah berjalan, `npx supabase@2.122.1 stop` lalu jalankan lagi).
3. Cloud: `npx supabase@2.122.1 secrets set --env-file supabase/functions/.env` lalu `npx supabase@2.122.1 functions deploy`.

Tanpa kunci, asisten tetap berjalan dengan jawaban berbasis aturan dan menampilkan pemberitahuan.

### Push notification (Firebase) — opsional
1. Buat proyek di https://console.firebase.google.com (gratis) → tambahkan aplikasi **Web** dan **Android** (package `id.growell.growell`).
2. Project settings → Cloud Messaging → **Web Push certificates** → buat *key pair* (VAPID).
3. Salin `firebase_config.example.json` menjadi `firebase_config.json` dan isi nilainya (apiKey, projectId, senderId, appId web/android, VAPID). File ini diabaikan git; `demo.ps1` memakainya otomatis.
4. Project settings → Service accounts → **Generate new private key** → isi JSON itu (satu baris) ke `FIREBASE_SERVICE_ACCOUNT` di `supabase/functions/.env`. **Jangan di-commit.**
5. Kirim kedua kunci ke cloud: `npx supabase@2.122.1 secrets set --env-file supabase/functions/.env`.
6. Pengingat harian (cloud): isi `CRON_SECRET` (string acak) di `.env` sebelum langkah 5, lalu jalankan [`supabase/scripts/pasang_pengingat_harian.sql`](supabase/scripts/pasang_pengingat_harian.sql) di SQL Editor setelah mengganti `ISI_CRON_SECRET`. Jadwal: setiap hari 07.00 WIB; kata sandinya disimpan di Vault.

Semua langkah ini **sudah dilakukan** untuk proyek online `growell`; anggota tim lain cukup meminta `firebase_config.json`.

### Build Android (APK)
Butuh Android SDK + JDK 17 (`flutter doctor` baris *Android toolchain* bercentang). Panduan lengkap: [docs/RILIS_APK.md](docs/RILIS_APK.md).
```powershell
powershell -ExecutionPolicy Bypass -File build_apk.ps1            # online, versi rilis -> dist\Growell-v<versi>.apk
powershell -ExecutionPolicy Bypass -File build_apk.ps1 -Lokal     # tanpa internet, data contoh di HP -> ...-lokal.apk
powershell -ExecutionPolicy Bypass -File build_apk.ps1 -Demo      # online, build uji internal -> ...-demo.apk
# tambahkan -Kecil untuk APK khusus HP 64-bit (sekitar sepertiga ukuran)
```
Nama aplikasi di HP: **Growell**, ikon dari logo Growell (`assets/icon/`). Untuk mengganti ikon: ubah `assets/logo_icon.png`, lalu `dart run tool/make_icon.dart` dan `dart run flutter_launcher_icons`.
APK online memakai database **online** (HP tidak bisa menjangkau `127.0.0.1` laptop); `firebase_config.json` otomatis ikut bila ada. Tanda tangan memakai `android/key.properties` bila ada, selain itu kunci *debug*.

### Persiapan pameran / demo
1. Segarkan data demo online: Supabase Dashboard → SQL Editor → jalankan [`supabase/scripts/segarkan_data_demo.sql`](supabase/scripts/segarkan_data_demo.sql). Tanggal semua data akun `@demo.id` digeser ke hari ini; akun lain tidak disentuh.
2. Buka dashboard Supabase H-2 (proyek gratis dijeda setelah 7 hari tidak dipakai).
3. Siapkan APK online dan APK `-Lokal` (cadangan tanpa internet) di HP berbeda.
4. Monitor booth: jalankan versi web dan atur skala dengan `?zoom=` (lihat [Tampilan di layar besar](#tampilan-di-layar-besar)).
5. Cetak tabel [Akun demo](#akun-demo) untuk penjaga booth, karena halaman login tidak menampilkan tombol akun demo. Untuk APK online pakai kata sandi dari `supabase/.cloud-accounts.txt` (bukan `demo123`).

---

## Akun demo

Password semua akun di **database lokal / Mode A**: **`demo123`**. Akun yang sama di **database online** memakai kata sandi kuat yang berbeda-beda (minta ke pengelola; tersimpan di `supabase/.cloud-accounts.txt`, tidak ikut git).

| Peran | Email | Isi data |
| --- | --- | --- |
| Orang tua | `rani@demo.id` | Abiyu (6 bln, risiko stunting) & Alya (9 bln, normal), catatan makan, 2 percakapan, catatan konsultasi, jadwal kontrol |
| Orang tua | `fitri@demo.id` | Rafa, Kenzo, Citra, Sekar |
| Orang tua | `wulan@demo.id` | Nadia, Bayu, Dimas, **Gilang (contoh obesitas)** |
| Remaja | `dina@demo.id` | Skor kuis minggu ini |
| Nakes | `sarah@demo.id` | Dokter Abiyu (chat, catatan, jadwal) |
| Nakes | `irfan@demo.id` | Chat dengan Rani |
| Nakes | `siti@demo.id`, `budi@demo.id`, `rina@demo.id` | Sudah terverifikasi, belum ada percakapan |
| Nakes (belum terverifikasi) | `candra@demo.id` | Menunggu verifikasi STR |
| Nakes (perlu perbaikan STR) | `dewi@demo.id` | Dokumen STR diminta diperbaiki admin |
| Admin | `admin@demo.id` | Verifikasi STR nakes |

Cara masuk:
- Isi email dan password di halaman login. Tidak ada tombol atau tautan pintas: setiap peran harus login.
- Untuk mencoba chat realtime, buka dua jendela Chrome: satu masuk sebagai `rani@demo.id`, satu lagi sebagai `sarah@demo.id`.

Mencoba fitur akun:
- **Akun baru** bisa dibuat lewat halaman *Daftar*. Di lokal tidak perlu konfirmasi email.
- **Lupa password**: kode OTP dikirim ke kotak masuk lokal Mailpit (http://127.0.0.1:54324). Pada Mode A, kodenya `123456`.

Tanggal pada data contoh menyesuaikan tanggal hari ini (WIB), jadi grafik dan jadwal selalu terlihat baru.

---

## Alamat lokal

Alamat berikut hanya berlaku pada Mode B.

| Layanan | Alamat | Kegunaan |
| --- | --- | --- |
| Aplikasi | http://localhost:8093 | Demo |
| Supabase Studio | http://127.0.0.1:54323 | Melihat/mengedit tabel, SQL editor, daftar pengguna |
| Mailpit | http://127.0.0.1:54324 | Kotak masuk email lokal (kode OTP) |
| API | http://127.0.0.1:54321 | Dipakai aplikasi |
| Edge Functions | http://127.0.0.1:54321/functions/v1/ai, `/notify`, `/reminders` | AI & push (dipanggil aplikasi) |
| PostgreSQL | `postgresql://postgres:postgres@127.0.0.1:54322/postgres` | Koneksi langsung (DBeaver/pgAdmin) |

Kunci di `supabase_local.json` adalah kunci demo bawaan Supabase CLI untuk lokal, **bukan rahasia**.

---

## Tampilan di layar besar

Aplikasi didesain untuk layar HP (lebar 440 px).
- **Monitor vertikal** (misalnya 1200×1920): seluruh UI otomatis diperbesar ±2,4× agar memenuhi layar.
- **HP dan laptop**: tampilan tidak berubah.

Skala bisa diatur manual lewat parameter `zoom`. Letakkan parameter ini **sebelum** tanda `#` di URL:

| URL | Hasil |
| --- | --- |
| `http://localhost:8093/` | Otomatis (disarankan) |
| `http://localhost:8093/?zoom=150` | Diperbesar 150% (nilai 50–400) |
| `http://localhost:8093/?zoom=100` | Ukuran asli |

Untuk pameran, tekan **F11** di Chrome agar tampil layar penuh.

---

## Pengujian

```bash
flutter analyze --no-fatal-infos      # analisis kode
dart run tool/check_ui_rules.dart     # aturan token UI (docs/ATURAN_UI.md)
flutter test                          # uji aplikasi (mode lokal, tanpa Docker)
npx supabase@2.122.1 test db          # 104 uji hak akses RLS di database (Supabase lokal harus berjalan)
```

Uji ujung-ke-ujung di browser (Chrome headless) terhadap Supabase lokal — data diubah, jadi jalankan `npx supabase@2.122.1 db reset` sesudahnya:

```bash
flutter build web --profile --dart-define-from-file=supabase_local.json
node tool/e2e/serve.js build/web 8095                          # jendela terpisah
node tool/e2e/crawl.js http://localhost:8095 build/e2e         # semua halaman tiap peran + teks "khusus uji"
node tool/e2e/flows.js http://localhost:8095 build/e2e         # klik fungsi utama, dicek ke database
node tool/e2e/flows_v093.js http://localhost:8095 build/e2e    # fitur v0.9.3 (offline, chat, Kelola)
node tool/e2e/flows_daftar.js http://localhost:8095 build/e2e  # pendaftaran tiap peran
node tool/e2e/flows_lain.js http://localhost:8095 build/e2e <publishable key lokal>   # lupa password, STR, jadwal, video
node tool/e2e/api_v09_test.js http://127.0.0.1:54321 <publishable key lokal>
bash tool/e2e/push_fn/run.sh                                   # fungsi notifikasi & pengingat
```

---

## Struktur proyek

```
lib/
├─ main.dart              Titik masuk; menyambungkan ke Supabase bila dart-define tersedia
├─ app.dart               Routing (go_router), tema, bingkai tampilan
├─ config.dart            Saklar build demo/rilis (GROWELL_DEMO)
├─ models.dart            Model data
├─ core/                  Logika murni: z-score WHO, status gizi, aturan kuis, perhitungan nutrisi
├─ data/                  Data statis: tabel WHO, bahan makanan, resep, bank soal kuis, konten edukasi, data contoh
├─ state/
│  ├─ providers.dart      State aplikasi (Riverpod); perubahan langsung tampil lalu ditulis ke database
│  ├─ backend.dart        Akses Supabase: Auth, muat data, tulis data, Storage, Realtime
│  ├─ quiz_engine.dart    Jalannya kuis (live lewat server, atau lawan bot)
│  ├─ quiz_live.dart      RPC & Realtime kuis antar-perangkat
│  ├─ ai.dart             Klien Edge Function AI (asisten chat gizi)
│  └─ push.dart           Pendaftaran push notification (Firebase)
├─ ui/nakes/              Tampilan tenaga kesehatan (desain Tenakes): dashboard, anak, jadwal, pesan, ekspor
├─ ui/                    Halaman per fitur (auth, beranda, pertumbuhan, gizi, edukasi/Reels, video nakes, kuis, konsultasi, nakes, admin, asisten)
└─ util/                  Unduh berkas (PDF) di web, pemilih berkas (STR)
assets/                   Logo, gambar, font Plus Jakarta Sans (assets/fonts, SIL OFL)
web/firebase-messaging-sw.js  Service worker push notification web
supabase/
├─ config.toml            Konfigurasi Supabase (lokal; bagian Auth juga dipakai untuk cloud)
├─ migrations/            Skema: tabel, view, trigger validasi, fungsi bantu, kebijakan RLS per peran, Realtime,
│                         bucket Storage (`edu-videos`, `photos`, `str-documents`), kuis live (RPC `quiz_*`)
├─ functions/             Edge Functions (Deno): ai (NanoGPT), notify & reminders (FCM); .env.example
├─ seed.sql               Data contoh (11 akun demo, 9 anak, pengukuran, catatan makan, chat)
├─ templates/             Email OTP reset password (Bahasa Indonesia)
└─ tests/database/        Uji RLS (pgTAP)
test/                     Uji Flutter (unit + widget)
supabase_local.json       URL + kunci publik Supabase lokal
supabase_cloud.json       URL + kunci publik Supabase online (contoh: supabase_cloud.example.json)
firebase_config.json      Konfigurasi Firebase (opsional, tidak di-commit; contoh: firebase_config.example.json)
demo.ps1                  Skrip demo sekali jalan (Windows): lokal, -Reset, -Cloud, -Demo
docs/                     PRD, aturan UI, panduan rilis APK; dokumen lama di docs/arsip/
```

---

## Masalah umum

| Gejala | Solusi |
| --- | --- |
| `docker info` error / "Docker Desktop belum berjalan" | Buka Docker Desktop dan tunggu sampai *running*. Di Windows, pastikan WSL 2 terpasang (`wsl --status`). |
| `npx supabase start` gagal karena port terpakai | Proyek Supabase lain mungkin masih berjalan. Jalankan `npx supabase stop --all`, lalu ulangi. |
| PowerShell menolak menjalankan `demo.ps1` | Jalankan dengan `powershell -ExecutionPolicy Bypass -File demo.ps1`. |
| Login gagal di Mode B | Pastikan Supabase berjalan (`npx supabase status`). Bila data rusak, jalankan `npx supabase db reset`. |
| `flutter run` tidak menemukan Chrome | Jalankan `flutter doctor` dan pasang Chrome. Atau set variabel `CHROME_EXECUTABLE` ke lokasi Chrome. |
| Error versi paket saat `flutter pub get` | Pastikan Flutter ≥ 3.41 (`flutter upgrade`). |
| Video nakes tidak bisa diputar / durasi tidak terbaca | Gunakan MP4 (H.264). Video HEVC dari sebagian iPhone belum didukung Chrome; ubah ke H.264 dulu. |
| Unggah video ditolak | Pastikan akun nakes sudah terverifikasi, durasi ≤ 3 menit, dan ukuran ≤ 50 MB. |
| Asisten menampilkan "AI belum dikonfigurasi" | Isi `NANOGPT_API_KEY` di `supabase/functions/.env`, lalu nyalakan ulang Supabase (lokal) atau `secrets set` + `functions deploy` (cloud). |
| "Batas harian AI tercapai" | Kuota per pengguna: 40 chat per hari (ubah lewat `AI_CHAT_DAILY_LIMIT`). |
| Gabung ruang kuis: "Ruang … tidak ditemukan" | Pastikan kedua perangkat memakai database yang sama (keduanya `-Cloud`, atau keduanya lokal di laptop yang sama) dan kuis belum dimulai. |
| Tidak ada push notification | Isi `firebase_config.json` & `FIREBASE_SERVICE_ACCOUNT`, izinkan notifikasi di browser/HP, lalu masuk ulang. |

---

## Pindah ke Supabase cloud

Langkah membuat/memperbarui proyek online (sekali saja, oleh pemilik akun Supabase):

1. Buat proyek di https://supabase.com (region Singapura). Catat *Project ref*, URL, dan *publishable key*.
2. Kirim skema ke cloud:
   ```bash
   npx supabase login
   npx supabase link --project-ref <ref>
   npx supabase db push --include-seed  # skema + RLS + bucket video + data contoh
   npx supabase config push             # pengaturan Auth (tanpa konfirmasi email, template OTP)
   ```
   Perubahan skema berikutnya cukup `npx supabase db push` (hanya migrasi baru yang dikirim).
   Edge Function v0.6: `npx supabase secrets set --env-file supabase/functions/.env` lalu `npx supabase functions deploy`.
3. Buat `supabase_cloud.json` berisi `SUPABASE_URL` dan `SUPABASE_PUBLISHABLE_KEY` milik proyek cloud. *Publishable key* memang untuk aplikasi (aman dibagikan, dilindungi RLS). **Jangan pernah commit** *secret key* / *service role key* / password database.
4. Jalankan `demo.ps1 -Cloud`.

Catatan paket gratis Supabase: database 500 MB, Storage 1 GB (± 20 video 50 MB), proyek dijeda otomatis bila tidak dipakai 7 hari (aktifkan lagi dari dashboard), dan email bawaan hanya untuk alamat anggota tim dengan batas beberapa email per jam — untuk OTP ke pengguna sungguhan, pasang SMTP sendiri.

---

## Belum termasuk

Rincian dan rencananya ada di [docs/PRD.md](docs/PRD.md) (fase 5–6):
- Reels bawaan masih konten contoh; perlu video sungguhan dari tim atau nakes.
- Email kode OTP (lupa password) untuk pengguna umum perlu akun SMTP; alamat kontak resmi belum diisi (`GROWELL_CONTACT`).
- Mode offline mencakup hasil ukur dan catatan makan. Chat, jadwal, kuis, dan data anak tetap perlu internet.
- Pencatatan lewat foto (makanan / tinggi-berat anak) dihapus di v0.7; semua data diinput manual.
- Konten (artikel, aturan status, bank soal 100 soal) masih draf dan perlu ditinjau nakes.
- Build iOS belum dicoba. Kunci rilis APK bersama perlu dibuat sekali oleh tim (lihat [docs/RILIS_APK.md](docs/RILIS_APK.md)).
