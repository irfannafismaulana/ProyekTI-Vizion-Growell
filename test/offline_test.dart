import 'package:flutter_test/flutter_test.dart';
import 'package:growell/state/offline.dart';
import 'package:http/http.dart' show ClientException;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show PostgrestException;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  Future<List<Row>> down() async => throw ClientException('putus');
  Row m(String id, String day) => {'id': id, 'measured_on': day};

  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<void> load(OfflineStore s, List<Row> rows, {bool keep = true}) async {
    s.begin();
    await s.rows('u', 'measurements', () async => rows);
    await s.finish('u', keep: keep);
  }

  Future<OfflineStore> parent() async {
    final s = OfflineStore();
    await load(s, []);
    return s;
  }

  test('salinan terakhir dipakai saat internet mati, termasuk setelah aplikasi dibuka ulang', () async {
    await load(OfflineStore(), [m('a', '2026-01-01')]);
    final s = OfflineStore()..begin();
    expect((await s.rows('u', 'measurements', down)).single['id'], 'a');
    await s.finish('u', keep: true);
    expect(s.status.value, (offline: true, pending: 0));
    expect(() => s.rows('lain', 'measurements', down), throwsA(isA<ClientException>()), reason: 'akun lain tidak melihat salinannya');
  });

  test('akun selain orang tua tidak disimpan di perangkat', () async {
    await load(OfflineStore(), [m('a', '2026-01-01')], keep: false);
    expect((await SharedPreferences.getInstance()).getKeys(), isEmpty);
  });

  test('penolakan server bukan offline: galat diteruskan, bukan memakai salinan lama', () async {
    await load(OfflineStore(), [m('a', '2026-01-01')]);
    final s = OfflineStore()..begin();
    await expectLater(s.rows('u', 'measurements', () async => throw const PostgrestException(message: 'x', code: '42501')), throwsA(isA<PostgrestException>()));
    await expectLater(s.insert('u', 'measurements', [m('b', '2026-01-02')], () async => throw const PostgrestException(message: 'x', code: '23514')),
        throwsA(isA<PostgrestException>()));
    expect(s.status.value.pending, 0);
  });

  test('catatan offline mengantre, tetap tampil berurutan, lalu terkirim sekali', () async {
    await load(OfflineStore(), [m('a', '2026-01-01'), m('c', '2026-03-01')]);
    final s = OfflineStore()..begin();
    await s.rows('u', 'measurements', down);
    await s.finish('u', keep: true);
    await s.insert('u', 'measurements', [m('b', '2026-02-01')], () async => throw ClientException('putus'));
    expect(s.status.value, (offline: true, pending: 1));

    final reopened = OfflineStore()..begin();
    expect([for (final r in await reopened.rows('u', 'measurements', down)) r['id']], ['a', 'b', 'c']);

    final sent = <String>[];
    Future<void> send(String t, Row r) async => sent.add('$t/${r['id']}');
    await Future.wait([reopened.flush('u', send), reopened.flush('u', send)]);
    expect(sent, ['measurements/b']);
    expect(reopened.status.value.pending, 0);
  });

  test('kirim ulang: sudah tersimpan dianggap selesai, ditolak dilaporkan, putus lagi tetap mengantre', () async {
    final s = await parent();
    for (final id in ['ganda', 'tolak', 'putus']) {
      await s.insert('u', 'food_entries', [{'id': id}], () async => throw ClientException('putus'));
    }
    final rejected = <Object>[];
    await s.flush('u', (t, r) async {
      if (r['id'] == 'ganda') throw const PostgrestException(message: 'dup', code: '23505');
      if (r['id'] == 'tolak') throw const PostgrestException(message: 'cek', code: '23514');
      throw ClientException('putus');
    }, onRejected: rejected.add);
    expect(rejected, hasLength(1));
    expect(s.status.value.pending, 1);
    expect(await s.cancel('u', 'food_entries', 'putus'), isTrue);
    expect(await s.cancel('u', 'food_entries', 'putus'), isFalse);
  });

  test('dua catatan yang disimpan bersamaan sama-sama mengantre; di HP nakes tidak diantre', () async {
    final s = await parent();
    Future<void> fail() async => throw ClientException('putus');
    await Future.wait([for (var i = 0; i < 5; i++) s.insert('u', 'food_entries', [{'id': '$i'}], fail)]);
    expect(s.status.value.pending, 5);
    final nakes = OfflineStore();
    await load(nakes, [], keep: false);
    await expectLater(nakes.insert('n', 'measurements', [m('x', '2026-01-01')], fail), throwsA(isA<ClientException>()));
  });

  test('keluar menghapus salinan data, tetapi antrean yang belum terkirim tidak hilang', () async {
    final s = OfflineStore();
    await load(s, [m('a', '2026-01-01')]);
    await s.insert('u', 'measurements', [m('b', '2026-02-01')], () async => throw ClientException('putus'));
    await s.clear('u');
    expect((await SharedPreferences.getInstance()).getKeys(), {'growell.offline.u.queue'});
    await load(s, []);
    expect(s.status.value.pending, 1);
  });
}
