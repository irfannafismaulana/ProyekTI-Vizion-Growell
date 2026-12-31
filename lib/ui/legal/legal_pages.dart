import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../config.dart';
import '../../models.dart';
import '../../state/providers.dart';
import '../common.dart' show AppLogo;
import '../theme/theme.dart';
import '../widgets/widgets.dart';

/// Kebijakan Privasi, Syarat Penggunaan, dan halaman Persetujuan (v0.9).
/// Mengacu pada UU No. 27 Tahun 2022 tentang Pelindungan Data Pribadi.

String get _contactLine => supportContact.isEmpty
    ? 'Hubungi pengelola Growell melalui admin aplikasi (menu Pengaturan → Bantuan).'
    : 'Hubungi pengelola Growell di $supportContact.';

const _effective = '31 Desember 2026';

class _Section {
  const _Section(this.title, this.points);
  final String title;
  final List<String> points;
}

final _privacy = <_Section>[
  const _Section('Siapa kami', [
    'Growell adalah aplikasi pendamping tumbuh kembang baduta (0–24 bulan) untuk orang tua, remaja, dan tenaga kesehatan. '
        'Kebijakan ini menjelaskan data apa yang kami kumpulkan, untuk apa, siapa yang dapat melihatnya, dan hak Anda.',
  ]),
  const _Section('Data yang kami kumpulkan', [
    'Akun: nama, email, peran (orang tua, remaja, tenaga kesehatan), dan foto profil bila Anda memasangnya.',
    'Data anak (diisi orang tua): nama, jenis kelamin, tanggal lahir, posyandu, hasil timbang dan ukur, catatan makan, dan foto anak bila dipasang.',
    'Konsultasi: pesan dan foto yang dikirim, catatan konsultasi, jadwal kontrol, dan rekomendasi gizi dari tenaga kesehatan.',
    'Tenaga kesehatan: nomor dan dokumen STR, profesi, dan tempat praktik untuk verifikasi.',
    'Aktivitas aplikasi: skor kuis, lencana, artikel yang disimpan, suka, komentar, dan laporan komentar pada Reels.',
  ]),
  const _Section('Untuk apa data dipakai', [
    'Menghitung status pertumbuhan anak dengan standar WHO (Permenkes No. 2 Tahun 2020) dan menampilkan peringatan risiko stunting, gizi lebih, atau obesitas.',
    'Menghubungkan orang tua dengan tenaga kesehatan terverifikasi untuk konsultasi, jadwal kontrol, dan rekomendasi gizi.',
    'Menampilkan edukasi, kuis, dan pengingat yang sesuai dengan usia anak.',
    'Kami tidak menjual data Anda dan tidak memakainya untuk iklan.',
  ]),
  const _Section('Dasar pemrosesan & data anak', [
    'Data diproses berdasarkan persetujuan Anda. Data anak adalah data pribadi yang dilindungi khusus: hanya orang tua atau wali sah yang boleh memasukkannya dan memberi persetujuan.',
    'Data kesehatan (pertumbuhan, gizi, konsultasi) termasuk data pribadi yang bersifat spesifik dan dijaga dengan akses terbatas.',
    'Pengguna remaja di bawah 18 tahun perlu izin orang tua atau wali untuk memakai Growell.',
  ]),
  const _Section('Siapa yang dapat melihat data', [
    'Data dan foto anak: orang tuanya, tenaga kesehatan yang STR-nya sudah diverifikasi, dan admin. Orang tua lain tidak dapat melihatnya.',
    'Isi konsultasi: hanya orang tua dan tenaga kesehatan dalam percakapan tersebut.',
    'Profil tenaga kesehatan terverifikasi (nama, profesi, tempat praktik, foto) terlihat oleh pengguna agar bisa dipilih untuk konsultasi.',
    'Komentar Reels terlihat oleh semua pengguna yang masuk, beserta nama penulisnya. Bila Anda melaporkan komentar, hanya admin yang melihat laporannya.',
  ]),
  const _Section('Layanan pihak lain yang kami pakai', [
    'Supabase: penyimpanan database, berkas, dan login (server di Singapura). Data dikirim terenkripsi (HTTPS).',
    'Penyedia model AI (melalui NanoGPT): bila Anda memakai Asisten Ahli Gizi, pertanyaan Anda beserta nama, usia, jenis kelamin, dan status gizi anak dikirim untuk membuat jawaban. Jangan menuliskan data yang tidak perlu.',
    'Jitsi Meet (8x8): panggilan suara dan video konsultasi berlangsung di layanan Jitsi Meet.',
    'Firebase Cloud Messaging (Google): mengirim notifikasi ke HP, bila notifikasi diaktifkan.',
  ]),
  const _Section('Penyimpanan & keamanan', [
    'Akses dibatasi per peran di server (Row Level Security). Foto dan dokumen STR disimpan di penyimpanan privat dan hanya dibuka lewat tautan sementara.',
    'Agar tetap bisa dibaca tanpa internet, HP orang tua menyimpan salinan data terakhir akunnya. Salinan dihapus saat Anda keluar dari akun; catatan yang belum terkirim disimpan sampai Anda masuk lagi. Pakai kunci layar, dan keluar dari akun bila HP dipakai bersama.',
    'Data disimpan selama akun Anda aktif. Saat akun dihapus, data akun, data anak, konsultasi, dan berkas Anda ikut dihapus permanen.',
  ]),
  _Section('Hak Anda', [
    'Melihat dan memperbaiki data: menu Pengaturan → Data diri, dan ikon pensil di halaman pertumbuhan tiap anak. Data anak dan hasil ukur dapat diperbaiki atau dihapus.',
    'Menghapus akun dan seluruh datanya: menu Pengaturan → Hapus akun. Ini juga cara menarik persetujuan.',
    'Bertanya atau mengajukan keberatan tentang pemrosesan data: $_contactLine',
  ]),
  const _Section('Batasan layanan', [
    'Hasil perhitungan Growell bukan diagnosis medis. Untuk keadaan darurat, segera ke fasilitas kesehatan terdekat atau hubungi layanan gawat darurat 119.',
  ]),
  const _Section('Perubahan kebijakan', [
    'Bila kebijakan ini berubah, Anda akan diminta membaca dan menyetujui versi terbaru sebelum melanjutkan.',
  ]),
];

