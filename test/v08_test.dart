import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:growell/app.dart';
import 'package:growell/core/status.dart';
import 'package:growell/core/zscore.dart';
import 'package:growell/ui/home_pages.dart' show notificationsProvider;
import 'package:growell/ui/nakes/nakes_data.dart';
import 'package:growell/ui/widgets/widgets.dart' show GrowthWarnings;
import 'package:growell/state/providers.dart';
import 'package:growell/ui/home/parent_home.dart' show greeting;
import 'package:growell/util/files.dart';

// Piksel PNG 1x1 (tidak perlu didekode; cukup sebagai isi berkas).
final _png = Uint8List.fromList([0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, 1, 2, 3, 4]);
PickedBytes _photo([String name = 'foto.png', Uint8List? bytes]) => PickedBytes(bytes: bytes ?? _png, name: name, mime: 'image/png');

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

  group('Foto profil (v0.8)', () {
    test('orang tua mengganti dan menghapus foto profil sendiri', () async {
      final c = ProviderContainer();
      addTearDown(c.dispose);
      final users = c.read(usersProvider.notifier);
      await users.setAvatar(me: users.byId('u_rani'), file: _photo());
      final path = users.byId('u_rani').avatarPath;
      expect(path, startsWith('u/u_rani/'));
      expect(path, endsWith('.png'));
      expect(c.read(localPhotosProvider)[path], isNotNull);

      await users.setAvatar(me: users.byId('u_rani'));
      expect(users.byId('u_rani').avatarPath, isNull);
    });

    test('nakes juga bisa memasang foto (tampil di Konsultasi orang tua)', () async {
      final c = ProviderContainer();
      addTearDown(c.dispose);
      final users = c.read(usersProvider.notifier);
      await users.setAvatar(me: users.byId('u_sarah'), file: _photo('sarah.jpg'));
      expect(users.byId('u_sarah').avatarPath, matches(RegExp(r'^u/u_sarah/\d+\.jpg$')));
    });

    test('foto anak hanya bisa diganti orang tuanya', () async {
      final c = ProviderContainer();
      addTearDown(c.dispose);
      final users = c.read(usersProvider.notifier);
      final kids = c.read(childrenProvider.notifier);
      await kids.setPhoto(me: users.byId('u_rani'), childId: 'c_abiyu', file: _photo());
      expect(kids.byId('c_abiyu').photoPath, startsWith('c/c_abiyu/'));
      await expectLater(
        kids.setPhoto(me: users.byId('u_fitri'), childId: 'c_abiyu', file: _photo()),
        throwsA(isA<AccessDenied>()),
      );
      await kids.setPhoto(me: users.byId('u_rani'), childId: 'c_abiyu');
      expect(kids.byId('c_abiyu').photoPath, isNull);
    });

    test('validasi foto: format dan ukuran', () {
      expect(validatePhoto(_photo('dok.pdf').copyWithMime('application/pdf')), contains('JPG, PNG, atau WEBP'));
      expect(validatePhoto(_photo('besar.jpg', Uint8List(photoMaxBytes + 1))), contains('3 MB'));
      expect(validatePhoto(_photo('kosong.png', Uint8List(0))), contains('kosong'));
      expect(validatePhoto(_photo()), isNull);
    });
  });

  group('Akun (v0.8)', () {
    test('ganti kata sandi: sandi lama wajib benar, baru minimal 8 karakter', () async {
      final c = ProviderContainer();
      addTearDown(c.dispose);
      final users = c.read(usersProvider.notifier);
      final rani = users.byId('u_rani');
      await expectLater(users.changePassword(me: rani, current: 'salah', next: 'sandibaru123'), throwsA(isA<ArgumentError>()));
      await expectLater(users.changePassword(me: rani, current: rani.password, next: 'pendek'), throwsA(isA<ArgumentError>()));
      await users.changePassword(me: rani, current: rani.password, next: 'sandibaru123');
      expect(await c.read(sessionProvider.notifier).login('rani@demo.id', 'sandibaru123'), isNull);
    });

    test('ubah data diri: nama wajib, nakes wajib tempat praktik', () async {
      final c = ProviderContainer();
      addTearDown(c.dispose);
      final users = c.read(usersProvider.notifier);
      await users.updateProfile(me: users.byId('u_rani'), name: '  Rani Lestari Putri ');
      expect(users.byId('u_rani').name, 'Rani Lestari Putri');
      await expectLater(users.updateProfile(me: users.byId('u_rani'), name: 'R'), throwsA(isA<ArgumentError>()));
      await expectLater(users.updateProfile(me: users.byId('u_sarah'), name: 'dr. Sarah', workplace: ' '), throwsA(isA<ArgumentError>()));
      await users.updateProfile(me: users.byId('u_sarah'), name: 'dr. Sarah Wijaya, Sp.A', workplace: 'Puskesmas Kalideres');
      expect(users.byId('u_sarah').workplace, 'Puskesmas Kalideres');
    });
  });


  group('Peringatan gizi lebih & obesitas (v0.8)', () {
    test('batas BB/TB: > +2 gizi lebih, > +3 obesitas (tepat +2,00 / +3,00 belum)', () {
      expect(isOverweightRisk(2.0), isFalse);
      expect(isOverweightRisk(2.01), isTrue);
      expect(isObese(3.0), isFalse);
      expect(isObese(3.01), isTrue);
      expect(isOverweightRisk(null), isFalse);
      expect(classify(Indicator.weightForHeight, 3.2).label, 'Obesitas');
      expect(classify(Indicator.weightForHeight, 2.5).label, 'Gizi lebih');
    });

    test('anak contoh Gilang: obesitas, status merah, kategori nakes sendiri', () {
      final c = ProviderContainer();
      addTearDown(c.dispose);
      final last = c.read(childMeasurementsProvider('c_gilang')).last;
      expect(last.result.obese, isTrue);
      expect(last.result.stuntingRisk, isFalse);
      expect(headlineIndicator(last.result), Indicator.weightForHeight);
      final info = statusOf(last.result);
      expect(info.status, GrowthStatus.lebih);
      expect(info.reasons.first, startsWith('obesitas'));

      c.read(sessionProvider.notifier).loginAs('u_sarah');
      final rows = c.read(nakesAllRowsProvider);
      final gilang = rows.firstWhere((r) => r.child.id == 'c_gilang');
      expect(gilang.status, 'Indikasi gizi lebih');
      final firstNonStunting = rows.firstWhere((r) => r.status != 'Indikasi stunting');
      expect(firstNonStunting.status, 'Indikasi gizi lebih', reason: 'prioritas setelah stunting');
    });

    testWidgets('kotak peringatan: stunting, gizi lebih, obesitas', (tester) async {
      Future<void> show(GrowthResult r) => tester.pumpWidget(MaterialApp(home: Scaffold(body: GrowthWarnings(result: r, onConsult: () {}))));
      await show(const GrowthResult(ageDays: 300, zHeightForAge: -0.5, zWeightForAge: 2.4, zWeightForHeight: 3.4));
      expect(find.text('Peringatan obesitas'), findsOneWidget);
      expect(find.text('Konsultasi sekarang'), findsOneWidget);
      await show(const GrowthResult(ageDays: 300, zHeightForAge: -0.5, zWeightForAge: 1.8, zWeightForHeight: 2.4));
      expect(find.text('Peringatan gizi lebih'), findsOneWidget);
      await show(const GrowthResult(ageDays: 300, zHeightForAge: -2.5, zWeightForAge: -1, zWeightForHeight: 0.2));
      expect(find.text('Peringatan risiko stunting'), findsOneWidget);
      await show(const GrowthResult(ageDays: 300, zHeightForAge: 0, zWeightForAge: 0, zWeightForHeight: 1.5));
      expect(find.textContaining('Peringatan'), findsNothing);
    });

    testWidgets('orang tua: beranda, notifikasi, dan halaman pertumbuhan menampilkan obesitas', (tester) async {
      final c = await pumpApp(tester, loginAs: 'u_wulan');
      c.read(selectedChildProvider.notifier).select('c_gilang');
      await tester.pumpAndSettle();
      expect(find.text('Obesitas'), findsOneWidget, reason: 'lencana kartu ukuran mengikuti BB/TB');
      expect(find.text('Berat menurut panjang badan (z-score WHO)'), findsOneWidget);
      expect(c.read(notificationsProvider).first.title, 'Peringatan obesitas: Gilang');

      c.read(routerProvider).push('/child/c_gilang');
      await tester.pumpAndSettle();
      expect(find.text('Peringatan obesitas'), findsOneWidget);
      expect(find.text('Konsultasi sekarang'), findsOneWidget);
    });
  });

  group('Tampilan v0.8', () {
    test('sapaan mengikuti jam', () {
      expect(greeting(DateTime(2026, 1, 1, 7)), 'Selamat pagi');
      expect(greeting(DateTime(2026, 1, 1, 12)), 'Selamat siang');
      expect(greeting(DateTime(2026, 1, 1, 16)), 'Selamat sore');
      expect(greeting(DateTime(2026, 1, 1, 21)), 'Selamat malam');
    });

    testWidgets('beranda: foto & nama orang tua di kepala, foto anak bisa diganti', (tester) async {
      await pumpApp(tester, loginAs: 'u_rani');
      expect(find.text('Rani'), findsOneWidget);
      expect(find.byTooltip('Pengaturan'), findsOneWidget);
      expect(find.byTooltip('Ganti foto Abiyu'), findsOneWidget);
      expect(find.textContaining('simulasi'), findsNothing);

      await tester.tap(find.byTooltip('Ganti foto Abiyu'));
      await tester.pumpAndSettle();
      expect(find.text('Foto Abiyu'), findsOneWidget);
      expect(find.text('Ambil foto'), findsOneWidget);
      expect(find.text('Pilih dari galeri'), findsOneWidget);
      expect(find.text('Hapus foto'), findsNothing, reason: 'belum ada foto');
    });

    testWidgets('tab Profil orang tua = Pengaturan', (tester) async {
      await pumpApp(tester, loginAs: 'u_rani');
      await tester.tap(find.bySemanticsLabel('Profil'));
      await tester.pumpAndSettle();
      expect(find.text('Pengaturan'), findsOneWidget);
      expect(find.text('Data anak'), findsOneWidget);
      expect(find.text('Ganti kata sandi'), findsOneWidget);
      expect(find.text('Pengingat jadwal'), findsOneWidget);
      expect(find.text('Growell versi 0.8.0'), findsOneWidget);
      expect(find.textContaining('prototype'), findsNothing);

      await tester.tap(find.text('Ganti kata sandi'));
      await tester.pumpAndSettle();
      expect(find.text('Kata sandi lama'), findsOneWidget);
    });

    testWidgets('nakes membuka Pengaturan dari menu', (tester) async {
      await pumpApp(tester, loginAs: 'u_sarah');
      await tester.tap(find.text('Menu'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Pengaturan'));
      await tester.pumpAndSettle();
      expect(find.text('Ganti foto profil'), findsNothing);
      expect(find.byTooltip('Ganti foto profil'), findsOneWidget);
      expect(find.textContaining('STR'), findsWidgets);
      expect(find.text('Data anak'), findsNothing);
    });
  });
}

extension on PickedBytes {
  PickedBytes copyWithMime(String mime) => PickedBytes(bytes: bytes, name: name, mime: mime);
}
