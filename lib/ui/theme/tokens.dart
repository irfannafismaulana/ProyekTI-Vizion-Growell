import 'package:flutter/material.dart';

/// Token desain Growell v2 — satu-satunya sumber warna, jarak, sudut, dan
/// tipografi. Nilai di sini sama persis dengan variabel Figma
/// ("01 · Sistem Desain"). Lihat docs/ATURAN_UI.md.
///
/// ATURAN: file UI lain tidak boleh menulis `Color(0x…)`, angka jarak, atau
/// `BorderRadius.circular(angka)` sendiri. Ambil dari kelas-kelas di bawah.

// ---------------------------------------------------------------- Warna
abstract final class GwColors {
  // Latar
  static const page = Color(0xFFF6F7F4); // sage/50
  static const surface = Color(0xFFFFFFFF);
  static const subtle = Color(0xFFEEF1EC); // sage/100

  // Merek — teal tua, sengaja berbeda dari turquoise Kemenkes.
  static const brand = Color(0xFF1A7A72); // teal/700 — tombol, tautan, ikon aktif
  static const brandStrong = Color(0xFF135F58); // teal/800 — saat ditekan
  static const brandSoft = Color(0xFFEEF6F4); // teal/50 — latar indikator/aktif
  static const brandTint = Color(0xFFD5EBE6); // teal/100

  // Teks
  static const textPrimary = Color(0xFF0E3731); // ink/900
  static const textSecondary = Color(0xFF4A5A54); // sage/700
  static const textMuted = Color(0xFF5F6D68); // sage/600
  static const onBrand = Color(0xFFFFFFFF);

  // Garis
  static const border = Color(0xFFE3E7E1); // sage/200
  static const borderStrong = Color(0xFFCDD3CC); // sage/300

  // Status pertumbuhan (selalu berpasangan: latar + teks)
  static const normalBg = Color(0xFFDCFCE7);
  static const normalFg = Color(0xFF15803D);
  static const waspadaBg = Color(0xFFFEF3C7);
  static const waspadaFg = Color(0xFFB45309);
  static const kurangBg = Color(0xFFFEE2E2);
  static const kurangFg = Color(0xFFB91C1C);
  static const infoBg = Color(0xFFD5EBE6);
  static const infoFg = Color(0xFF135F58);
  static const danger = Color(0xFFDC2626);
  static const warning = Color(0xFFF59E0B); // ikon/garis peringatan, bukan teks

  // Aksen fitur (dipakai hemat: ikon kategori, bukan latar kartu besar)
  static const giziBg = Color(0xFFFFEDD5);
  static const giziFg = Color(0xFFC2410C);
  static const ukurBg = Color(0xFFEDE9FE);
  static const ukurFg = Color(0xFF6D28D9);

  // Warna logo — hanya untuk dekorasi/ilustrasi, tidak untuk teks.
  static const leaf = Color(0xFF36C25F);
  static const leafDeep = Color(0xFF259356);
  static const star = Color(0xFFFAC247);

  // Pita Tumbuh (zona z-score)
  static const zoneSevere = Color(0xFFFCA5A5);
  static const zoneRisk = Color(0xFFFDE68A);
  static const zoneNormal = Color(0xFFBBF7D0);
}

// ---------------------------------------------------------------- Jarak (grid 4)
abstract final class GwSpace {
  static const double s1 = 4;
  static const double s2 = 8;
  static const double s3 = 12;
  static const double s4 = 16;
  static const double s5 = 20;
  static const double s6 = 24;
  static const double s8 = 32;
  static const double s10 = 40;

  /// Jarak tepi layar kiri/kanan.
  static const double screen = s5;

  /// Ruang bawah konten agar tidak tertutup navigasi bawah.
  static const double navClearance = 108;

  static const gapXs = SizedBox(width: s1, height: s1);
  static const gapSm = SizedBox(width: s2, height: s2);
  static const gapMd = SizedBox(width: s3, height: s3);
  static const gapLg = SizedBox(width: s4, height: s4);
  static const gapXl = SizedBox(width: s6, height: s6);
}

// ---------------------------------------------------------------- Sudut
abstract final class GwRadius {
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 24;

  static const rSm = BorderRadius.all(Radius.circular(sm));
  static const rMd = BorderRadius.all(Radius.circular(md));
  static const rLg = BorderRadius.all(Radius.circular(lg));
  static const rXl = BorderRadius.all(Radius.circular(xl));
  static const pill = BorderRadius.all(Radius.circular(999));

  /// "Sudut daun": besar di kiri-atas & kanan-bawah, kecil di sisi lain —
  /// diambil dari bentuk daun pada logo. Dipakai untuk kartu utama.
  static const leaf = BorderRadius.only(
    topLeft: Radius.circular(xl),
    topRight: Radius.circular(sm),
    bottomRight: Radius.circular(xl),
    bottomLeft: Radius.circular(sm),
  );

  /// Versi kecil untuk baris pilihan / kartu sekunder.
  static const leafSm = BorderRadius.only(
    topLeft: Radius.circular(20),
    topRight: Radius.circular(6),
    bottomRight: Radius.circular(20),
    bottomLeft: Radius.circular(6),
  );

  static const sheetTop = BorderRadius.vertical(top: Radius.circular(28));
}

// ---------------------------------------------------------------- Tipografi
abstract final class GwText {
  static const family = 'PlusJakartaSans';

  static const display = TextStyle(fontFamily: family, fontSize: 28, height: 36 / 28, fontWeight: FontWeight.w800, letterSpacing: -0.5);
  static const titleL = TextStyle(fontFamily: family, fontSize: 22, height: 28 / 22, fontWeight: FontWeight.w700, letterSpacing: -0.3);
  static const titleM = TextStyle(fontFamily: family, fontSize: 18, height: 24 / 18, fontWeight: FontWeight.w700, letterSpacing: -0.2);
  static const titleS = TextStyle(fontFamily: family, fontSize: 16, height: 22 / 16, fontWeight: FontWeight.w600);
  static const bodyL = TextStyle(fontFamily: family, fontSize: 16, height: 24 / 16, fontWeight: FontWeight.w400);
  static const bodyM = TextStyle(fontFamily: family, fontSize: 14, height: 20 / 14, fontWeight: FontWeight.w400);
  static const label = TextStyle(fontFamily: family, fontSize: 14, height: 20 / 14, fontWeight: FontWeight.w600);
  static const caption = TextStyle(fontFamily: family, fontSize: 12, height: 16 / 12, fontWeight: FontWeight.w500);
  static const number = TextStyle(fontFamily: family, fontSize: 32, height: 40 / 32, fontWeight: FontWeight.w800, letterSpacing: -0.5);
}

// ---------------------------------------------------------------- Gerak
abstract final class GwMotion {
  static const fast = Duration(milliseconds: 150);
  static const normal = Duration(milliseconds: 250);
  static const curve = Curves.easeOutCubic;
}

// ---------------------------------------------------------------- Bayangan
abstract final class GwShadow {
  /// Bayangan sangat lembut; kartu Growell lebih mengandalkan garis tepi.
  static const soft = [BoxShadow(color: Color(0x0F0E3731), blurRadius: 16, offset: Offset(0, 4))];
  static const sheet = [BoxShadow(color: Color(0x2E0E3731), blurRadius: 32, offset: Offset(0, -8))];
}
