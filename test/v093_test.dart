import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:growell/app.dart';
import 'package:growell/models.dart';
import 'package:growell/state/providers.dart';
import 'package:growell/ui/consult/chat_parts.dart';
import 'package:growell/ui/home_pages.dart' show notificationsProvider;
import 'package:growell/util/files.dart';

final _png = PickedBytes(
  bytes: Uint8List.fromList(base64Decode('iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==')),
  name: 'foto.png',
  mime: 'image/png',
);

void main() {
  Future<ProviderContainer> pumpApp(WidgetTester tester, String loginAs) async {
    tester.view.physicalSize = const Size(440, 2600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final c = ProviderContainer();
    addTearDown(c.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(container: c, child: const GrowellApp()));
    await tester.pumpAndSettle();
    c.read(sessionProvider.notifier).loginAs(loginAs);
    await tester.pumpAndSettle();
    return c;
  }

  ProviderContainer container() {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    return c;
  }

  Child abiyu(ProviderContainer c) => c.read(childrenProvider.notifier).byId('c_abiyu');
  AppUser user(ProviderContainer c, String id) => c.read(usersProvider.notifier).byId(id);

  group('Ubah & hapus data anak (v0.9.3)', () {
    test('tanggal lahir baru menghitung ulang z-score semua pengukuran', () async {
      final c = container();
      final old = abiyu(c);
      final before = c.read(childMeasurementsProvider('c_abiyu'));
      final birth = old.birthDate.add(const Duration(days: 20)); // lebih muda → TB/U naik
      await c.read(childrenProvider.notifier).edit(
          me: user(c, 'u_rani'), childId: old.id, name: ' Abiyu Rizky ', sex: old.sex, birthDate: birth, posyandu: old.posyandu);
      final after = c.read(childMeasurementsProvider('c_abiyu'));
      expect(abiyu(c).name, 'Abiyu Rizky');
      expect(after.length, before.length);
      for (var i = 0; i < after.length; i++) {
        expect(after[i].result.ageDays, before[i].result.ageDays - 20);
        expect(after[i].result.zHeightForAge, greaterThan(before[i].result.zHeightForAge));
        expect(after[i].heightCm, before[i].heightCm);
      }
    });

    test('tanggal lahir yang bertentangan dengan riwayat ditolak tanpa mengubah apa pun', () async {
      final c = container();
      final old = abiyu(c);
      final ms = c.read(childMeasurementsProvider('c_abiyu'));
      Future<void> tryBirth(DateTime d) => c.read(childrenProvider.notifier).edit(
          me: user(c, 'u_rani'), childId: old.id, name: old.name, sex: old.sex, birthDate: d, posyandu: old.posyandu);
      await expectLater(tryBirth(ms.first.date.add(const Duration(days: 1))), throwsArgumentError);
      await expectLater(tryBirth(ms.last.date.subtract(const Duration(days: 800))), throwsArgumentError);
      expect(abiyu(c).birthDate, old.birthDate);
      expect(c.read(childMeasurementsProvider('c_abiyu')).map((m) => m.id), ms.map((m) => m.id));
    });

    test('hapus anak membersihkan datanya saja; orang tua lain ditolak', () async {
      final c = container();
      final notifier = c.read(childrenProvider.notifier);
      await expectLater(notifier.remove(me: user(c, 'u_fitri'), childId: 'c_abiyu'), throwsA(isA<AccessDenied>()));
      final others = c.read(measurementsProvider).where((m) => m.childId != 'c_abiyu').length;
      await notifier.remove(me: user(c, 'u_rani'), childId: 'c_abiyu');
      expect(c.read(childrenProvider).any((x) => x.id == 'c_abiyu'), isFalse);
      expect(c.read(measurementsProvider).length, others);
      expect(c.read(foodLogProvider).any((x) => x.childId == 'c_abiyu'), isFalse);
      expect(c.read(appointmentsProvider).any((x) => x.childId == 'c_abiyu'), isFalse);
    });

    testWidgets('layar: ubah nama, lalu hapus anak dari halaman pertumbuhannya', (tester) async {
      final c = await pumpApp(tester, 'u_rani');
      c.read(routerProvider).push('/child/c_abiyu');
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Ubah data anak'));
      await tester.pumpAndSettle();
      expect(find.text('Ubah Data Anak'), findsOneWidget);
      await tester.enterText(find.byType(TextField).first, 'Abiyu R');
      await tester.tap(find.text('Simpan Perubahan'));
      await tester.pumpAndSettle();
      expect(find.text('Pertumbuhan Abiyu R'), findsOneWidget);

      await tester.tap(find.byTooltip('Ubah data anak'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Hapus data anak'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Hapus permanen'));
      await tester.pumpAndSettle();
      expect(c.read(routerProvider).state.uri.path, '/app');
      expect(c.read(childrenProvider).any((x) => x.id == 'c_abiyu'), isFalse);
      expect(tester.takeException(), isNull);
    });
  });

  group('Perbaiki pengukuran lama (v0.9.3)', () {
    testWidgets('perbaiki dan hapus dari riwayat', (tester) async {
      final c = await pumpApp(tester, 'u_rani');
      c.read(routerProvider).push('/child/c_abiyu');
      await tester.pumpAndSettle();
      List<Measurement> ms() => c.read(childMeasurementsProvider('c_abiyu'));
      final before = ms();
      final target = before.first; // pengukuran paling lama = baris terbawah
      final menu = find.byWidgetPredicate((w) => w is PopupMenuButton);
      expect(menu, findsNWidgets(before.length));
      await tester.tap(menu.last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Perbaiki'));
      await tester.pumpAndSettle();
      expect(find.text('Perbaiki Pengukuran'), findsOneWidget);
      await tester.enterText(find.byType(TextField).at(1), '3,9');
      await tester.pump();
      await tester.tap(find.text('Simpan Data'));
      await tester.pumpAndSettle();
      expect(ms().length, before.length);
      expect(ms().first.weightKg, 3.9);
      expect(ms().first.date, target.date);
      expect(ms().first.heightCm, target.heightCm);
      Navigator.of(tester.element(find.text('Data Berhasil Disimpan!'))).pop();
      await tester.pumpAndSettle();

      await tester.tap(menu.last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Hapus'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Hapus'));
      await tester.pumpAndSettle();
      expect(ms().length, before.length - 1);
    });

    testWidgets('nakes tidak melihat tombol ubah atau hapus', (tester) async {
      final c = await pumpApp(tester, 'u_sarah');
      c.read(routerProvider).push('/nakes/child/c_abiyu');
      await tester.pumpAndSettle();
      expect(find.byTooltip('Ubah data anak'), findsNothing);
      expect(find.byWidgetPredicate((w) => w is PopupMenuButton), findsNothing);
      c.read(routerProvider).push('/child/c_abiyu/edit');
      await tester.pumpAndSettle();
      expect(find.text('Ubah Data Anak'), findsNothing);
    });
  });

  group('Chat (v0.9.3)', () {
    test('pesan belum dibaca dihitung per pihak dan hilang setelah dibuka', () {
      final c = container();
      final chat = c.read(consultProvider.notifier);
      ConsultThread t() => c.read(consultProvider).firstWhere((x) => x.id == 't_seed');
      expect(t().unreadFor('u_rani'), 0);
      chat.send(sender: user(c, 'u_sarah'), threadId: 't_seed', text: 'Bagaimana kabar Abiyu?');
      expect(t().unreadFor('u_rani'), 1);
      expect(t().unreadFor('u_sarah'), 0, reason: 'pesan sendiri tidak dihitung');
      chat.markRead(me: user(c, 'u_rani'), threadId: 't_seed');
      expect(t().unreadFor('u_rani'), 0);
    });

    test('foto: dikirim peserta saja, tipe berkas diperiksa', () async {
      final c = container();
      final chat = c.read(consultProvider.notifier);
      await chat.sendPhoto(sender: user(c, 'u_rani'), threadId: 't_seed', file: _png);
      final m = c.read(consultProvider).firstWhere((x) => x.id == 't_seed').messages.last;
      expect(m.imagePath, startsWith('t_seed/u_rani/'));
      expect(c.read(localPhotosProvider)[m.imagePath], isNotNull);
      await expectLater(chat.sendPhoto(sender: user(c, 'u_fitri'), threadId: 't_seed', file: _png), throwsA(isA<AccessDenied>()));
      final pdf = PickedBytes(bytes: _png.bytes, name: 'a.pdf', mime: 'application/pdf');
      await expectLater(chat.sendPhoto(sender: user(c, 'u_rani'), threadId: 't_seed', file: pdf), throwsArgumentError);
    });

    testWidgets('percakapan panjang terbuka di pesan terbaru dan mengikuti pesan baru', (tester) async {
      for (final (who, route) in [('u_rani', '/consult/t_seed'), ('u_sarah', '/consult/t_seed')]) {
        final c = await pumpApp(tester, who);
        tester.view.physicalSize = const Size(440, 900);
        final chat = c.read(consultProvider.notifier);
        for (var i = 0; i < 30; i++) {
          chat.send(sender: user(c, 'u_rani'), threadId: 't_seed', text: 'Pesan ke-$i');
        }
        c.read(routerProvider).push(route);
        await tester.pumpAndSettle();
        expect(find.text('Pesan ke-29').hitTestable(), findsOneWidget);
        chat.send(sender: user(c, 'u_sarah'), threadId: 't_seed', text: 'Balasan baru');
        await tester.pumpAndSettle();
        expect(find.text('Balasan baru').hitTestable(), findsOneWidget);
      }
    });

    testWidgets('layar: foto tampil, pesan sendiri dihapus dengan tekan lama', (tester) async {
      final c = await pumpApp(tester, 'u_rani');
      final chat = c.read(consultProvider.notifier);
      chat.send(sender: user(c, 'u_rani'), threadId: 't_seed', text: 'Salah kirim');
      await tester.runAsync(() => chat.sendPhoto(sender: user(c, 'u_sarah'), threadId: 't_seed', file: _png));
      await tester.pumpAndSettle();
      c.read(routerProvider).push('/consult/t_seed');
      await tester.pumpAndSettle();
      expect(find.byType(ChatPhoto), findsOneWidget);
      expect(find.byTooltip('Kirim foto'), findsOneWidget);
      expect(c.read(consultProvider).firstWhere((x) => x.id == 't_seed').unreadFor('u_rani'), 0, reason: 'terbaca saat dibuka');

      await tester.longPress(find.text('Salah kirim'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Hapus'));
      await tester.pumpAndSettle();
      expect(find.text('Salah kirim'), findsNothing);
      expect(find.text('Pesan ini telah dihapus'), findsOneWidget);
      final other = c.read(consultProvider).firstWhere((x) => x.id == 't_seed').messages.firstWhere((m) => m.senderId == 'u_sarah');
      await expectLater(chat.deleteMessage(me: user(c, 'u_rani'), threadId: 't_seed', message: other), throwsA(isA<AccessDenied>()));
    });
  });

  group('Admin & laporan (v0.9.3)', () {
    test('laporan komentar: sekali per orang, ditinjau admin', () async {
      final c = container();
      final session = c.read(sessionProvider.notifier);
      final comments = c.read(reelCommentsProvider.notifier);
      await comments.add(me: user(c, 'u_fitri'), reelId: 'r_mpasi', text: 'Bayi 3 bulan boleh madu');
      final k = c.read(reelCommentsProvider)['r_mpasi']!.single;
      final reports = c.read(reportedCommentsProvider.notifier);
      await reports.report(me: user(c, 'u_rani'), c: k, reason: ReportReason.salah);
      await expectLater(reports.report(me: user(c, 'u_rani'), c: k, reason: ReportReason.spam), throwsArgumentError);
      await expectLater(reports.report(me: user(c, 'u_fitri'), c: k, reason: ReportReason.spam), throwsArgumentError);
      session.loginAs('u_rani');
      expect(await c.read(reportedCommentsProvider.future), isEmpty, reason: 'selain admin tidak melihat laporan');
      session.loginAs('u_admin');
      final list = await c.read(reportedCommentsProvider.future);
      expect(list.single.reasons, [ReportReason.salah]);
      await reports.resolve(me: user(c, 'u_admin'), report: list.single, deleteComment: true);
      expect(c.read(reelCommentsProvider)['r_mpasi'], isEmpty);
      expect(await c.read(reportedCommentsProvider.future), isEmpty);
    });

    testWidgets('layar Kelola: cari pengguna, cabut verifikasi, tambah posyandu', (tester) async {
      final c = await pumpApp(tester, 'u_admin');
      await tester.tap(find.bySemanticsLabel('Kelola'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, 'sarah');
      await tester.pumpAndSettle();
      expect(find.textContaining('Sarah Wijaya'), findsOneWidget);
      await tester.tap(find.text('Cabut'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Cabut verifikasi'));
      await tester.pumpAndSettle();
      expect(user(c, 'u_sarah').verified, isFalse);
      expect(user(c, 'u_sarah').strStatus, 'revision');

      await tester.tap(find.text('Posyandu'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Tambah posyandu'));
      await tester.pumpAndSettle();
      await tester.enterText(find.widgetWithText(TextField, 'Nama posyandu'), 'Posyandu Anggrek');
      await tester.enterText(find.byType(TextField).last, 'Kel. Bandung');
      await tester.tap(find.text('Simpan'));
      await tester.pumpAndSettle();
      expect(c.read(posyanduProvider)['Posyandu Anggrek'], 'Kel. Bandung');
      expect(find.text('Posyandu Anggrek'), findsOneWidget);
      await expectLater(
          c.read(posyanduProvider.notifier).save(actor: user(c, 'u_rani'), name: 'Posyandu X', region: 'Kel. X'), throwsA(isA<AccessDenied>()));
    });
  });

  testWidgets('notifikasi nakes: sesi 24 jam ke depan & pesan yang belum dibalas', (tester) async {
    final c = await pumpApp(tester, 'u_sarah');
    final sarah = user(c, 'u_sarah');
    final notifier = c.read(appointmentsProvider.notifier);
    int events() => c.read(notificationsProvider).where((n) => n.route == '/app?tab=1').length;
    final base = events();
    final a = notifier.schedule(actor: sarah, childId: 'c_abiyu', date: DateTime.now().add(const Duration(hours: 5)), kind: VisitKind.telepon);
    expect(events(), base + 1);
    notifier.cancel(actor: sarah, id: a.id);
    expect(events(), base, reason: 'jadwal batal tidak ditampilkan');

    final t = c.read(consultProvider).firstWhere((t) => t.doctorId == 'u_sarah');
    c.read(consultProvider.notifier).send(sender: user(c, t.parentId), threadId: t.id, text: 'Dok, mau bertanya');
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Notifikasi'));
    await tester.pumpAndSettle();
    expect(find.textContaining('menunggu balasan'), findsWidgets);
    expect(find.text('Dok, mau bertanya'), findsOneWidget);
    expect(find.text('Atur pengingat jadwal'), findsNothing);
  });
}
