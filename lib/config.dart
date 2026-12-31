import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'state/providers.dart';

/// v0.9: build standar = rilis (tanpa tombol akun demo, rute login cepat `/demo/…`,
/// kode OTP contoh, dan info database di halaman login). Untuk build uji internal
/// tambahkan `--dart-define=GROWELL_DEMO=true` (demo.ps1 -Demo / build_apk.ps1 -Demo).
const demoBuild = bool.fromEnvironment('GROWELL_DEMO');

/// Fitur demo tampil pada build demo, dan selalu pada mode lokal (data contoh di memori,
/// dipakai uji otomatis).
final showDemoProvider = Provider<bool>((ref) => demoBuild || ref.watch(backendProvider) == null);

/// Versi aplikasi yang ditampilkan di Pengaturan (samakan dengan pubspec.yaml).
const appVersion = '0.9.0';

/// Versi Kebijakan Privasi & Syarat Penggunaan. Naikkan bila isinya berubah:
/// pengguna akan diminta menyetujui ulang.
const consentVersion = '2026-12-31';

/// Kontak resmi pengelola untuk pertanyaan privasi (email/telepon). Diisi saat build:
/// `--dart-define=GROWELL_CONTACT=...`. Kosong = arahkan ke admin lewat aplikasi.
const supportContact = String.fromEnvironment('GROWELL_CONTACT');
