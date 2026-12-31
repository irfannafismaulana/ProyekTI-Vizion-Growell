# Rilis APK Growell

Panduan membuat APK yang bisa dibagikan (pameran, QA, mitra) dan diperbarui tanpa menghapus aplikasi lama.

## 1. Kunci rilis bersama (sekali saja untuk seluruh tim)

Tanpa kunci rilis, APK ditandatangani kunci *debug* yang berbeda di setiap laptop. Akibatnya APK buatan laptop A
tidak bisa memperbarui APK buatan laptop B: aplikasi harus dihapus dulu dan datanya di HP ikut hilang.

Satu orang membuat kunci (butuh JDK 17, sudah terpasang bersama Android Studio):

```powershell
keytool -genkey -v -keystore growell-rilis.jks -keyalg RSA -keysize 2048 -validity 10000 -alias growell
```

Simpan `growell-rilis.jks` di tempat aman (mis. Google Drive tim, **bukan** GitHub). Setiap anggota tim lalu:

1. Menyalin `growell-rilis.jks` ke folder `android/app/`.
2. Membuat `android/key.properties`:

   ```properties
   storePassword=<sandi keystore>
   keyPassword=<sandi kunci>
   keyAlias=growell
   storeFile=growell-rilis.jks
   ```

Kedua file sudah diabaikan git (`android/.gitignore`). Bila `key.properties` tidak ada, build tetap jalan dengan
kunci debug dan skrip menampilkan peringatan.

> Kunci yang hilang tidak bisa dibuat ulang: aplikasi yang terpasang harus dihapus untuk memasang APK dengan kunci
> baru. Simpan cadangannya.

## 2. Membuat APK

| Kebutuhan | Perintah | Hasil |
| --- | --- | --- |
| Rilis / pameran, data online (bawaan) | `build_apk.ps1` | `dist\Growell-v<versi>.apk` |
| Cadangan tanpa internet | `build_apk.ps1 -Lokal` | `dist\Growell-v<versi>-lokal.apk` |
| Uji internal (petunjuk khusus demo) | `build_apk.ps1 -Demo` | `dist\Growell-v<versi>-demo.apk` |
| Ukuran kecil (HP 64-bit) | tambahkan `-Kecil` | nama berakhiran `-arm64` |

Jalankan dengan `powershell -ExecutionPolicy Bypass -File build_apk.ps1 <opsi>`. Mode online butuh
`supabase_cloud.json`. Naikkan `version:` di `pubspec.yaml` (angka setelah `+` wajib naik) sebelum membagikan APK baru.

**Mode lokal** tidak tersambung ke database: data contoh selalu mengikuti tanggal hari ini dan kembali bersih setiap
aplikasi dibuka ulang. Cocok untuk dicoba pengunjung pameran dan sebagai cadangan bila internet mati. Kuis multipemain
dan notifikasi dari server tidak aktif di mode ini.

## 3. Membagikan lewat GitHub Releases

1. Repo di GitHub → **Releases** → **Draft a new release**.
2. Tag `v<versi>` (mis. `v0.9.0`), judul "Growell v0.9.0", catatan perubahan singkat.
3. Unggah APK dari folder `dist\` → **Publish release**.
4. Salin tautan unduhan APK, buat QR-nya, cetak untuk booth. Coba pindai sebelum dicetak.

## 4. Sebelum pameran

- Segarkan data demo online: jalankan `supabase/scripts/segarkan_data_demo.sql` di SQL Editor Supabase.
- Buka dashboard Supabase H-2: proyek paket gratis dijeda setelah 7 hari tidak dipakai.
- Pasang APK online dan APK lokal di HP demo yang berbeda; izinkan notifikasi dan "Alarm & pengingat".