final _terms = <_Section>[
  const _Section('Layanan', [
    'Growell membantu memantau pertumbuhan baduta, mencatat gizi, belajar lewat edukasi dan kuis, serta berkonsultasi dengan tenaga kesehatan terverifikasi.',
  ]),
  const _Section('Akun', [
    'Gunakan data yang benar dan jaga kerahasiaan kata sandi. Anda bertanggung jawab atas aktivitas di akun Anda.',
    'Orang tua atau wali hanya boleh memasukkan data anak yang berada dalam pengasuhannya.',
  ]),
  const _Section('Tenaga kesehatan', [
    'Akun tenaga kesehatan aktif setelah STR diverifikasi admin. Tenaga kesehatan bertanggung jawab secara profesional atas saran, catatan, dan rekomendasi yang diberikan.',
  ]),
  const _Section('Konten & konsultasi', [
    'Artikel, resep, kuis, Reels, dan jawaban Asisten Ahli Gizi bersifat edukasi umum, bukan pengganti pemeriksaan langsung.',
    'Konsultasi daring tidak untuk keadaan darurat. Untuk keadaan darurat hubungi 119 atau datang ke fasilitas kesehatan terdekat.',
  ]),
  const _Section('Perilaku pengguna', [
    'Dilarang mengunggah konten yang menyesatkan, melanggar hukum, menyinggung, atau berisi data pribadi orang lain tanpa izin.',
    'Komentar dapat dihapus oleh tenaga kesehatan atau admin untuk menjaga informasi kesehatan tetap akurat.',
  ]),
  const _Section('Penghentian', [
    'Anda dapat berhenti dan menghapus akun kapan saja. Pengelola dapat menonaktifkan akun yang melanggar syarat ini.',
  ]),
  const _Section('Perubahan syarat', [
    'Syarat ini dapat diperbarui. Versi terbaru selalu tersedia di aplikasi, dan Anda akan diminta menyetujuinya kembali.',
  ]),
];

