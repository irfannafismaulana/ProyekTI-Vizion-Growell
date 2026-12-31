import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:growell/app.dart';
import 'package:growell/data/content.dart';
import 'package:growell/models.dart';
import 'package:growell/state/providers.dart';
import 'package:growell/ui/education_pages.dart';

void main() {
  group('Konten edukasi', () {
    test('12 artikel dan 8 reels dengan id unik', () {
      expect(articles, hasLength(12));
      expect(reels, hasLength(8));
      expect(articles.map((a) => a.id).toSet(), hasLength(articles.length));
      expect(reels.map((r) => r.id).toSet(), hasLength(reels.length));
    });

    test('setiap artikel punya kategori, sasaran, dan sumber https', () {
      for (final a in articles) {
        expect(a.category, isNot('Edukasi'), reason: a.id);
        expect(a.audience, isNotEmpty, reason: a.id);
        expect(a.sources, isNotEmpty, reason: '${a.id} wajib mencantumkan sumber');
        for (final s in a.sources) {
          expect(s.url, startsWith('https://'), reason: a.id);
        }
      }
    });

    test('berkas sampul dan video yang dirujuk ada di assets', () {
      for (final path in [
        for (final a in articles) ?a.cover,
        for (final r in reels) ...[?r.cover, ?r.image, ?r.videoAsset],
      ]) {
        expect(File(path).existsSync(), isTrue, reason: path);
      }
    });

    test('reels merujuk artikel yang ada dan menjangkau orang tua serta remaja', () {
      final ids = articles.map((a) => a.id).toSet();
      for (final r in reels) {
        if (r.articleId != null) expect(ids, contains(r.articleId), reason: r.id);
      }
      expect(reels.where((r) => r.audience.contains(Role.parent)), isNotEmpty);
      expect(reels.where((r) => r.audience.contains(Role.teen)), isNotEmpty);
      expect(reels.where((r) => r.videoAsset != null), hasLength(3));
    });

    test('isi artikel terurai menjadi subjudul, poin, dan sorotan', () {
      final a1 = articles.firstWhere((a) => a.id == 'a1');
      final blocks = ArticleBody.parse(a1.body);
      expect(blocks.length, greaterThan(5));
    });
  });

  testWidgets('halaman artikel menampilkan sumber dan catatan edukasi', (tester) async {
    tester.view.physicalSize = const Size(440, 4000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final c = ProviderContainer();
    addTearDown(c.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(container: c, child: const GrowellApp()));
    await tester.pumpAndSettle();
    c.read(sessionProvider.notifier).loginAs('u_rani');
    await tester.pumpAndSettle();
    c.read(routerProvider).go('/article/a9');
    await tester.pumpAndSettle();
    expect(find.text('Imunisasi rutin lengkap: jadwal 0–18 bulan'), findsOneWidget);
    expect(find.text('Sumber'), findsOneWidget);
    expect(find.textContaining('bukan pengganti pemeriksaan'), findsOneWidget);
  });

  testWidgets('daftar artikel bisa disaring per kategori', (tester) async {
    tester.view.physicalSize = const Size(440, 4000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final c = ProviderContainer();
    addTearDown(c.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(container: c, child: const GrowellApp()));
    await tester.pumpAndSettle();
    c.read(sessionProvider.notifier).loginAs('u_dina');
    await tester.pumpAndSettle();
    c.read(routerProvider).go('/articles');
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ChoiceChip, 'Remaja'));
    await tester.pumpAndSettle();
    expect(find.text('Anemia pada remaja putri dan tablet tambah darah'), findsOneWidget);
    expect(find.text('Imunisasi rutin lengkap: jadwal 0–18 bulan'), findsNothing, reason: 'artikel orang tua tidak tampil untuk remaja');
  });
}
