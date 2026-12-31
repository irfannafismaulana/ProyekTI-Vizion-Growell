import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' show ClientException;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show AuthRetryableFetchException, PostgrestException;

typedef Row = Map<String, dynamic>;
typedef OfflineStatus = ({bool offline, int pending});

/// Gagal karena koneksi (bukan karena ditolak server).
bool isNetworkError(Object e) => e is ClientException || e is TimeoutException || e is AuthRetryableFetchException;

/// Mode offline (v0.9.3).
/// - Hasil muat terakhir disimpan di perangkat, dipakai saat internet mati. Hanya untuk
///   akun orang tua ([finish] dengan `keep`): data anak binaan tidak disimpan di HP nakes.
/// - Catatan ukur & makan yang gagal terkirim masuk antrean, lalu dikirim saat tersambung.
class OfflineStore {
  static const queueTables = {'measurements', 'food_entries'};
  static const _timeout = Duration(seconds: 15);

  final status = ValueNotifier<OfflineStatus>((offline: false, pending: 0));
  final Map<String, List<Row>> _fresh = {};
  bool _failed = false;
  Future<void>? _flushing;
  bool _keep = false;

  // Ubah antrean satu per satu, supaya dua catatan yang disimpan bersamaan tidak saling menimpa.
  Future<void> _lock = Future.value();
  Future<T> _locked<T>(Future<T> Function() f) {
    final r = _lock.then((_) => f());
    _lock = r.then((_) {}, onError: (_) {});
    return r;
  }

  String _key(String uid, String name) => 'growell.offline.$uid.$name';
  Future<SharedPreferences> get _prefs => SharedPreferences.getInstance();

  Future<List<Row>?> _read(String uid, String name) async {
    final s = (await _prefs).getString(_key(uid, name));
    return s == null ? null : (jsonDecode(s) as List).cast<Row>();
  }

  Future<List<({String table, Row row})>> _queue(String uid) async =>
      [for (final q in await _read(uid, 'queue') ?? const <Row>[]) (table: q['table'] as String, row: q['row'] as Row)];

  Future<void> _saveQueue(String uid, List<({String table, Row row})> q) async {
    final p = await _prefs;
    q.isEmpty
        ? await p.remove(_key(uid, 'queue'))
        : await p.setString(_key(uid, 'queue'), jsonEncode([for (final x in q) {'table': x.table, 'row': x.row}]));
    status.value = (offline: status.value.offline, pending: q.length);
  }

  // ------------------------------------------------------------ Baca
  void begin() {
    _failed = false;
    _fresh.clear();
  }

  /// Baris [name] dari server, atau salinan terakhir bila internet mati.
  Future<List<Row>> rows(String uid, String name, Future<List<Row>> Function() fetch) async {
    final cached = await _read(uid, name);
    if (_failed && cached != null) return _merge(uid, name, cached);
    try {
      final r = await (cached == null ? fetch() : fetch().timeout(_timeout));
      _fresh[name] = r;
      return await _merge(uid, name, r);
    } catch (e) {
      if (!isNetworkError(e)) rethrow;
      _failed = true;
      status.value = (offline: true, pending: status.value.pending);
      if (cached == null) rethrow;
      return _merge(uid, name, cached);
    }
  }

  /// Akhir satu putaran muat; [keep] = data & antrean boleh disimpan di perangkat ini.
  Future<void> finish(String uid, {required bool keep}) async {
    _keep = keep;
    final pending = (await _queue(uid)).length;
    status.value = (offline: _failed, pending: pending);
    if (!keep || _failed) return;
    final p = await _prefs;
    while (_fresh.isNotEmpty) {
      final name = _fresh.keys.first;
      await p.setString(_key(uid, name), jsonEncode(_fresh.remove(name)));
    }
  }

  /// Tambahkan catatan yang masih mengantre agar tetap tampil setelah aplikasi dibuka ulang.
  Future<List<Row>> _merge(String uid, String name, List<Row> rows) async {
    if (!queueTables.contains(name)) return rows;
    final ids = {for (final r in rows) r['id']};
    final extra = [for (final q in await _queue(uid)) if (q.table == name && !ids.contains(q.row['id'])) q.row];
    if (extra.isEmpty) return rows;
    final all = [...rows, ...extra];
    if (name == 'measurements') all.sort((a, b) => (a['measured_on'] as String).compareTo(b['measured_on'] as String));
    return all;
  }

  // ------------------------------------------------------------ Tulis
  /// Jalankan [send]; bila internet mati, simpan [rows] ke antrean dan anggap berhasil.
  Future<void> insert(String uid, String table, List<Row> rows, Future<void> Function() send) async {
    try {
      await send().timeout(_timeout);
    } catch (e) {
      if (!isNetworkError(e) || !_keep) rethrow;
      await _locked(() async => _saveQueue(uid, [...await _queue(uid), for (final r in rows) (table: table, row: r)]));
      status.value = (offline: true, pending: status.value.pending);
    }
  }

  /// Batalkan catatan yang belum terkirim; false bila tidak ada di antrean.
  Future<bool> cancel(String uid, String table, String id) => _locked(() async {
        final q = await _queue(uid);
        final left = q.where((x) => x.table != table || x.row['id'] != id).toList();
        if (left.length == q.length) return false;
        await _saveQueue(uid, left);
        return true;
      });

  /// Kirim antrean berurutan. Catatan yang ditolak server dilaporkan lewat [onRejected] dan dilepas.
  Future<void> flush(String uid, Future<void> Function(String table, Row row) send, {void Function(Object e)? onRejected}) =>
      _flushing ??= _flush(uid, send, onRejected).whenComplete(() => _flushing = null);

  Future<void> _flush(String uid, Future<void> Function(String, Row) send, void Function(Object)? onRejected) async {
    for (final x in await _queue(uid)) {
      try {
        await send(x.table, x.row).timeout(_timeout);
      } catch (e) {
        if (isNetworkError(e)) return;
        // 23505: sudah tersimpan pada percobaan sebelumnya (jawabannya saja yang hilang).
        if (!(e is PostgrestException && e.code == '23505')) onRejected?.call(e);
      }
      await cancel(uid, x.table, x.row['id'] as String);
    }
  }

  /// Hapus salinan data dari perangkat (saat keluar). Antrean yang belum terkirim dipertahankan
  /// dan dikirim ketika akun yang sama masuk lagi.
  Future<void> clear(String uid) async {
    _fresh.clear();
    _keep = false;
    final p = await _prefs;
    for (final k in p.getKeys().where((k) => k.startsWith(_key(uid, '')) && k != _key(uid, 'queue')).toList()) {
      await p.remove(k);
    }
    status.value = (offline: false, pending: 0);
  }
}

class OfflineStatusNotifier extends Notifier<OfflineStatus> {
  @override
  OfflineStatus build() => (offline: false, pending: 0);
  void set(OfflineStatus s) => state = s;
}

/// Untuk pita keterangan "Tidak ada internet" di bawah layar.
final offlineStatusProvider = NotifierProvider<OfflineStatusNotifier, OfflineStatus>(OfflineStatusNotifier.new);
