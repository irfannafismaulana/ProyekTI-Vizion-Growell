import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'state/providers.dart';

/// PRD F4: build rilis memakai `--dart-define=GROWELL_DEMO=false` agar kode OTP contoh
/// dan petunjuk khusus demo tidak tampil. Akun demo masuk lewat formulir login biasa.
const demoBuild = bool.fromEnvironment('GROWELL_DEMO', defaultValue: true);

/// Fitur demo tampil pada build demo, dan selalu pada mode lokal (data contoh di memori).
final showDemoProvider = Provider<bool>((ref) => demoBuild || ref.watch(backendProvider) == null);

/// Versi aplikasi yang ditampilkan di Pengaturan (samakan dengan pubspec.yaml).
const appVersion = '0.8.0';