class _LegalBody extends StatelessWidget {
  const _LegalBody({required this.intro, required this.sections});
  final String intro;
  final List<_Section> sections;
  @override
  Widget build(BuildContext context) => ListView(
        padding: const EdgeInsets.fromLTRB(GwSpace.screen, GwSpace.s2, GwSpace.screen, GwSpace.s10),
        children: [
          Text(intro, style: GwText.caption.copyWith(color: GwColors.textMuted)),
          const SizedBox(height: GwSpace.s4),
          for (final s in sections) ...[
            Text(s.title, style: GwText.titleS.copyWith(color: GwColors.textPrimary)),
            const SizedBox(height: GwSpace.s2),
            for (final p in s.points)
              Padding(
                padding: const EdgeInsets.only(bottom: GwSpace.s2),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Padding(
                    padding: EdgeInsets.only(top: 7, right: GwSpace.s2),
                    child: Icon(Icons.circle, size: 6, color: GwColors.brand),
                  ),
                  Expanded(child: Text(p, style: GwText.bodyM.copyWith(color: GwColors.textSecondary))),
                ]),
              ),
            const SizedBox(height: GwSpace.s3),
          ],
        ],
      );
}

class PrivacyPage extends StatelessWidget {
  const PrivacyPage({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Kebijakan Privasi')),
        body: _LegalBody(intro: 'Berlaku sejak $_effective · versi $consentVersion', sections: _privacy),
      );
}

class TermsPage extends StatelessWidget {
  const TermsPage({super.key});
  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Syarat Penggunaan')),
        body: _LegalBody(intro: 'Berlaku sejak $_effective · versi $consentVersion', sections: _terms),
      );
}

/// Teks pernyataan kedua sesuai peran (data anak / izin wali / tanggung jawab profesi).
String roleConsentText(Role role) => switch (role) {
      Role.parent => 'Saya orang tua atau wali sah anak yang datanya saya masukkan, dan saya menyetujui pemrosesan data kesehatan anak saya.',
      Role.teen => 'Saya berusia 18 tahun ke atas, atau sudah mendapat izin orang tua atau wali untuk memakai Growell.',
      Role.health => 'Saya akan menjaga kerahasiaan data pasien dan memakai data anak hanya untuk pelayanan kesehatan.',
      Role.admin => 'Saya akan menjaga kerahasiaan data pengguna dan hanya mengaksesnya untuk keperluan verifikasi.',
    };

/// Baris centang dengan tautan ke dokumen.
class ConsentCheck extends StatelessWidget {
  const ConsentCheck({super.key, required this.value, required this.onChanged, required this.child, this.light = false});
  final bool value;
  final ValueChanged<bool> onChanged;
  final Widget child;

  /// Di atas latar gelap (halaman daftar).
  final bool light;
  @override
  Widget build(BuildContext context) => InkWell(
        onTap: () => onChanged(!value),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: GwSpace.s1),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Checkbox(
              value: value,
              onChanged: (v) => onChanged(v ?? false),
              side: BorderSide(color: light ? GwColors.onBrand : GwColors.borderStrong, width: 1.5),
              checkColor: light ? GwColors.brand : GwColors.onBrand,
              fillColor: WidgetStateProperty.resolveWith(
                (s) => s.contains(WidgetState.selected) ? (light ? GwColors.onBrand : GwColors.brand) : Colors.transparent,
              ),
            ),
            Expanded(child: Padding(padding: const EdgeInsets.only(top: GwSpace.s3), child: child)),
          ]),
        ),
      );
}

/// Teks "Saya telah membaca Kebijakan Privasi dan Syarat Penggunaan" dengan tautan.
class ConsentDocsText extends StatelessWidget {
  const ConsentDocsText({super.key, this.color = GwColors.textPrimary, this.linkColor = GwColors.brand});
  final Color color;
  final Color linkColor;
  @override
  Widget build(BuildContext context) {
    final link = GwText.bodyM.copyWith(color: linkColor, fontWeight: FontWeight.w700, decoration: TextDecoration.underline, decorationColor: linkColor);
    return Wrap(children: [
      Text('Saya telah membaca dan menyetujui ', style: GwText.bodyM.copyWith(color: color)),
      InkWell(onTap: () => context.push('/privacy'), child: Text('Kebijakan Privasi', style: link)),
      Text(' dan ', style: GwText.bodyM.copyWith(color: color)),
      InkWell(onTap: () => context.push('/terms'), child: Text('Syarat Penggunaan', style: link)),
      Text('.', style: GwText.bodyM.copyWith(color: color)),
    ]);
  }
}

