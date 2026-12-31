import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:growell/app.dart';
import 'package:growell/core/quiz_rules.dart';
import 'package:growell/models.dart';
import 'package:growell/state/providers.dart';
import 'package:growell/state/quiz_engine.dart';

void main() {
  testWidgets('Login lewat formulir membuka menu sesuai hak akses peran', (tester) async {
    tester.view.physicalSize = const Size(430, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const ProviderScope(child: GrowellApp()));
    await tester.pumpAndSettle();
    expect(find.text('Masuk ke Growell'), findsOneWidget);

    expect(find.text('Coba dengan akun demo'), findsNothing, reason: 'tidak ada jalan pintas akun demo');

    await masukLewatForm(tester, 'dina@demo.id');
    expect(find.text('Halo, Dina 👋'), findsOneWidget);
    expect(find.text('Konsultasi'), findsNothing, reason: 'remaja tidak punya menu konsultasi');
    expect(find.text('Kuis'), findsOneWidget);
  });

  testWidgets('Nakes belum terverifikasi diarahkan ke halaman menunggu verifikasi', (tester) async {
    tester.view.physicalSize = const Size(430, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const ProviderScope(child: GrowellApp()));
    await tester.pumpAndSettle();
    await masukLewatForm(tester, 'candra@demo.id');
    expect(find.text('Menunggu verifikasi'), findsWidgets);
    expect(find.text('Dokumen STR belum diunggah'), findsOneWidget);
  });

  testWidgets('TC-04 (simulasi lokal): satu permainan kuis penuh', (tester) async {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    final users = c.read(usersProvider.notifier);
    final engine = c.read(quizProvider.notifier);
    final me = users.byId('u_rani');
    final before = c.read(leaderboardProvider)[me.name] ?? 0;

    expect(await engine.createRoom(me: me, settings: const QuizSettings(difficulty: Difficulty.mudah, category: QuizCategory.orangTua, questionCount: 5, secondsPerQuestion: 10)), isNull);
    var s = c.read(quizProvider)!;
    expect(s.code, hasLength(6));
    expect(await engine.start(), isNotNull, reason: 'belum ada pemain lain, minimal 2 pemain');

    await tester.pump(const Duration(milliseconds: 1300)); // bot pertama bergabung
    expect(c.read(quizProvider)!.players.length, greaterThanOrEqualTo(2));
    expect(await engine.start(), isNull);

    s = c.read(quizProvider)!;
    expect(s.phase, QuizPhase.question);
    expect(s.questions.every((q) => q.category == QuizCategory.orangTua), isTrue);

    for (var i = 0; i < 5; i++) {
      final q = c.read(quizProvider)!.current!;
      engine.answer(q.answer); // jawab benar segera
      // waktu habis atau semua menjawab → papan skor langsung dihitung
      for (var t = 0; t < 120 && c.read(quizProvider)!.phase == QuizPhase.question; t++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(c.read(quizProvider)!.phase, QuizPhase.reveal);
      expect(c.read(quizProvider)!.me.lastPoints, greaterThan(500), reason: 'benar + bonus kecepatan');
      await tester.pump(const Duration(milliseconds: 3600));
    }
    s = c.read(quizProvider)!;
    expect(s.phase, QuizPhase.finished);
    expect(s.me.correct, 5);
    expect(c.read(leaderboardProvider)[me.name], before + s.me.score);
    expect(c.read(badgesProvider)[me.id], contains('Jagoan Gizi'));
    engine.leave();
  });

  test('Pengukuran: tanggal masa depan & nilai tidak wajar ditolak (ER-6.2)', () {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    final child = c.read(childrenProvider.notifier).byId('c_alya');
    final m = c.read(measurementsProvider.notifier);
    expect(() => m.add(child: child, date: DateTime.now().add(const Duration(days: 2)), weightKg: 8, heightCm: 70), throwsArgumentError);
    expect(() => m.add(child: child, date: DateTime.now(), weightKg: 80, heightCm: 70), throwsArgumentError);
    expect(() => m.add(child: child, date: DateTime.now(), weightKg: 8, heightCm: 7), throwsArgumentError);
    expect(m.add(child: child, date: DateTime.now(), weightKg: 8.2, heightCm: 70.5).result.stuntingRisk, isFalse);
  });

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

  testWidgets('Beranda orang tua v2 (kartu ukuran, tugas harian, jadwal, ringkasan)', (tester) async {
    await pumpApp(tester, loginAs: 'u_rani');
    expect(find.text('Abiyu'), findsWidgets);
    expect(find.textContaining('Ukuran terakhir'), findsOneWidget);
    expect(find.text('Panjang menurut umur (z-score WHO)'), findsOneWidget);
    expect(find.text('Hari ini untuk Abiyu'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('Kontrol ke dokter pada')), findsOneWidget);
    expect(find.text('Ringkasan Tumbuh Kembang'), findsOneWidget);
    expect(find.text('Asisten Ahli Gizi'), findsOneWidget);

    // Ganti anak lewat header.
    await tester.tap(find.bySemanticsLabel(RegExp('^Ganti anak')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Alya'));
    await tester.pumpAndSettle();
    expect(find.text('Hari ini untuk Alya'), findsOneWidget);

    await tester.tap(find.text('Ringkasan Tumbuh Kembang'));
    await tester.pumpAndSettle();
    expect(find.text('Detail Pertumbuhan'), findsOneWidget);
    expect(find.text('Data Detail Bulanan'), findsOneWidget);
  });

  testWidgets('Orang tua baru tanpa anak melihat Selamat Datang lalu Tambah Data Anak', (tester) async {
    final c = await pumpApp(tester);
    final u = c.read(usersProvider.notifier).register(name: 'Uji Baru', email: 'baru@demo.id', password: 'rahasia123', role: Role.parent);
    c.read(sessionProvider.notifier).loginAs(u.id);
    await tester.pumpAndSettle();
    expect(find.text('Sebelum mulai'), findsOneWidget, reason: 'akun baru wajib menyetujui privasi lebih dulu');
    await c.read(usersProvider.notifier).acceptConsent(c.read(usersProvider.notifier).byId(u.id));
    c.read(routerProvider).go('/app');
    await tester.pumpAndSettle();
    expect(find.text('Selamat Datang!'), findsOneWidget);
    await tester.tap(find.text('Tambah Data Anak'));
    await tester.pumpAndSettle();
    expect(find.text('Simpan Anak'), findsOneWidget);
  });

  testWidgets('v0.7: lembar + hanya input manual (foto/AI dihapus)', (tester) async {
    final c = await pumpApp(tester, loginAs: 'u_rani');
    await tester.tap(find.byTooltip('Catat manual'));
    await tester.pumpAndSettle();
    expect(find.text('Catat untuk Abiyu'), findsOneWidget);
    expect(find.text('Makanan Anak'), findsOneWidget);
    expect(find.text('Tinggi & Berat Badan'), findsOneWidget);
    expect(find.textContaining('Foto'), findsNothing);
    expect(find.textContaining('simulasi AI'), findsNothing);
    // Rute foto makanan lama sudah tidak ada.
    expect(c.read(routerProvider).configuration.routes.whereType<GoRoute>().any((r) => r.path == '/child/:id/food'), isFalse);
  });
}

/// Masuk lewat formulir login, seperti pengguna sungguhan.
Future<void> masukLewatForm(WidgetTester tester, String email) async {
  await tester.enterText(find.byType(TextField).at(0), email);
  await tester.enterText(find.byType(TextField).at(1), 'demo123');
  await tester.ensureVisible(find.widgetWithText(FilledButton, 'Masuk'));
  await tester.tap(find.widgetWithText(FilledButton, 'Masuk'));
  await tester.pumpAndSettle();
}
