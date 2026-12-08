# Aturan Kode UI Growell (v2)

Tujuan: tampilan konsisten, kode mudah dibaca, dan perubahan desain cukup
dilakukan di satu tempat. Sumber desain: file Figma "Growell" halaman
**01 · Sistem Desain**, **02 · Komponen**, **06 · Layar v2**, dan
**07 · Prototipe Interaktif**.

## 1. Struktur folder

```
lib/ui/
  theme/      tokens.dart (warna, jarak, sudut, huruf, gerak) + app_theme.dart
  widgets/    komponen bersama v2 (LeafCard, GrowthRuler, DailyTaskCard, ...)
  home/       layar per fitur (parent_home.dart, ...)
  common.dart format angka/tanggal + komponen lama (bertahap dipindah)
  *_pages.dart halaman lama — dipecah ke folder fitur saat disentuh
```

- Satu file UI maksimal **800 baris**. Lebih dari itu, pecah per fitur
  (contoh: `home/parent_home.dart`).
- Komponen yang dipakai di 2 layar atau lebih wajib masuk `widgets/` dan
  diekspor dari `widgets/widgets.dart`.
- Logika data (hitung status, tugas harian, z-score) tidak ditulis di dalam
  `build()`. Taruh di fungsi terpisah atau di `core/` / `state/`.

## 2. Token: dilarang menulis nilai mentah

| Jangan | Pakai |
|---|---|
| `Color(0xFF1A7A72)`, `Colors.blue` | `GwColors.brand`, `GwColors.textPrimary`, ... |
| `fontSize: 16, fontWeight: ...` | `GwText.titleS`, `GwText.bodyM.copyWith(color: ...)` |
| `BorderRadius.circular(16)` | `GwRadius.rLg`, `GwRadius.leaf`, `GwRadius.pill` |
| `EdgeInsets.all(15)` | `EdgeInsets.all(GwSpace.s4)` (kelipatan 4) |
| `LinearGradient(...)` | warna solid; v2 tidak memakai gradasi |

`Colors.transparent` masih boleh. Hal ini diperiksa otomatis oleh
`dart tool/check_ui_rules.dart` (lihat bagian 6).

### Warna

- **Teal `#1A7A72`** (`GwColors.brand`) untuk tombol utama, tautan, ikon aktif.
  Sengaja lebih tua dari turquoise Kemenkes agar identitas Growell berbeda.
- Netral **sage** untuk latar dan teks, bukan abu-abu kebiruan.
- Warna status selalu berpasangan latar + teks: `GwTone.normal / waspada /
  kurang / info` (`tone.bg`, `tone.fg`). Jangan menaruh teks putih di atas
  kuning.
- Warna logo (`leaf`, `star`) hanya untuk dekorasi, **tidak untuk teks**.

### Huruf

Plus Jakarta Sans (sudah dibundel di `assets/fonts`). Pakai skala `GwText`:
`display 28`, `titleL 22`, `titleM 18`, `titleS 16`, `bodyL 16`, `bodyM 14`,
`label 14`, `caption 12`, `number 32` (angka besar).

## 3. Komponen wajib

| Kebutuhan | Komponen |
|---|---|
| Kartu utama | `LeafCard` (sudut daun) — jangan buat `BoxDecoration` kartu sendiri |
| Judul bagian | `SectionHeader('Judul', trailing: 'Lihat semua', onTrailingTap: ...)` |
| Status | `StatusBadge(label, GwTone.x)` |
| Posisi z-score | `GrowthRuler(z: ..., valueLabel: fmtZ(z))` |
| Daftar tugas | `DailyTaskCard(tasks: [...])` |
| Jadwal | `ScheduleTicket(date: ..., title: ..., subtitle: ...)` |
| Ikon bulat / tombol ikon | `IconCircle(Icons.x, tooltip: ..., onTap: ...)` |
| Tombol | `FilledButton` / `OutlinedButton` / `TextButton` bawaan (gaya dari tema) |

## 4. Tata letak (agar mudah diingat)

- Margin layar kiri/kanan **20** (`GwSpace.screen`), jarak antarbagian **24**,
  jarak di dalam kartu **16**.
- Urutan Beranda tetap: **Header → Kartu ukuran → Hari ini → Jadwal →
  Ringkasan → Layanan lain**. Layar lain mengikuti pola: judul, isi utama
  (satu kartu besar), lalu daftar.
- Navigasi bawah orang tua: Beranda · Reels · **Catat** · Konsultasi · Profil.
  Tombol Catat selalu di tengah.
- Satu layar maksimal **satu** tombol utama (`FilledButton`) per bagian.
- Hindari: grid ikon dalam kotak pastel, gradasi, emoji di judul, ilustrasi stok,
  deretan kartu identik tanpa isi bermakna.

## 5. Aksesibilitas & teks

- Area sentuh minimal 44×44 (tema tombol sudah mengatur 48).
- Kontras teks minimal 4.5:1. Teks putih hanya di atas `GwColors.brand` atau
  lebih gelap.
- Ikon tanpa teks wajib punya `tooltip` atau `Semantics(label: ...)`.
- Bahasa Indonesia, huruf kapital hanya di awal kalimat ("Catat makan hari ini",
  bukan "Catat Makan Hari Ini") untuk teks baru.

## 6. Pemeriksaan otomatis

```bash
flutter analyze                       # lint (analysis_options.yaml)
dart tool/check_ui_rules.dart         # aturan token UI
flutter test                          # tes widget & logika
```

`check_ui_rules` memakai **baseline** (`tool/ui_rules_baseline.json`): kode lama
masih punya pelanggaran, tetapi **jumlah per file tidak boleh naik** dan file baru
harus bersih. Setelah merapikan file lama, jalankan
`dart tool/check_ui_rules.dart --update-baseline` dan commit baseline-nya supaya
angka yang turun terkunci.

CI (`.github/workflows/ui-check.yml`) menjalankan ketiganya pada setiap push dan
pull request.

## 7. Checklist sebelum PR

- [ ] Tidak ada warna, ukuran huruf, atau sudut mentah di kode baru
- [ ] Komponen yang dipakai ulang ada di `lib/ui/widgets/`
- [ ] File UI di bawah 800 baris
- [ ] Teks dan ikon punya label aksesibilitas
- [ ] `flutter analyze`, `dart tool/check_ui_rules.dart`, `flutter test` lolos
- [ ] Tangkapan layar sebelum/sesudah dilampirkan di PR