/// Halaman persetujuan: tampil sekali untuk akun yang belum menyetujui versi terbaru.
class ConsentPage extends ConsumerStatefulWidget {
  const ConsentPage({super.key});
  @override
  ConsumerState<ConsentPage> createState() => _ConsentPageState();
}

class _ConsentPageState extends ConsumerState<ConsentPage> {
  bool _docs = false;
  bool _role = false;
  bool _busy = false;

  Future<void> _accept(AppUser me) async {
    setState(() => _busy = true);
    try {
      await ref.read(usersProvider.notifier).acceptConsent(me);
      if (mounted) context.go('/app');
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(describeBackendError(e)), backgroundColor: GwColors.kurangFg));
    }
  }

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(currentUserProvider);
    if (me == null) return const SizedBox.shrink();
    final renewal = me.consentVersion != null;
    Widget point(IconData icon, String text) => Padding(
          padding: const EdgeInsets.only(bottom: GwSpace.s3),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            IconCircle(icon, size: 36, background: GwColors.brandSoft, foreground: GwColors.brand, bordered: false),
            const SizedBox(width: GwSpace.s3),
            Expanded(child: Text(text, style: GwText.bodyM.copyWith(color: GwColors.textSecondary))),
          ]),
        );
    return Scaffold(
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.all(GwSpace.screen), children: [
          const Align(alignment: Alignment.centerLeft, child: AppLogo(height: 56, iconOnly: true)),
          const SizedBox(height: GwSpace.s4),
          Text(renewal ? 'Kebijakan kami diperbarui' : 'Sebelum mulai', style: GwText.titleL.copyWith(color: GwColors.textPrimary)),
          const SizedBox(height: GwSpace.s2),
          Text('Halo ${me.name.split(' ').first}, mohon baca ringkasan cara Growell menjaga data Anda.',
              style: GwText.bodyM.copyWith(color: GwColors.textSecondary)),
          const SizedBox(height: GwSpace.s5),
          LeafCard(
            padding: const EdgeInsets.all(GwSpace.s4),
            child: Column(children: [
              point(Icons.lock_outline_rounded,
                  'Data dan foto anak hanya terlihat oleh orang tuanya, tenaga kesehatan terverifikasi, dan admin.'),
              point(Icons.monitor_heart_outlined, 'Data pertumbuhan dipakai untuk menghitung status gizi standar WHO. Hasilnya bukan diagnosis.'),
              point(Icons.forum_outlined,
                  'Pertanyaan ke Asisten Ahli Gizi dikirim ke penyedia AI; panggilan video memakai Jitsi Meet.'),
              point(Icons.delete_outline_rounded, 'Anda bisa memperbaiki data atau menghapus akun beserta seluruh datanya kapan saja di Pengaturan.'),
            ]),
          ),
          const SizedBox(height: GwSpace.s4),
          ConsentCheck(value: _docs, onChanged: (v) => setState(() => _docs = v), child: const ConsentDocsText()),
          ConsentCheck(
            value: _role,
            onChanged: (v) => setState(() => _role = v),
            child: Text(roleConsentText(me.role), style: GwText.bodyM.copyWith(color: GwColors.textPrimary)),
          ),
          const SizedBox(height: GwSpace.s4),
          FilledButton(
            onPressed: _docs && _role && !_busy ? () => _accept(me) : null,
            child: Text(_busy ? 'Menyimpan...' : 'Setuju dan lanjutkan'),
          ),
          const SizedBox(height: GwSpace.s2),
          TextButton(
            onPressed: _busy ? null : () => ref.read(sessionProvider.notifier).logout(),
            child: const Text('Tidak setuju, keluar'),
          ),
        ]),
      ),
    );
  }
}
