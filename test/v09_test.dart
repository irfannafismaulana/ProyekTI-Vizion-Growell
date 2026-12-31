import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:growell/app.dart';
import 'package:growell/config.dart';
import 'package:growell/data/seed.dart';
import 'package:growell/models.dart';
import 'package:growell/state/providers.dart';
import 'package:growell/ui/legal/legal_pages.dart' show roleConsentText;
import 'package:growell/ui/theme/tokens.dart' show GwColors;
import 'package:growell/ui/widgets/widgets.dart' show callRoomUrl;

void main() {
  Future<ProviderContainer> pumpApp(WidgetTester tester, {String? loginAs}) async {
    tester.view.physicalSize = const Size(440, 2600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final c = ProviderContainer();
    addTearDown(c.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(container: c, child: const GrowellApp()));
    await tester.pumpAndSettle();
    if (loginAs != null) {
      c.read(sessionProvider.notifier).loginAs(loginAs);
      await tester.pumpAndSettle();
    }
    return c;
  }

  group('Persetujuan privasi (v0.9)', () {
    testWidgets('akun baru wajib menyetujui dua pernyataan sebelum memakai aplikasi', (tester) async {
      final c = await pumpApp(tester);
      final u = c.read(usersProvider.notifier).register(name: 'Ibu Uji', email: 'ibu@demo.id', password: 'rahasia123', role: Role.parent);
      c.read(sessionProvider.notifier).loginAs(u.id);
      await tester.pumpAndSettle();
      expect(find.text('Sebelum mulai'), findsOneWidget);
      // Coba buka halaman lain: tetap dialihkan ke persetujuan.
      c.read(routerProvider).go('/app');
      await tester.pumpAndSettle();
      expect(find.text('Sebelum mulai'), findsOneWidget);

      final btn = find.widgetWithText(FilledButton, 'Setuju dan lanjutkan');
      expect(tester.widget<FilledButton>(btn).onPressed, isNull, reason: 'belum dicentang');
      await tester.tap(find.byType(Checkbox).first);
      await tester.pump();
      expect(tester.widget<FilledButton>(btn).onPressed, isNull, reason: 'baru satu centang');
      await tester.tap(find.byType(Checkbox).last);
      await tester.pump();
      await tester.tap(btn);
      await tester.pumpAndSettle();
      final me = c.read(currentUserProvider)!;
      expect(me.consentVersion, consentVersion);
      expect(me.consentAt, isNotNull);
      expect(find.text('Selamat Datang!'), findsOneWidget);
    });

    testWidgets('pernyataan menyesuaikan peran', (tester) async {
      final c = await pumpApp(tester);
      final u = c.read(usersProvider.notifier).register(name: 'Remaja Uji', email: 'remaja@demo.id', password: 'rahasia123', role: Role.teen);
      c.read(sessionProvider.notifier).loginAs(u.id);
      await tester.pumpAndSettle();
      expect(find.textContaining('berusia 18 tahun ke atas'), findsOneWidget);
    });

    testWidgets('menolak persetujuan = keluar', (tester) async {
      final c = await pumpApp(tester);
      final u = c.read(usersProvider.notifier).register(name: 'Ibu Tolak', email: 'tolak@demo.id', password: 'rahasia123', role: Role.parent);
      c.read(sessionProvider.notifier).loginAs(u.id);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Tidak setuju, keluar'));
      await tester.pumpAndSettle();
      expect(c.read(currentUserProvider), isNull);
    });

    testWidgets('halaman daftar: teks persetujuan terbaca di kartu putih (v0.9.1)', (tester) async {
      final c = await pumpApp(tester);
      c.read(routerProvider).go('/register');
      await tester.pumpAndSettle();
      expect(find.byType(Checkbox), findsNWidgets(2));
      for (final box in tester.widgetList<Checkbox>(find.byType(Checkbox))) {
        expect(box.side!.color, isNot(GwColors.surface), reason: 'kotak centang harus terlihat di kartu putih');
      }
      final statement = tester.widget<Text>(find.text(roleConsentText(Role.parent)));
      expect(statement.style!.color, GwColors.textPrimary);
    });

    testWidgets('Kebijakan Privasi & Syarat bisa dibuka tanpa login', (tester) async {
      final c = await pumpApp(tester);
      c.read(routerProvider).go('/privacy');
      await tester.pumpAndSettle();
      expect(find.text('Kebijakan Privasi'), findsOneWidget);
      expect(find.text('Data yang kami kumpulkan'), findsOneWidget);
      c.read(routerProvider).go('/terms');
      await tester.pumpAndSettle();
      expect(find.text('Syarat Penggunaan'), findsOneWidget);
    });

    testWidgets('halaman daftar menolak bila persetujuan belum dicentang', (tester) async {
      final c = await pumpApp(tester);
      c.read(routerProvider).go('/register');
      await tester.pumpAndSettle();
      expect(find.text('Kebijakan Privasi'), findsOneWidget);
      expect(find.textContaining('orang tua atau wali sah'), findsOneWidget);
    });

    testWidgets('Pengaturan menautkan dokumen & tombol hapus akun', (tester) async {
      await pumpApp(tester, loginAs: 'u_rani');
      await tester.tap(find.bySemanticsLabel('Profil'));
      await tester.pumpAndSettle();
      expect(find.text('Kebijakan Privasi'), findsOneWidget);
      expect(find.text('Syarat Penggunaan'), findsOneWidget);
      expect(find.textContaining('Disetujui'), findsOneWidget);
      expect(find.text('Hapus akun'), findsOneWidget);
    });
  });

  group('Hapus akun (v0.9)', () {
    test('menghapus akun beserta anak, lalu keluar; admin tidak bisa', () async {
      final c = ProviderContainer();
      addTearDown(c.dispose);
      c.read(sessionProvider.notifier).loginAs('u_rani');
      final users = c.read(usersProvider.notifier);
      await users.deleteAccount(users.byId('u_rani'));
      expect(c.read(usersProvider).any((u) => u.id == 'u_rani'), isFalse);
      expect(c.read(childrenProvider).any((k) => k.parentId == 'u_rani'), isFalse);
      expect(c.read(currentUserProvider), isNull);
      await expectLater(users.deleteAccount(users.byId('u_admin')), throwsA(isA<AccessDenied>()));
    });
  });

  group('Reels: komentar & jumlah suka (v0.9)', () {
    test('komentar: tulis, batas panjang, hapus milik sendiri; moderasi nakes', () async {
      final c = ProviderContainer();
      addTearDown(c.dispose);
      final users = c.read(usersProvider.notifier);
      final n = c.read(reelCommentsProvider.notifier);
      await n.load('r_mpasi');
      await n.add(me: users.byId('u_rani'), reelId: 'r_mpasi', text: '  Terima kasih, sangat membantu  ');
      final list = c.read(reelCommentsProvider)['r_mpasi']!;
      expect(list.single.body, 'Terima kasih, sangat membantu');
      expect(list.single.authorName, 'Rani Lestari');
      await expectLater(n.add(me: users.byId('u_rani'), reelId: 'r_mpasi', text: '   '), throwsA(isA<ArgumentError>()));
      await expectLater(n.add(me: users.byId('u_rani'), reelId: 'r_mpasi', text: 'x' * 501), throwsA(isA<ArgumentError>()));
      await expectLater(n.add(me: users.byId('u_admin'), reelId: 'r_mpasi', text: 'halo'), throwsA(isA<AccessDenied>()));
      await expectLater(n.remove(me: users.byId('u_fitri'), c: list.single), throwsA(isA<AccessDenied>()));
      await n.remove(me: users.byId('u_sarah'), c: list.single);
      expect(c.read(reelCommentsProvider)['r_mpasi'], isEmpty);
    });

    test('jumlah suka & komentar dihitung dari data, bukan angka contoh', () async {
      final c = ProviderContainer();
      addTearDown(c.dispose);
      expect((await c.read(reelStatsProvider.future))['r_mpasi'], isNull);
      c.read(likesProvider.notifier).toggle('r_mpasi');
      await c.read(reelCommentsProvider.notifier).add(me: c.read(usersProvider.notifier).byId('u_rani'), reelId: 'r_mpasi', text: 'Bagus');
      final s = (await c.read(reelStatsProvider.future))['r_mpasi']!;
      expect(s, (1, 1));
    });
  });

  group('Panggilan (v0.9)', () {
    test('ruang Jitsi: acak per panggilan, tetap per jadwal, mode suara tanpa kamera', () {
      final a = callRoomUrl(video: true), b = callRoomUrl(video: true);
      expect(a, startsWith('https://meet.jit.si/GrowellKonsultasi'));
      expect(a, isNot(b));
      expect(callRoomUrl(video: true, key: 'ap-uji_1'), 'https://meet.jit.si/GrowellKonsultasiapuji1');
      expect(callRoomUrl(video: false, key: 'ap1'), endsWith('#config.startWithVideoMuted=true'));
    });

    testWidgets('halaman panggilan tidak lagi berpura-pura tersambung', (tester) async {
      final c = await pumpApp(tester, loginAs: 'u_rani');
      c.read(routerProvider).push('/call/u_sarah?video=1');
      await tester.pumpAndSettle();
      expect(find.text('Mulai video call'), findsOneWidget);
      expect(find.textContaining('Jitsi Meet'), findsOneWidget);
      expect(find.textContaining('Memanggil'), findsNothing);
      expect(find.textContaining('Terhubung'), findsNothing);
    });
  });

  group('Notifikasi diketuk membuka halamannya (v0.9.2)', () {
    testWidgets('aplikasi sudah terbuka; ketukan kedua tidak menumpuk halaman', (tester) async {
      final c = await pumpApp(tester, loginAs: 'u_rani');
      final router = c.read(routerProvider);
      for (var i = 0; i < 2; i++) {
        c.read(pushRouteProvider.notifier).open('/notifications');
        await tester.pumpAndSettle();
        expect(router.state.uri.path, '/notifications');
        expect(c.read(pushRouteProvider), isNull);
      }
      router.pop();
      await tester.pumpAndSettle();
      expect(router.state.uri.path, '/app');
    });

    testWidgets('aplikasi dibuka dari notifikasi (rute terisi sebelum tampilan siap)', (tester) async {
      final c = ProviderContainer();
      addTearDown(c.dispose);
      c.read(sessionProvider.notifier).loginAs('u_rani');
      c.read(pushRouteProvider.notifier).open('/notifications');
      await tester.pumpWidget(UncontrolledProviderScope(container: c, child: const GrowellApp()));
      await tester.pumpAndSettle();
      expect(c.read(routerProvider).state.uri.path, '/notifications');
    });

    testWidgets('halaman peran lain dan pengguna yang sudah keluar tetap ditolak', (tester) async {
      final c = await pumpApp(tester, loginAs: 'u_rani');
      c.read(pushRouteProvider.notifier).open('/admin');
      await tester.pumpAndSettle();
      expect(c.read(routerProvider).state.uri.path, '/app');
      c.read(sessionProvider.notifier).forget();
      await tester.pumpAndSettle();
      c.read(pushRouteProvider.notifier).open('/notifications');
      await tester.pumpAndSettle();
      expect(c.read(routerProvider).state.uri.path, '/login');
    });
  });

  group('Tidak ada sisa "khusus uji" (v0.9)', () {
    test('build standar = rilis', () {
      expect(demoBuild, isFalse);
      expect(appVersion, '0.9.3');
    });

    test('data contoh tanpa label "Contoh" dan tanpa pemain bot di papan skor', () {
      for (final u in seedUsers) {
        expect('${u.workplace} ${u.strNumber}', isNot(contains('Contoh')));
        expect('${u.strNumber}', isNot(contains('CONTOH')));
      }
      expect(seedLeaderboard.keys.where((k) => k.startsWith('Bot')), isEmpty);
    });
  });
}
