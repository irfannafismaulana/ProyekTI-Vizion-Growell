import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:growell/app.dart';
import 'package:growell/models.dart';
import 'package:growell/state/providers.dart';
import 'package:growell/ui/nakes/nakes_data.dart';
import 'package:growell/util/files.dart';

void main() {
  Future<ProviderContainer> pumpApp(WidgetTester tester, {String? loginAs}) async {
    tester.view.physicalSize = const Size(440, 2600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final c = ProviderContainer();
    addTearDown(c.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(container: c, child: const GroWellApp()));
    await tester.pumpAndSettle();
    if (loginAs != null) {
      c.read(sessionProvider.notifier).loginAs(loginAs);
      await tester.pumpAndSettle();
    }
    return c;
  }

  DateTime tomorrowAt(int h, [int m = 0]) {
    final t = DateTime.now().add(const Duration(days: 1));
    return DateTime(t.year, t.month, t.day, h, m);
  }

  group('Jadwal nakes (desain Tenakes)', () {
    test('jadwal baru: waktu lewat ditolak, jeda 30 menit, batal & selesai', () {
      final c = ProviderContainer();
      addTearDown(c.dispose);
      final users = c.read(usersProvider.notifier);
      final sarah = users.byId('u_sarah');
      final n = c.read(appointmentsProvider.notifier);

      expect(() => n.schedule(actor: sarah, childId: 'c_abiyu', date: DateTime.now().subtract(const Duration(hours: 1))), throwsArgumentError);
      expect(() => n.schedule(actor: users.byId('u_candra'), childId: 'c_abiyu', date: tomorrowAt(8)), throwsA(isA<AccessDenied>()));

      final a = n.schedule(actor: sarah, childId: 'c_abiyu', date: tomorrowAt(8), kind: VisitKind.video);
      expect(a.location, 'Konsultasi daring');
      expect(() => n.schedule(actor: sarah, childId: 'c_alya', date: tomorrowAt(8, 20)), throwsA(isA<ArgumentError>()), reason: 'bentrok < 30 menit');
      // Nakes lain boleh di jam yang sama.
      n.schedule(actor: users.byId('u_irfan'), childId: 'c_alya', date: tomorrowAt(8, 10), kind: VisitKind.telepon);

      expect(() => n.cancel(actor: users.byId('u_irfan'), id: a.id), throwsA(isA<AccessDenied>()), reason: 'hanya pembuat jadwal');
      n.reschedule(actor: sarah, id: a.id, date: tomorrowAt(11), note: 'Pindah jam');
      expect(n.byId(a.id).date.hour, 11);
      n.complete(actor: sarah, id: a.id, note: 'Lanjut MPASI 3x sehari');
      expect(n.byId(a.id).status, VisitStatus.selesai);
      expect(() => n.cancel(actor: sarah, id: a.id), throwsArgumentError, reason: 'jadwal selesai tidak dapat diubah');
    });

    test('jadwal dibatalkan tidak muncul sebagai jadwal berikutnya orang tua', () {
      final c = ProviderContainer();
      addTearDown(c.dispose);
      final sarah = c.read(usersProvider.notifier).byId('u_sarah');
      expect(c.read(nextAppointmentProvider('c_abiyu'))?.id, 'ap_seed');
      c.read(appointmentsProvider.notifier).cancel(actor: sarah, id: 'ap_seed');
      expect(c.read(nextAppointmentProvider('c_abiyu')), isNull);
    });
  });

  group('Status anak versi Tenakes', () {
    test('kategori dihitung dari z-score dan urut prioritas', () {
      final c = ProviderContainer();
      addTearDown(c.dispose);
      c.read(sessionProvider.notifier).loginAs('u_sarah');
      final rows = c.read(nakesAllRowsProvider);
      expect(rows, isNotEmpty);
      expect(rows.map((r) => r.status).toSet().difference(nakesStatuses.toSet()), isEmpty);
      final abiyu = rows.firstWhere((r) => r.child.id == 'c_abiyu');
      expect(abiyu.status, 'Indikasi stunting', reason: 'TB/U Abiyu < -2 SD pada data contoh');
      expect(abiyu.parentName, 'Rani Lestari');
      expect(rows.first.status, 'Indikasi stunting', reason: 'prioritas di atas');
    });
  });

  group('Rekomendasi gizi', () {
    testWidgets('nakes menulis rekomendasi → tampil di beranda orang tua', (tester) async {
      final c = await pumpApp(tester, loginAs: 'u_rani');
      expect(find.textContaining('Rekomendasi dari dr. Sarah'), findsOneWidget, reason: 'rekomendasi contoh');
      expect(
        () => c.read(recommendationsProvider.notifier).add(actor: c.read(usersProvider.notifier).byId('u_rani'), childId: 'c_abiyu', body: 'x'),
        throwsA(isA<AccessDenied>()),
      );
      c.read(recommendationsProvider.notifier).add(actor: c.read(usersProvider.notifier).byId('u_sarah'), childId: 'c_abiyu', body: 'Tambah hati ayam 2x seminggu.');
      await tester.pumpAndSettle();
      expect(find.text('Tambah hati ayam 2x seminggu.'), findsOneWidget);
    });
  });

  group('Perbaikan dokumen STR', () {
    testWidgets('akun revisi melihat catatan admin; unggah ulang → menunggu', (tester) async {
      final c = await pumpApp(tester, loginAs: 'u_dewi');
      expect(find.text('Perbaiki dokumen STR'), findsOneWidget);
      expect(find.textContaining('Nomor STR pada dokumen belum terbaca jelas'), findsOneWidget);
      final users = c.read(usersProvider.notifier);
      await users.uploadStrDocument(
        me: users.byId('u_dewi'),
        file: PickedBytes(bytes: Uint8List.fromList([1, 2]), name: 'str_baru.pdf', mime: 'application/pdf'),
      );
      await tester.pumpAndSettle();
      expect(users.byId('u_dewi').strStatus, 'pending');
      expect(find.text('Menunggu verifikasi'), findsOneWidget);
      expect(find.text('Dokumen diterima'), findsOneWidget);
    });

    test('hanya admin yang meminta perbaikan; verifikasi menghapus catatan', () {
      final c = ProviderContainer();
      addTearDown(c.dispose);
      final users = c.read(usersProvider.notifier);
      expect(() => users.requestStrRevision(actor: users.byId('u_sarah'), userId: 'u_candra', note: 'x'), throwsA(isA<AccessDenied>()));
      users.requestStrRevision(actor: users.byId('u_admin'), userId: 'u_candra', note: 'Dokumen terpotong.');
      expect(users.byId('u_candra').strStatus, 'revision');
      users.verifyHealthWorker(actor: users.byId('u_admin'), userId: 'u_candra');
      expect(users.byId('u_candra').strStatus, 'verified');
      expect(users.byId('u_candra').strReviewNote, isNull);
    });
  });

  group('Alur UI tenaga kesehatan', () {
    testWidgets('dashboard → filter posyandu → cari anak → detail', (tester) async {
      final c = await pumpApp(tester, loginAs: 'u_sarah');
      expect(find.text('Pemantauan Stunting'), findsOneWidget);
      expect(find.text('Total anak'), findsOneWidget);
      final total = c.read(nakesRowsProvider).length;
      expect(find.text('$total'), findsWidgets);

      await tester.tap(find.text('Wilayah / Semua posyandu'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Semua posyandu').last);
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('Posyandu Mawar').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Terapkan filter'));
      await tester.pumpAndSettle();
      expect(c.read(nakesPosyanduProvider), 'Posyandu Mawar');
      expect(c.read(nakesRowsProvider).every((r) => r.child.posyandu == 'Posyandu Mawar'), isTrue);

      c.read(nakesPosyanduProvider.notifier).set(null);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cari nama anak atau orang tua'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, 'rani');
      await tester.pumpAndSettle();
      expect(find.text('2 anak ditemukan'), findsOneWidget, reason: 'cari nama orang tua');
      await tester.tap(find.text('Lihat detail').first);
      await tester.pumpAndSettle();
      expect(find.text('Orang tua: Rani Lestari'), findsOneWidget);
      expect(find.text('Grafik pertumbuhan'), findsOneWidget);
    });

    testWidgets('jadwalkan konsultasi → selesaikan dengan catatan', (tester) async {
      final c = await pumpApp(tester, loginAs: 'u_sarah');
      await tester.tap(find.text('Konsultasi'));
      await tester.pumpAndSettle();
      expect(find.text('Konsultasi Online'), findsOneWidget);
      expect(find.text('Alya Putri'), findsNothing);
      final before = c.read(appointmentsProvider).length;
      await tester.tap(find.text('Jadwalkan konsultasi'));
      await tester.pumpAndSettle();
      expect(find.text('Jadwalkan Konsultasi'), findsOneWidget);
      await tester.tap(find.text('Simpan jadwal'));
      await tester.pumpAndSettle();
      expect(c.read(appointmentsProvider).length, before + 1);
      final added = c.read(appointmentsProvider).last;
      expect(added.kind, VisitKind.video);
      expect(added.status, VisitStatus.terjadwal);

      final notesBefore = c.read(consultNotesProvider).length;
      await tester.tap(find.text('Selesaikan & tambah catatan').first);
      await tester.pumpAndSettle();
      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), 'Evaluasi MPASI');
      await tester.enterText(fields.at(1), 'Asupan protein masih kurang.');
      await tester.enterText(fields.at(2), 'Kontrol 2 minggu lagi.');
      await tester.tap(find.text('Simpan & selesaikan sesi'));
      await tester.pumpAndSettle();
      expect(c.read(consultNotesProvider).length, notesBefore + 1);
      final done = c.read(appointmentsProvider).where((a) => a.status == VisitStatus.selesai);
      expect(done, isNotEmpty);
    });

    testWidgets('pesan: buka percakapan dari detail anak dan kirim', (tester) async {
      final c = await pumpApp(tester, loginAs: 'u_rina');
      // Rina belum punya percakapan; nakes boleh membuka percakapan dengan orang tua (v0.7).
      expect(c.read(consultProvider).where((t) => t.doctorId == 'u_rina'), isEmpty);
      await tester.tap(find.text('Lihat semua anak binaan'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Lihat detail').first);
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Buka pesan orang tua'));
      await tester.tap(find.text('Buka pesan orang tua'));
      await tester.pumpAndSettle();
      expect(find.text('Belum ada pesan. Mulai percakapan dengan orang tua.'), findsOneWidget);
      await tester.enterText(find.byType(TextField).last, 'Halo Bu, saya ahli gizi posyandu.');
      await tester.tap(find.byTooltip('Kirim pesan'));
      await tester.pumpAndSettle();
      expect(find.text('Halo Bu, saya ahli gizi posyandu.'), findsOneWidget);
      expect(c.read(consultProvider).where((t) => t.doctorId == 'u_rina'), hasLength(1));
    });

    testWidgets('menu: ekspor, jadwal kontrol, antrean, keluar', (tester) async {
      final c = await pumpApp(tester, loginAs: 'u_sarah');
      await tester.tap(find.text('Menu'));
      await tester.pumpAndSettle();
      for (final item in ['Data Baduta', 'Rekomendasi Gizi', 'Jadwal Kontrol', 'Video Edukasi', 'Antrian Panggilan', 'Ekspor Rekap']) {
        expect(find.text(item), findsOneWidget);
      }
      await tester.tap(find.text('Ekspor Rekap'));
      await tester.pumpAndSettle();
      expect(find.textContaining('${c.read(nakesRowsProvider).length} baduta'), findsOneWidget);
      await tester.tap(find.byTooltip('Kembali'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Jadwal Kontrol'));
      await tester.pumpAndSettle();
      expect(find.text('Abiyu'), findsOneWidget, reason: 'jadwal kontrol contoh');
      expect(find.text('Ubah jadwal'), findsOneWidget);
      await tester.tap(find.byTooltip('Kembali'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Antrian Panggilan'));
      await tester.pumpAndSettle();
      expect(find.text('Alya'), findsOneWidget, reason: 'video call contoh terjadwal');
      await tester.tap(find.byTooltip('Kembali'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Keluar'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Keluar').last);
      await tester.pumpAndSettle();
      expect(c.read(currentUserProvider), isNull);
    });
  });
}
