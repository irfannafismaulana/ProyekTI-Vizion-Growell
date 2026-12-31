import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart' show AuthException;

import '../config.dart' show consentVersion;
import '../core/zscore.dart';
import '../data/seed.dart';
import '../models.dart';
import '../util/files.dart';
import 'backend.dart';
import 'offline.dart';
import 'push.dart';

export 'offline.dart' show offlineStatusProvider;
export 'backend.dart' show backendProvider, syncErrorProvider, pushMessageProvider, pushRouteProvider, describeBackendError;

/// Dua mode data:
/// - lokal (tanpa konfigurasi Supabase, dipakai uji otomatis): data contoh di memori;
/// - database: notifier mulai kosong, diisi `SupabaseBackend.loadAll` setelah login,
///   dan setiap perubahan ditulis ke Supabase lewat [syncToBackend].

final _rng = math.Random();
int _seq = 0;
String newId(String prefix) =>
    '${prefix}_${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}${_rng.nextInt(1 << 30).toRadixString(36)}${_seq++}';

class AccessDenied implements Exception {
  AccessDenied(this.message);
  final String message;
  @override
  String toString() => message;
}

bool _remote(Ref ref) => ref.read(backendProvider) != null;

// ---------------------------------------------------------------- Users & sesi
class UsersNotifier extends Notifier<List<AppUser>> {
  @override
  List<AppUser> build() =>
      _remote(ref) ? [] : [for (final u in seedUsers) u.copyWith(consentVersion: consentVersion, consentAt: DateTime(2026, 12, 1))];

  void replaceAll(List<AppUser> users) => state = users;

  AppUser? byEmail(String email) {
    final e = email.trim().toLowerCase();
    for (final u in state) {
      if (u.email.toLowerCase() == e) return u;
    }
    return null;
  }

  AppUser byId(String id) => state.firstWhere((u) => u.id == id);

  /// Registrasi mode lokal (submodul 1). Tenaga kesehatan wajib STR dan menunggu verifikasi admin.
  AppUser register({
    required String name,
    required String email,
    required String password,
    required Role role,
    String? strNumber,
    String? title,
  }) {
    if (byEmail(email) != null) throw ArgumentError('Email sudah terdaftar. Gunakan email lain atau masuk.');
    _checkRegistration(role, strNumber);
    final u = AppUser(
      id: newId('u'),
      name: name.trim(),
      email: email.trim(),
      password: password,
      role: role,
      strNumber: strNumber?.trim(),
      verified: false,
      title: title,
      specialty: role == Role.health ? 'Dokter Umum' : null,
    );
    state = [...state, u];
    return u;
  }

  void resetPassword(String email, String newPassword) {
    final u = byEmail(email);
    if (u == null) throw ArgumentError('Email tidak ditemukan.');
    state = [for (final x in state) x.id == u.id ? x.copyWith(password: newPassword) : x];
  }

  /// Unggah dokumen STR milik nakes yang sedang masuk (PRD F2).
  /// Mode lokal hanya mencatat nama berkas (tidak ada penyimpanan).
  Future<void> uploadStrDocument({required AppUser me, required PickedBytes file}) async {
    if (me.role != Role.health) throw AccessDenied('Dokumen STR hanya untuk tenaga kesehatan.');
    final err = validateStrFile(file.name, file.bytes.length);
    if (err != null) throw ArgumentError(err);
    final b = ref.read(backendProvider);
    final path = b == null
        ? 'lokal/${file.name}'
        : await b.uploadStrDocument(bytes: file.bytes, mime: file.mime, extension: file.extension);
    state = [for (final x in state) x.id == me.id ? x.copyWith(strDocumentPath: path, clearReviewNote: true) : x];
  }

  /// Ubah nama (dan tempat kerja untuk nakes) milik pengguna yang sedang masuk.
  Future<void> updateProfile({required AppUser me, required String name, String? workplace}) async {
    final n = name.trim();
    if (n.length < 3) throw ArgumentError('Nama minimal 3 karakter.');
    final w = workplace?.trim();
    if (me.role == Role.health && (w == null || w.isEmpty)) throw ArgumentError('Tempat praktik wajib diisi.');
    final before = state;
    state = [for (final x in state) x.id == me.id ? x.copyWith(name: n, workplace: me.role == Role.health ? w : null) : x];
    final b = ref.read(backendProvider);
    if (b == null) return;
    try {
      await b.updateProfile(name: n, workplace: me.role == Role.health ? w : null);
    } catch (_) {
      state = before;
      rethrow;
    }
  }

  /// Catat persetujuan Kebijakan Privasi & Syarat Penggunaan versi terbaru.
  Future<void> acceptConsent(AppUser me) async {
    final before = state;
    state = [for (final x in state) x.id == me.id ? x.copyWith(consentVersion: consentVersion, consentAt: DateTime.now()) : x];
    final b = ref.read(backendProvider);
    if (b == null) return;
    try {
      await b.recordConsent(consentVersion);
    } catch (_) {
      state = before;
      rethrow;
    }
  }

  /// Hapus akun sendiri beserta seluruh datanya (hak pengguna, UU PDP).
  Future<void> deleteAccount(AppUser me) async {
    if (me.role == Role.admin) throw AccessDenied('Akun admin tidak dapat dihapus dari aplikasi.');
    final b = ref.read(backendProvider);
    if (b != null) {
      await b.deleteAccount();
      ref.read(sessionProvider.notifier).forget();
      return;
    }
    final kids = ref.read(childrenProvider).where((c) => c.parentId == me.id).map((c) => c.id).toSet();
    ref.read(childrenProvider.notifier).replaceAll(ref.read(childrenProvider).where((c) => !kids.contains(c.id)).toList());
    state = state.where((x) => x.id != me.id).toList();
    ref.read(sessionProvider.notifier).forget();
  }

  /// Ganti foto profil sendiri; [file] null = hapus foto.
  Future<void> setAvatar({required AppUser me, PickedBytes? file}) async {
    final old = byId(me.id).avatarPath;
    final path = await savePhoto(ref, folder: 'u/${me.id}', file: file, old: old);
    state = [for (final x in state) x.id == me.id ? x.copyWith(avatarPath: path, clearAvatar: path == null) : x];
    final b = ref.read(backendProvider);
    if (b != null) await b.setAvatarPath(path);
    if (b != null && old != null && old != path) unawaited(b.removePhoto(old).catchError((Object _) {}));
  }

  /// Ganti kata sandi: sandi lama wajib benar, sandi baru minimal 8 karakter.
  Future<void> changePassword({required AppUser me, required String current, required String next}) async {
    if (next.length < 8) throw ArgumentError('Kata sandi baru minimal 8 karakter.');
    if (next == current) throw ArgumentError('Kata sandi baru harus berbeda dari yang lama.');
    final b = ref.read(backendProvider);
    if (b == null) {
      if (byId(me.id).password != current) throw ArgumentError('Kata sandi lama salah.');
      state = [for (final x in state) x.id == me.id ? x.copyWith(password: next) : x];
      return;
    }
    try {
      await b.changePassword(email: me.email, current: current, next: next);
    } on AuthException catch (e) {
      if (e.message.toLowerCase().contains('invalid')) throw ArgumentError('Kata sandi lama salah.');
      rethrow;
    }
  }

  /// Hanya admin yang boleh memverifikasi STR (ER-6.5).
  void verifyHealthWorker({required AppUser actor, required String userId}) {
    if (actor.role != Role.admin) throw AccessDenied('Hanya admin yang dapat memverifikasi STR.');
    final before = state;
    state = [for (final x in state) x.id == userId ? x.copyWith(verified: true, clearReviewNote: true) : x];
    syncToBackend(ref, (b) => b.verifyHealthWorker(userId), rollback: () => state = before);
  }

  /// Admin mencabut verifikasi nakes, mis. STR kedaluwarsa (v0.9.3).
  Future<void> revokeVerification({required AppUser actor, required String userId, required String note}) async {
    if (actor.role != Role.admin) throw AccessDenied('Hanya admin yang dapat mencabut verifikasi.');
    if (note.trim().isEmpty) throw ArgumentError('Isi alasan pencabutan agar nakes tahu yang perlu diperbaiki.');
    await ref.read(backendProvider)?.revokeVerification(userId, note.trim());
    state = [for (final x in state) x.id == userId ? x.copyWith(verified: false, strReviewNote: note.trim()) : x];
  }

  /// Admin meminta perbaikan dokumen STR (status "Perlu perbaikan" di halaman nakes).
  void requestStrRevision({required AppUser actor, required String userId, required String note}) {
    if (actor.role != Role.admin) throw AccessDenied('Hanya admin yang dapat meminta perbaikan dokumen STR.');
    if (note.trim().isEmpty) throw ArgumentError('Tulis bagian dokumen yang perlu diperbaiki.');
    final before = state;
    state = [for (final x in state) x.id == userId ? x.copyWith(strReviewNote: note.trim()) : x];
    syncToBackend(ref, (b) => b.requestStrRevision(userId, note.trim()), rollback: () => state = before);
  }
}

void _checkRegistration(Role role, String? strNumber) {
  if (role == Role.admin) throw AccessDenied('Akun admin tidak dapat dibuat melalui registrasi.');
  if (role == Role.health && (strNumber == null || strNumber.trim().isEmpty)) {
    throw ArgumentError('Nomor STR wajib diisi untuk tenaga kesehatan.');
  }
}

final usersProvider = NotifierProvider<UsersNotifier, List<AppUser>>(UsersNotifier.new);

const _wrongLogin = 'Email atau password salah. Periksa kembali, atau gunakan "Lupa Password".';

class SessionNotifier extends Notifier<String?> {
  @override
  String? build() => null;

  SupabaseBackend? get _b => ref.read(backendProvider);
  void Function()? _offlineListener;

  /// Mengembalikan pesan kesalahan, atau null bila berhasil.
  Future<String?> login(String email, String password) async {
    final b = _b;
    if (b == null) {
      final u = ref.read(usersProvider.notifier).byEmail(email);
      if (u == null || u.password != password) return _wrongLogin;
      state = u.id;
      return null;
    }
    try {
      await b.signIn(email, password);
      await _enter(b);
      return null;
    } on AuthException catch (e) {
      if (isNetworkError(e)) return describeBackendError(e);
      return e.code == 'invalid_credentials' || e.statusCode == '400' ? _wrongLogin : e.message;
    } catch (e) {
      return describeBackendError(e);
    }
  }

  Future<void> _enter(SupabaseBackend b) async {
    final offline = b.offline.status;
    void report() => ref.read(offlineStatusProvider.notifier).set(offline.value);
    offline
      ..removeListener(_offlineListener ?? report)
      ..addListener(_offlineListener = report);
    await b.loadAll(ref.read);
    state = b.userId;
    b.subscribe(ref.read);
    // PRD F8: daftar push notification (aktif hanya bila konfigurasi Firebase diisi).
    unawaited(PushService.instance.register(
      b.client,
      onForeground: (title, body, route) => ref.read(pushMessageProvider.notifier).show(title, body, route),
      onOpen: (route, {required coldStart}) => unawaited(_openFromPush(b, route, coldStart: coldStart)),
    ));
  }

  /// Notifikasi diketuk. Selama aplikasi di latar belakang, perubahan realtime bisa terlewat,
  /// jadi data dimuat ulang dulu (paling lama 3 detik) agar pesan barunya langsung terlihat.
  Future<void> _openFromPush(SupabaseBackend b, String route, {required bool coldStart}) async {
    if (!coldStart) {
      try {
        await b.loadAll(ref.read).timeout(const Duration(seconds: 3));
      } catch (_) {
        // Jaringan lambat/putus: tetap buka halamannya dengan data yang ada.
      }
    }
    ref.read(pushRouteProvider.notifier).open(route);
  }

  /// Lanjutkan sesi tersimpan di browser (mode database) saat aplikasi dibuka ulang.
  Future<void> restore() async {
    final b = _b;
    if (b == null || b.userId == null) return;
    try {
      await _enter(b);
    } catch (_) {
      // Tanpa internet dan belum ada salinan data: sesi dipertahankan, cukup buka lagi saat tersambung.
      if (!b.offline.status.value.offline) await b.signOut();
    }
  }

  /// Login cepat akun demo (mode lokal). Mode database memakai [login] dengan demo123.
  void loginAs(String userId) => state = userId;

  /// Keluar tanpa memanggil server (akun sudah dihapus / sesi sudah ditutup).
  void forget() {
    state = null;
    // Mode lokal: data di memori dipertahankan (akun yang dihapus tidak kembali).
    if (_b != null) _resetUserData(ref);
  }

  Future<void> logout() async {
    final b = _b;
    state = null;
    if (b != null) {
      await PushService.instance.unregister(b.client);
      await b.signOut();
      _resetUserData(ref);
    }
  }

  /// Registrasi: lokal langsung masuk; database lewat Supabase Auth (profil dibuat trigger).
  /// Hanya dipanggil setelah persetujuan dicentang di formulir.
  Future<String?> register({
    required String name,
    required String email,
    required String password,
    required Role role,
    String? strNumber,
    String? title,
    PickedBytes? strFile,
  }) async {
    final b = _b;
    try {
      if (b == null) {
        final users = ref.read(usersProvider.notifier);
        final u = users.register(name: name, email: email, password: password, role: role, strNumber: strNumber, title: title);
        state = u.id;
        if (strFile != null) await users.uploadStrDocument(me: users.byId(u.id), file: strFile);
        return null;
      }
      _checkRegistration(role, strNumber);
      final signedIn = await b.signUp(email: email, password: password, data: {
        'name': name.trim(),
        'role': role.name,
        'str_number': ?strNumber?.trim(),
        'title': ?title,
      });
      if (!signedIn) return 'Akun dibuat. Periksa email untuk konfirmasi, lalu masuk dan unggah dokumen STR.';
      // Persetujuan dicatat sebelum masuk: begitu masuk, halaman daftar langsung tertutup.
      // Bila gagal, halaman Persetujuan akan meminta ulang.
      try {
        await b.recordConsent(consentVersion);
      } catch (_) {}
      await _enter(b);
      if (strFile != null) {
        final users = ref.read(usersProvider.notifier);
        try {
          await users.uploadStrDocument(me: users.byId(b.userId!), file: strFile);
        } catch (e) {
          return 'Akun dibuat, tetapi dokumen STR gagal diunggah (${describeBackendError(e)}). Unggah ulang dari halaman verifikasi.';
        }
      }
      return null;
    } on ArgumentError catch (e) {
      return '${e.message}';
    } on AccessDenied catch (e) {
      return e.message;
    } on AuthException catch (e) {
      return e.code == 'user_already_exists' ? 'Email sudah terdaftar. Gunakan email lain atau masuk.' : e.message;
    } catch (e) {
      return describeBackendError(e);
    }
  }

  // Lupa password: lokal memakai OTP tetap; database mengirim kode OTP ke email (Mailpit di lokal).
  static const demoOtp = '123456';

  Future<String?> requestPasswordReset(String email) async {
    final b = _b;
    if (b == null) {
      return ref.read(usersProvider.notifier).byEmail(email) == null ? 'Email tidak terdaftar. Periksa penulisan email.' : null;
    }
    try {
      await b.requestPasswordReset(email);
      return null;
    } catch (e) {
      return describeBackendError(e);
    }
  }

  Future<String?> verifyResetCode(String email, String code) async {
    final b = _b;
    if (b == null) return code.trim() == demoOtp ? null : 'Kode OTP salah. Periksa email Anda dan masukkan 6 digit kode.';
    try {
      await b.verifyResetCode(email, code);
      return null;
    } on AuthException {
      return 'Kode OTP salah atau kedaluwarsa. Minta kode baru bila perlu.';
    } catch (e) {
      return describeBackendError(e);
    }
  }

  Future<String?> setNewPassword(String email, String password) async {
    final b = _b;
    try {
      if (b == null) {
        ref.read(usersProvider.notifier).resetPassword(email, password);
      } else {
        await b.setNewPassword(password);
      }
      return null;
    } on ArgumentError catch (e) {
      return '${e.message}';
    } catch (e) {
      return describeBackendError(e);
    }
  }
}

final sessionProvider = NotifierProvider<SessionNotifier, String?>(SessionNotifier.new);

final currentUserProvider = Provider<AppUser?>((ref) {
  final id = ref.watch(sessionProvider);
  if (id == null) return null;
  final users = ref.watch(usersProvider);
  for (final u in users) {
    if (u.id == id) return u;
  }
  return null;
});

// ---------------------------------------------------------------- Anak & pengukuran
class ChildrenNotifier extends Notifier<List<Child>> {
  @override
  List<Child> build() {
    if (_remote(ref)) return [];
    final now = DateTime.now();
    return [
      for (final c in seedChildren)
        Child(
          id: c.id,
          parentId: c.parentId,
          name: c.name,
          sex: c.sex,
          birthDate: DateTime(now.year, now.month, now.day).subtract(Duration(days: c.ageDaysToday)),
          posyandu: c.posyandu,
          region: c.region,
        ),
    ];
  }

  void replaceAll(List<Child> children) => state = children;

  Child add({required String parentId, required String name, required Sex sex, required DateTime birthDate, required String posyandu}) {
    final c = Child(
      id: newId('c'),
      parentId: parentId,
      name: name.trim(),
      sex: sex,
      birthDate: birthDate,
      posyandu: posyandu,
      region: ref.read(posyanduProvider)[posyandu] ?? '-',
    );
    state = [...state, c];
    syncToBackend(ref, (b) => b.insertChild(c), rollback: () => state = state.where((x) => x.id != c.id).toList());
    return c;
  }

  Child byId(String id) => state.firstWhere((c) => c.id == id);

  /// Perbaiki data anak (v0.9.3). Status semua pengukuran dihitung ulang karena
  /// tanggal lahir dan jenis kelamin menentukan z-score.
  Future<void> edit({
    required AppUser me,
    required String childId,
    required String name,
    required Sex sex,
    required DateTime birthDate,
    required String posyandu,
  }) async {
    final old = byId(childId);
    if (old.parentId != me.id) throw AccessDenied('Hanya orang tua anak ini yang dapat mengubah datanya.');
    if (name.trim().isEmpty) throw ArgumentError('Nama anak wajib diisi.');
    final c = old.copyWith(
      name: name.trim(),
      sex: sex,
      birthDate: DateTime(birthDate.year, birthDate.month, birthDate.day),
      posyandu: posyandu,
      region: ref.read(posyanduProvider)[posyandu] ?? '-',
    );
    final measurements = ref.read(measurementsProvider.notifier);
    final recalculated = measurements.recalculate(c); // melempar ArgumentError bila tanggal lahir tidak cocok
    await ref.read(backendProvider)?.updateChild(c);
    state = [for (final x in state) x.id == childId ? c : x];
    measurements.replaceAll(recalculated);
  }

  /// Hapus satu anak beserta semua datanya. Menunggu server dulu karena tidak bisa dibatalkan.
  Future<void> remove({required AppUser me, required String childId}) async {
    final c = byId(childId);
    if (c.parentId != me.id) throw AccessDenied('Hanya orang tua anak ini yang dapat menghapus datanya.');
    final b = ref.read(backendProvider);
    await b?.deleteChild(childId);
    final photo = c.photoPath;
    if (b != null && photo != null) unawaited(b.removePhoto(photo).catchError((Object _) {}));
    ref.read(measurementsProvider.notifier).dropChild(childId);
    ref.read(foodLogProvider.notifier).dropChild(childId);
    ref.read(appointmentsProvider.notifier).dropChild(childId);
    ref.read(recommendationsProvider.notifier).dropChild(childId);
    ref.read(consultNotesProvider.notifier).dropChild(childId);
    state = state.where((x) => x.id != childId).toList();
  }

  /// Orang tua mengganti foto anaknya sendiri; [file] null = hapus foto.
  Future<void> setPhoto({required AppUser me, required String childId, PickedBytes? file}) async {
    final c = byId(childId);
    if (c.parentId != me.id) throw AccessDenied('Hanya orang tua anak ini yang dapat mengganti fotonya.');
    final path = await savePhoto(ref, folder: 'c/$childId', file: file, old: c.photoPath);
    state = [for (final x in state) x.id == childId ? x.copyWith(photoPath: path, clearPhoto: path == null) : x];
    final b = ref.read(backendProvider);
    if (b != null) await b.setChildPhotoPath(childId, path);
    final old = c.photoPath;
    if (b != null && old != null && old != path) unawaited(b.removePhoto(old).catchError((Object _) {}));
  }
}

// ---------------------------------------------------------------- Posyandu (v0.9.3)
/// Nama posyandu → wilayah. Bawaan dari data contoh; mode database memuat tabel `posyandu`.
class PosyanduNotifier extends Notifier<Map<String, String>> {
  @override
  Map<String, String> build() => regionOfPosyandu;
  void replaceAll(Map<String, String> m) => state = m;

  /// Admin menambah posyandu baru, atau mengganti wilayah posyandu yang sudah ada.
  Future<void> save({required AppUser actor, required String name, required String region}) async {
    if (actor.role != Role.admin) throw AccessDenied('Hanya admin yang dapat mengelola posyandu.');
    final n = name.trim(), r = region.trim();
    if (n.length < 3 || r.length < 3) throw ArgumentError('Nama posyandu dan wilayah minimal 3 karakter.');
    if (n.length > 80 || r.length > 80) throw ArgumentError('Nama posyandu dan wilayah maksimal 80 karakter.');
    final b = ref.read(backendProvider);
    state.containsKey(n) ? await b?.updatePosyandu(n, r) : await b?.addPosyandu(n, r);
    state = {...state, n: r};
    b?.regions = state;
  }
}

final posyanduProvider = NotifierProvider<PosyanduNotifier, Map<String, String>>(PosyanduNotifier.new);

// ---------------------------------------------------------------- Foto profil (v0.8)
/// Berkas foto mode lokal (tanpa Supabase), disimpan di memori per jalur.
class LocalPhotosNotifier extends Notifier<Map<String, Uint8List>> {
  @override
  Map<String, Uint8List> build() => {};
  void put(String path, Uint8List bytes) => state = {...state, path: bytes};
}

final localPhotosProvider = NotifierProvider<LocalPhotosNotifier, Map<String, Uint8List>>(LocalPhotosNotifier.new);

/// Simpan foto baru ke folder [folder]; null bila [file] null (hapus foto).
Future<String?> savePhoto(Ref ref, {required String folder, PickedBytes? file, String? old}) async {
  if (file == null) return null;
  final err = validatePhoto(file);
  if (err != null) throw ArgumentError(err);
  final mime = mimeOfImage(file.name) ?? file.mime;
  final ext = switch (mime) { 'image/png' => 'png', 'image/webp' => 'webp', _ => 'jpg' };
  final b = ref.read(backendProvider);
  if (b == null) {
    final path = '$folder/${DateTime.now().microsecondsSinceEpoch}.$ext';
    ref.read(localPhotosProvider.notifier).put(path, file.bytes);
    return path;
  }
  return b.uploadPhoto(folder: folder, bytes: file.bytes, mime: mime, extension: ext);
}

/// Foto chat (bucket `chat-photos`); null di mode lokal (dibaca dari [localPhotosProvider]).
final chatPhotoUrlProvider = FutureProvider.family<String?, String>((ref, path) async {
  final b = ref.read(backendProvider);
  return b?.signedUrl(SupabaseBackend.chatBucket, path, seconds: 3600);
});

/// Sumber gambar untuk jalur foto: memori (mode lokal) atau signed URL (Supabase, berlaku 1 jam).
final photoUrlProvider = FutureProvider.family<String?, String>((ref, path) async {
  final b = ref.read(backendProvider);
  if (b == null) return null;
  return b.signedUrl(SupabaseBackend.avatarBucket, path, seconds: 3600);
});

final childrenProvider = NotifierProvider<ChildrenNotifier, List<Child>>(ChildrenNotifier.new);

class MeasurementsNotifier extends Notifier<List<Measurement>> {
  @override
  List<Measurement> build() {
    if (_remote(ref)) return [];
    final children = ref.read(childrenProvider);
    final list = <Measurement>[];
    for (final s in seedChildren) {
      final child = children.firstWhere((c) => c.id == s.id);
      for (final (age, w, h) in s.measurements) {
        final date = child.birthDate.add(Duration(days: age));
        list.add(_make(child, date, w, h));
      }
    }
    return list;
  }

  void replaceAll(List<Measurement> ms) => state = ms;

  Measurement _make(Child child, DateTime date, double w, double h, {String? photoPath}) => Measurement(
        id: newId('m'),
        childId: child.id,
        date: date,
        weightKg: w,
        heightCm: h,
        result: assess(sex: child.sex, birthDate: child.birthDate, measuredAt: date, weightKg: w, heightCm: h),
        photoPath: photoPath,
      );

  /// Validasi input (ER-6.2) lalu hitung z-score (ER-1.1). Pesan kesalahan
  /// menyebut penyebab dan cara memperbaiki (ER-6.1). Database memvalidasi ulang.
  Measurement add({
    required Child child,
    required DateTime date,
    required double weightKg,
    required double heightCm,
    String source = 'manual',
    String? photoPath,
  }) {
    final m = _validated(child: child, date: date, weightKg: weightKg, heightCm: heightCm, photoPath: photoPath);
    state = [...state, m];
    syncToBackend(ref, (b) => b.insertMeasurement(m, source: source), rollback: () => state = state.where((x) => x.id != m.id).toList());
    return m;
  }

  /// Perbaiki pengukuran [old] (v0.9.3). Data baru disimpan dulu, baru yang lama dihapus,
  /// sehingga koneksi yang putus di tengah tidak menghilangkan data.
  Measurement replace({
    required Measurement old,
    required Child child,
    required DateTime date,
    required double weightKg,
    required double heightCm,
  }) {
    final m = _validated(child: child, date: date, weightKg: weightKg, heightCm: heightCm, photoPath: old.photoPath);
    final before = state;
    state = [for (final x in state) x.id == old.id ? m : x];
    syncToBackend(ref, (b) async {
      await b.insertMeasurement(m, source: 'manual', queue: false);
      await b.deleteMeasurement(old.id);
    }, rollback: () => state = before);
    return m;
  }

  /// Semua pengukuran dengan status anak [c] dihitung ulang memakai tanggal lahir & jenis kelamin barunya.
  List<Measurement> recalculate(Child c) => [
        for (final m in state)
          if (m.childId != c.id) m else _recalculated(c, m),
      ];

  Measurement _recalculated(Child c, Measurement m) {
    if (m.date.isBefore(c.birthDate)) {
      throw ArgumentError('Ada pengukuran tanggal ${ymd(m.date)}, sebelum tanggal lahir yang baru. Perbaiki atau hapus pengukuran itu dulu.');
    }
    if (c.ageDaysAt(m.date) > maxAgeDays) {
      throw ArgumentError('Dengan tanggal lahir ini, pengukuran ${ymd(m.date)} berada di luar usia 0–24 bulan. Periksa kembali tanggal lahirnya.');
    }
    return Measurement(
      id: m.id,
      childId: m.childId,
      date: m.date,
      weightKg: m.weightKg,
      heightCm: m.heightCm,
      result: assess(sex: c.sex, birthDate: c.birthDate, measuredAt: m.date, weightKg: m.weightKg, heightCm: m.heightCm),
      photoPath: m.photoPath,
    );
  }

  void dropChild(String childId) => state = state.where((m) => m.childId != childId).toList();

  Measurement _validated({required Child child, required DateTime date, required double weightKg, required double heightCm, String? photoPath}) {
    final day = DateTime(date.year, date.month, date.day);
    final today = DateTime.now();
    if (day.isAfter(DateTime(today.year, today.month, today.day))) {
      throw ArgumentError('Tanggal ukur tidak boleh di masa depan. Pilih tanggal hari ini atau sebelumnya.');
    }
    if (day.isBefore(child.birthDate)) {
      throw ArgumentError('Tanggal ukur sebelum tanggal lahir anak. Periksa kembali tanggalnya.');
    }
    if (weightKg < 1 || weightKg > 30) {
      throw ArgumentError('Berat badan $weightKg kg tidak wajar untuk baduta. Isi dalam kilogram, contoh 8,5.');
    }
    if (heightCm < 40 || heightCm > 120) {
      throw ArgumentError('Panjang/tinggi badan $heightCm cm tidak wajar untuk baduta. Isi dalam sentimeter, contoh 72,5.');
    }
    return _make(child, day, weightKg, heightCm, photoPath: photoPath); // dapat melempar RangeError (umur > 24 bulan)
  }

  /// Hapus pengukuran yang salah catat; RLS hanya mengizinkan orang tua pemilik anak.
  void remove(String id) {
    final before = state;
    state = state.where((m) => m.id != id).toList();
    syncToBackend(ref, (b) => b.deleteMeasurement(id), rollback: () => state = before);
  }
}

final measurementsProvider = NotifierProvider<MeasurementsNotifier, List<Measurement>>(MeasurementsNotifier.new);

/// Riwayat pengukuran satu anak, urut tanggal.
final childMeasurementsProvider = Provider.family<List<Measurement>, String>((ref, childId) {
  final all = ref.watch(measurementsProvider).where((m) => m.childId == childId).toList()
    ..sort((a, b) => a.date.compareTo(b.date));
  return all;
});

// ---------------------------------------------------------------- Gizi harian
class FoodLogNotifier extends Notifier<List<FoodEntry>> {
  @override
  List<FoodEntry> build() {
    if (_remote(ref)) return [];
    final now = DateTime.now();
    DateTime d(int ago) => DateTime(now.year, now.month, now.day).subtract(Duration(days: ago));
    FoodEntry e(String child, int ago, Meal meal, String food, double g) =>
        FoodEntry(id: newId('f'), childId: child, date: d(ago), meal: meal, foodId: food, grams: g);
    // Variasi porsi agar grafik tren terlihat wajar (data contoh; sama dengan supabase/seed.sql).
    double v(int ago, double base) => base * (0.85 + ((ago * 37) % 30) / 100);
    return [
      // Abiyu (6 bulan): MPASI lumat 2x sehari + selingan, dimulai 2 minggu terakhir.
      for (var ago = 1; ago <= 14; ago++) ...[
        e('c_abiyu', ago, Meal.pagi, 'bubur', v(ago, 80)),
        e('c_abiyu', ago, Meal.pagi, 'telur', v(ago, 15)),
        e('c_abiyu', ago, Meal.siang, 'bubur', v(ago + 3, 80)),
        e('c_abiyu', ago, Meal.siang, ago.isEven ? 'hati' : 'ikan', v(ago, 12)),
        e('c_abiyu', ago, Meal.siang, 'wortel', 10),
        e('c_abiyu', ago, Meal.siang, 'minyak', 2),
        if (ago % 3 != 0) e('c_abiyu', ago, Meal.selingan, 'pisang', v(ago, 30)),
      ],
      e('c_abiyu', 0, Meal.pagi, 'bubur', 80),
      e('c_abiyu', 0, Meal.pagi, 'telur', 15),
      // Alya (9 bulan): 3x makan + selingan selama 2 bulan terakhir.
      for (var ago = 1; ago <= 60; ago++) ...[
        e('c_alya', ago, Meal.pagi, 'bubur', v(ago, 100)),
        e('c_alya', ago, Meal.pagi, 'telur', v(ago, 25)),
        e('c_alya', ago, Meal.siang, 'nasi', v(ago + 5, 50)),
        e('c_alya', ago, Meal.siang, switch (ago % 3) { 0 => 'ayam', 1 => 'ikan', _ => 'tempe' }, v(ago, 20)),
        e('c_alya', ago, Meal.siang, ago.isEven ? 'bayam' : 'brokoli', 20),
        e('c_alya', ago, Meal.malam, 'nasi', v(ago + 9, 50)),
        e('c_alya', ago, Meal.malam, ago.isOdd ? 'hati' : 'tahu', v(ago, 15)),
        e('c_alya', ago, Meal.malam, 'minyak', 3),
        e('c_alya', ago, Meal.selingan, ago.isEven ? 'pepaya' : 'alpukat', v(ago, 40)),
      ],
      e('c_alya', 0, Meal.pagi, 'bubur', 100),
      e('c_alya', 0, Meal.pagi, 'telur', 25),
    ];
  }

  void replaceAll(List<FoodEntry> entries) => state = entries;
  void dropChild(String childId) => state = state.where((e) => e.childId != childId).toList();

  /// Simpan beberapa makanan sekaligus (hasil foto makanan yang sudah dikoreksi).
  void addAll(List<FoodEntry> entries) {
    for (final x in entries) {
      if (x.grams <= 0 || x.grams > 1000) {
        throw ArgumentError('Porsi ${x.grams} g tidak wajar. Isi berat porsi dalam gram, contoh 50.');
      }
    }
    state = [...state, ...entries];
    final ids = {for (final x in entries) x.id};
    syncToBackend(ref, (b) => b.insertFood(entries), rollback: () => state = state.where((x) => !ids.contains(x.id)).toList());
  }

  void add({required String childId, required DateTime date, required Meal meal, required String foodId, required double grams}) =>
      addAll([FoodEntry(id: newId('f'), childId: childId, date: date, meal: meal, foodId: foodId, grams: grams)]);

  void remove(String id) {
    final before = state;
    state = state.where((e) => e.id != id).toList();
    syncToBackend(ref, (b) => b.deleteFood(id), rollback: () => state = before);
  }
}

final foodLogProvider = NotifierProvider<FoodLogNotifier, List<FoodEntry>>(FoodLogNotifier.new);

// ---------------------------------------------------------------- Konsultasi
class ConsultNotifier extends Notifier<List<ConsultThread>> {
  @override
  List<ConsultThread> build() {
    if (_remote(ref)) return [];
    final now = DateTime.now();
    return [
      ConsultThread(id: 't_seed', parentId: 'u_rani', doctorId: 'u_sarah', parentReadAt: now, doctorReadAt: now, messages: [
        Message(senderId: 'u_rani', text: 'Dok, panjang badan Abiyu naiknya sedikit sekali dua bulan ini. Apa perlu khawatir?', time: now.subtract(const Duration(days: 8, hours: 3))),
        Message(senderId: 'u_sarah', text: 'Bu, mohon datang ke Puskesmas untuk pengukuran ulang. Sementara itu catat MPASI Abiyu di menu Gizi Harian ya.', time: now.subtract(const Duration(days: 8, hours: 1))),
      ]),
      ConsultThread(id: 't_irfan', parentId: 'u_rani', doctorId: 'u_irfan', parentReadAt: now, doctorReadAt: now, messages: [
        Message(senderId: 'u_irfan', text: 'Halo, ada yang bisa saya bantu?', time: now.subtract(const Duration(hours: 20))),
        Message(senderId: 'u_rani', text: 'Halo dok, saya ingin konsultasi.', time: now.subtract(const Duration(hours: 19, minutes: 58))),
        Message(senderId: 'u_irfan', text: 'Silakan, keluhan apa yang ingin disampaikan?', time: now.subtract(const Duration(hours: 19, minutes: 55))),
      ]),
    ];
  }

  void replaceAll(List<ConsultThread> threads) => state = threads;

  ConsultThread openThread({required AppUser parent, required String doctorId}) {
    if (parent.role != Role.parent) throw AccessDenied('Konsultasi hanya tersedia untuk akun orang tua.');
    for (final t in state) {
      if (t.parentId == parent.id && t.doctorId == doctorId) return t;
    }
    final t = ConsultThread(id: newId('t'), parentId: parent.id, doctorId: doctorId, messages: const []);
    state = [...state, t];
    syncToBackend(ref, (b) => b.insertThread(t), rollback: () => state = state.where((x) => x.id != t.id).toList());
    return t;
  }

  /// Seperti [openThread], tetapi menunggu percakapan tersimpan di database (v0.9),
  /// agar pesan yang langsung dikirim sesudahnya tidak ditolak RLS.
  Future<ConsultThread> ensureThreadAsParent({required AppUser parent, required String doctorId}) async {
    if (parent.role != Role.parent) throw AccessDenied('Konsultasi hanya tersedia untuk akun orang tua.');
    for (final t in state) {
      if (t.parentId == parent.id && t.doctorId == doctorId) return t;
    }
    final t = ConsultThread(id: newId('t'), parentId: parent.id, doctorId: doctorId, messages: const []);
    final b = ref.read(backendProvider);
    if (b != null) await b.insertThread(t);
    state = [...state, t];
    return t;
  }

  /// Nakes terverifikasi membuka (atau memakai) percakapan dengan orang tua anak binaan (v0.7).
  /// Menunggu penyimpanan ke database agar catatan/pesan berikutnya tidak ditolak RLS.
  Future<ConsultThread> ensureThreadAsDoctor({required AppUser doctor, required String parentId}) async {
    if (!doctor.isVerifiedHealth) throw AccessDenied('Hanya tenaga kesehatan terverifikasi yang dapat menghubungi orang tua.');
    for (final t in state) {
      if (t.parentId == parentId && t.doctorId == doctor.id) return t;
    }
    final t = ConsultThread(id: newId('t'), parentId: parentId, doctorId: doctor.id, messages: const []);
    final b = ref.read(backendProvider);
    if (b != null) await b.insertThread(t);
    state = [...state, t];
    return t;
  }

  /// ER-4.2 / TC-03: hanya orang tua pemilik percakapan yang boleh bertanya, dan
  /// hanya tenaga kesehatan terverifikasi yang ditunjuk yang boleh menjawab.
  /// Aturan yang sama ditegakkan RLS di database.
  void send({required AppUser sender, required String threadId, required String text}) {
    _checkSender(sender, threadId);
    if (text.trim().isEmpty) throw ArgumentError('Pesan masih kosong. Tulis pertanyaan atau jawaban terlebih dahulu.');
    _append(threadId, Message(id: newId('m'), senderId: sender.id, text: text.trim(), time: DateTime.now()));
  }

  /// Kirim foto (v0.9.3), mis. foto kondisi anak atau buku KIA. Menunggu unggahan selesai.
  Future<void> sendPhoto({required AppUser sender, required String threadId, required PickedBytes file}) async {
    _checkSender(sender, threadId);
    final err = validatePhoto(file);
    if (err != null) throw ArgumentError(err);
    final mime = mimeOfImage(file.name) ?? file.mime;
    final ext = switch (mime) { 'image/png' => 'png', 'image/webp' => 'webp', _ => 'jpg' };
    final b = ref.read(backendProvider);
    final String path;
    if (b == null) {
      path = '$threadId/${sender.id}/${DateTime.now().microsecondsSinceEpoch}.$ext';
      ref.read(localPhotosProvider.notifier).put(path, file.bytes);
    } else {
      path = await b.uploadChatPhoto(threadId: threadId, bytes: file.bytes, mime: mime, extension: ext);
    }
    _append(threadId, Message(id: newId('m'), senderId: sender.id, text: 'Foto', time: DateTime.now(), imagePath: path));
  }

  /// Hapus pesan sendiri untuk kedua pihak (v0.9.3).
  Future<void> deleteMessage({required AppUser me, required String threadId, required Message message}) async {
    if (message.senderId != me.id) throw AccessDenied('Hanya pengirim yang dapat menghapus pesannya.');
    await ref.read(backendProvider)?.deleteMessage(message);
    final gone = Message(id: message.id, senderId: message.senderId, text: 'Pesan ini telah dihapus', time: message.time, deleted: true);
    state = [
      for (final t in state)
        t.id == threadId ? t.copyWith(messages: [for (final m in t.messages) m.id == message.id && m.time == message.time ? gone : m]) : t,
    ];
  }

  /// Percakapan sedang dibuka [me]: semua pesan lawan bicara dianggap terbaca.
  void markRead({required AppUser me, required String threadId}) {
    final t = state.where((x) => x.id == threadId).firstOrNull;
    if (t == null || t.unreadFor(me.id) == 0) return;
    // Jam perangkat bisa tertinggal dari jam server: pakai waktu pesan terakhir bila lebih baru.
    final now = DateTime.now();
    final at = t.messages.last.time.isAfter(now) ? t.messages.last.time : now;
    state = [
      for (final x in state)
        x.id == threadId ? (me.id == x.parentId ? x.copyWith(parentReadAt: at) : x.copyWith(doctorReadAt: at)) : x,
    ];
    syncToBackend(ref, (b) => b.markThreadRead(threadId));
  }

  void _checkSender(AppUser sender, String threadId) {
    final t = state.firstWhere((x) => x.id == threadId);
    final isAsker = sender.role == Role.parent && sender.id == t.parentId;
    final isAnswerer = sender.isVerifiedHealth && sender.id == t.doctorId;
    if (!isAsker && !isAnswerer) {
      throw AccessDenied('Akses tidak diizinkan: hanya tenaga kesehatan terverifikasi yang dapat memberi jawaban medis.');
    }
  }

  void _append(String threadId, Message msg) {
    state = [for (final x in state) x.id == threadId ? x.withMessage(msg) : x];
    syncToBackend(ref, (b) => b.insertMessage(threadId, msg), rollback: () {
      state = [
        for (final x in state)
          x.id == threadId
              ? x.copyWith(messages: x.messages.where((m) => !identical(m, msg)).toList())
              : x,
      ];
    });
  }
}

final consultProvider = NotifierProvider<ConsultNotifier, List<ConsultThread>>(ConsultNotifier.new);

// ---------------------------------------------------------------- Edukasi
/// Set id yang disimpan/disukai; tersinkron ke tabel [table] pada mode database.
class _FlagSetNotifier extends Notifier<Set<String>> {
  _FlagSetNotifier(this.table, this.column);
  final String table;
  final String column;
  @override
  Set<String> build() => {};
  void replaceAll(Set<String> ids) => state = ids;
  void toggle(String id) {
    final before = state;
    final on = !state.contains(id);
    state = on ? {...state, id} : ({...state}..remove(id));
    syncToBackend(ref, (b) => b.setFlag(table, column, id, on), rollback: () => state = before);
  }
}

class BookmarksNotifier extends _FlagSetNotifier {
  BookmarksNotifier() : super('bookmarks', 'item_id');
}

final bookmarksProvider = NotifierProvider<BookmarksNotifier, Set<String>>(BookmarksNotifier.new);

// ---------------------------------------------------------------- Leaderboard & lencana
class LeaderboardNotifier extends Notifier<Map<String, int>> {
  @override
  Map<String, int> build() => _remote(ref) ? {} : {...seedLeaderboard};

  void replaceAll(Map<String, int> scores) => state = scores;

  /// Poin pemain lain/bot hanya di layar; poin sendiri disimpan ke database.
  void addPoints(String name, int points) => state = {...state, name: (state[name] ?? 0) + points};

  void recordMine({required String name, required int points, required int correct, required int total}) {
    addPoints(name, points);
    syncToBackend(ref, (b) => b.insertScore(name: name, points: points, correct: correct, total: total));
  }
}

final leaderboardProvider = NotifierProvider<LeaderboardNotifier, Map<String, int>>(LeaderboardNotifier.new);

class BadgesNotifier extends Notifier<Map<String, Set<String>>> {
  @override
  Map<String, Set<String>> build() => {};
  int gamesPlayed(String userId) => _games[userId] ?? 0;
  final Map<String, int> _games = {};

  void restore(String userId, Set<String> badges, int games) {
    _games[userId] = games;
    state = {...state, userId: badges};
  }

  void recordGame(String userId, {required int correct, required int total, required double avgSeconds}) {
    _games[userId] = (_games[userId] ?? 0) + 1;
    final b = {...?state[userId]};
    if (total > 0 && correct / total >= 0.8) b.add('Jagoan Gizi');
    if (_games[userId]! >= 3) b.add('Sahabat Posyandu');
    if (correct > 0 && avgSeconds <= 5) b.add('Kilat');
    state = {...state, userId: b};
    if (b.isNotEmpty) syncToBackend(ref, (be) => be.insertBadges(b));
  }
}

final badgesProvider = NotifierProvider<BadgesNotifier, Map<String, Set<String>>>(BadgesNotifier.new);

// ---------------------------------------------------------------- Anak terpilih
/// Anak yang sedang dipilih di Beranda orang tua (chip nama anak).
class SelectedChild extends Notifier<String?> {
  @override
  String? build() => null;
  void select(String id) => state = id;
}

final selectedChildProvider = NotifierProvider<SelectedChild, String?>(SelectedChild.new);

/// Anak aktif milik orang tua yang login (pilihan chip, atau anak pertama).
final activeChildProvider = Provider<Child?>((ref) {
  final user = ref.watch(currentUserProvider);
  if (user == null) return null;
  final mine = ref.watch(childrenProvider).where((c) => c.parentId == user.id).toList();
  final sel = ref.watch(selectedChildProvider);
  return mine.where((c) => c.id == sel).firstOrNull ?? mine.firstOrNull;
});

// ---------------------------------------------------------------- Catatan konsultasi & jadwal kontrol
class ConsultNotesNotifier extends Notifier<List<ConsultNote>> {
  @override
  List<ConsultNote> build() {
    if (_remote(ref)) return [];
    final now = DateTime.now();
    return [
      ConsultNote(
        id: 'n_seed',
        threadId: 't_seed',
        parentId: 'u_rani',
        doctorId: 'u_sarah',
        childId: 'c_abiyu',
        title: 'Deteksi Dini Stunting',
        date: DateTime(now.year, now.month, now.day, 13, 42).subtract(const Duration(days: 7)),
        keterangan: 'Deteksi dini stunting (anak 6 bulan). Panjang badan 62,3 cm dan berat badan 6,5 kg. '
            'Panjang badan anak di bawah standar WHO. Diperlukan evaluasi asupan nutrisi, riwayat kesehatan, '
            'dan pola makan untuk intervensi stunting.',
        diagnosis: 'Risiko stunting – panjang badan kurang dari standar usia',
        anjuran: 'Lanjutkan ASI. MPASI 2–3 kali sehari dengan protein hewani setiap makan (telur, ikan, hati ayam) '
            'dan tambahan lemak. Timbang dan ukur rutin setiap bulan.',
        catatan: 'Kontrol ulang dalam 1 bulan. Jika tidak ada peningkatan, rujuk ke spesialis gizi.',
      ),
    ];
  }

  void replaceAll(List<ConsultNote> notes) => state = notes;
  void dropChild(String childId) => state = state.where((n) => n.childId != childId).toList();

  /// Hanya nakes terverifikasi yang menangani percakapan yang boleh menulis catatan (ER-4.2).
  ConsultNote add({
    required AppUser actor,
    required String threadId,
    required String childId,
    required String title,
    required String keterangan,
    required String diagnosis,
    required String anjuran,
    required String catatan,
  }) {
    final t = ref.read(consultProvider).firstWhere((x) => x.id == threadId);
    if (!actor.isVerifiedHealth || actor.id != t.doctorId) {
      throw AccessDenied('Hanya tenaga kesehatan terverifikasi yang menangani konsultasi ini yang dapat menulis catatan.');
    }
    if (title.trim().isEmpty || diagnosis.trim().isEmpty) {
      throw ArgumentError('Judul dan diagnosis wajib diisi.');
    }
    final n = ConsultNote(
      id: newId('n'),
      threadId: threadId,
      parentId: t.parentId,
      doctorId: actor.id,
      childId: childId,
      title: title.trim(),
      date: DateTime.now(),
      keterangan: keterangan.trim(),
      diagnosis: diagnosis.trim(),
      anjuran: anjuran.trim(),
      catatan: catatan.trim(),
    );
    state = [...state, n];
    syncToBackend(ref, (b) => b.insertNote(n), rollback: () => state = state.where((x) => x.id != n.id).toList());
    return n;
  }
}

final consultNotesProvider = NotifierProvider<ConsultNotesNotifier, List<ConsultNote>>(ConsultNotesNotifier.new);

class AppointmentsNotifier extends Notifier<List<Appointment>> {
  @override
  List<Appointment> build() {
    if (_remote(ref)) return [];
    final now = DateTime.now();
    final day = DateTime(now.year, now.month, now.day);
    return [
      Appointment(
        id: 'ap_seed',
        childId: 'c_abiyu',
        doctorId: 'u_sarah',
        date: day.add(const Duration(days: 5, hours: 9)),
        location: 'Puskesmas Kalideres',
      ),
      Appointment(
        id: 'ap_seed_video',
        childId: 'c_alya',
        doctorId: 'u_sarah',
        date: day.add(const Duration(days: 2, hours: 10)),
        kind: VisitKind.video,
        location: 'Konsultasi daring',
        note: 'Bahas variasi MPASI dan porsi protein hewani.',
      ),
    ];
  }

  void replaceAll(List<Appointment> list) => state = list;
  void dropChild(String childId) => state = state.where((a) => a.childId != childId).toList();

  Appointment byId(String id) => state.firstWhere((a) => a.id == id);

  void _check(AppUser actor, DateTime date, {String? ignoreId}) {
    if (!actor.isVerifiedHealth) throw AccessDenied('Hanya tenaga kesehatan terverifikasi yang dapat mengatur jadwal.');
    if (!date.isAfter(DateTime.now())) throw ArgumentError('Pilih waktu yang belum lewat.');
    final clash = state.any((a) =>
        a.id != ignoreId &&
        a.doctorId == actor.id &&
        a.status == VisitStatus.terjadwal &&
        a.date.difference(date).inMinutes.abs() < 30);
    // Aturan yang sama ditegakkan trigger validate_appointment di database.
    if (clash) throw ArgumentError('Jadwal berdekatan dengan sesi lain. Beri jeda 30 menit.');
  }

  /// Jadwal baru: kontrol tatap muka, atau konsultasi video/telepon (desain Tenakes).
  Appointment schedule({
    required AppUser actor,
    required String childId,
    required DateTime date,
    VisitKind kind = VisitKind.kontrol,
    String location = '',
    String note = '',
  }) {
    _check(actor, date);
    final a = Appointment(
      id: newId('ap'),
      childId: childId,
      doctorId: actor.id,
      date: date,
      kind: kind,
      location: location.trim().isEmpty ? (kind.isConsultation ? 'Konsultasi daring' : 'Posyandu') : location.trim(),
      note: note.trim(),
    );
    state = [...state, a];
    syncToBackend(ref, (b) => b.insertAppointment(a), rollback: () => state = state.where((x) => x.id != a.id).toList());
    return a;
  }

  Appointment _update(AppUser actor, Appointment updated) {
    final old = byId(updated.id);
    if (old.doctorId != actor.id || !actor.isVerifiedHealth) throw AccessDenied('Hanya nakes pembuat jadwal yang dapat mengubahnya.');
    if (old.status != VisitStatus.terjadwal) throw ArgumentError('Jadwal yang sudah ${old.status.label.toLowerCase()} tidak dapat diubah.');
    final before = state;
    state = [for (final a in state) a.id == updated.id ? updated : a];
    syncToBackend(ref, (b) => b.updateAppointment(updated), rollback: () => state = before);
    return updated;
  }

  Appointment reschedule({required AppUser actor, required String id, required DateTime date, String? location, String? note}) {
    _check(actor, date, ignoreId: id);
    return _update(actor, byId(id).copyWith(date: date, location: location?.trim(), note: note?.trim()));
  }

  Appointment cancel({required AppUser actor, required String id}) =>
      _update(actor, byId(id).copyWith(status: VisitStatus.dibatalkan));

  /// Selesaikan sesi; [note] berisi ringkasan hasil konsultasi.
  Appointment complete({required AppUser actor, required String id, String? note}) =>
      _update(actor, byId(id).copyWith(status: VisitStatus.selesai, note: note?.trim()));
}

final appointmentsProvider = NotifierProvider<AppointmentsNotifier, List<Appointment>>(AppointmentsNotifier.new);

/// Jadwal terdekat yang masih terjadwal (belum lewat, tidak dibatalkan) untuk seorang anak.
final nextAppointmentProvider = Provider.family<Appointment?, String>((ref, childId) {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final list = ref
      .watch(appointmentsProvider)
      .where((a) => a.childId == childId && a.status == VisitStatus.terjadwal && !a.date.isBefore(today))
      .toList()
    ..sort((a, b) => a.date.compareTo(b.date));
  return list.firstOrNull;
});

// ---------------------------------------------------------------- Rekomendasi gizi (nakes → orang tua)
class RecommendationsNotifier extends Notifier<List<Recommendation>> {
  @override
  List<Recommendation> build() {
    if (_remote(ref)) return [];
    return [
      Recommendation(
        id: 'rec_seed',
        childId: 'c_abiyu',
        doctorId: 'u_sarah',
        body: 'Tambahkan protein hewani di setiap makan (telur, ikan, hati ayam) dan minyak/santan 1 sdt per porsi. '
            'Timbang ulang di posyandu bulan depan.',
        date: DateTime.now().subtract(const Duration(days: 6)),
      ),
    ];
  }

  void replaceAll(List<Recommendation> list) => state = list;
  void dropChild(String childId) => state = state.where((r) => r.childId != childId).toList();

  Recommendation add({required AppUser actor, required String childId, required String body}) {
    if (!actor.isVerifiedHealth) throw AccessDenied('Hanya tenaga kesehatan terverifikasi yang dapat menulis rekomendasi.');
    if (body.trim().isEmpty) throw ArgumentError('Isi catatan rekomendasi terlebih dahulu.');
    if (body.trim().length > 2000) throw ArgumentError('Rekomendasi maksimal 2000 karakter.');
    final r = Recommendation(id: newId('rec'), childId: childId, doctorId: actor.id, body: body.trim(), date: DateTime.now());
    state = [...state, r];
    syncToBackend(ref, (b) => b.insertRecommendation(r), rollback: () => state = state.where((x) => x.id != r.id).toList());
    return r;
  }
}

final recommendationsProvider = NotifierProvider<RecommendationsNotifier, List<Recommendation>>(RecommendationsNotifier.new);

/// Rekomendasi terbaru untuk seorang anak (null bila belum ada).
final latestRecommendationProvider = Provider.family<Recommendation?, String>((ref, childId) {
  final list = ref.watch(recommendationsProvider).where((r) => r.childId == childId).toList()
    ..sort((a, b) => a.date.compareTo(b.date));
  return list.lastOrNull;
});

// ---------------------------------------------------------------- Reels
class LikesNotifier extends _FlagSetNotifier {
  LikesNotifier() : super('reel_likes', 'reel_id');
  @override
  void toggle(String id) {
    super.toggle(id);
    _refreshStatsSoon(ref);
  }
}

// ---------------------------------------------------------------- Reels: jumlah suka & komentar (v0.9)
void _refreshStatsSoon(Ref ref) {
  if (!_remote(ref)) return;
  Future<void>.delayed(const Duration(milliseconds: 400), () => ref.invalidate(reelStatsProvider));
}

/// (suka, komentar) per reel dari server; mode lokal: dihitung dari data di memori.
final reelStatsProvider = FutureProvider<Map<String, (int, int)>>((ref) async {
  final b = ref.watch(backendProvider);
  if (b == null) {
    final likes = ref.watch(likesProvider);
    final comments = ref.watch(reelCommentsProvider);
    final ids = {...likes, ...comments.keys};
    return {for (final id in ids) id: (likes.contains(id) ? 1 : 0, comments[id]?.length ?? 0)};
  }
  return b.reelStats();
});

/// Komentar yang sudah dimuat, per reel.
class ReelCommentsNotifier extends Notifier<Map<String, List<ReelComment>>> {
  @override
  Map<String, List<ReelComment>> build() => {};

  Future<void> load(String reelId) async {
    final b = ref.read(backendProvider);
    if (b == null) {
      state = {...state, reelId: state[reelId] ?? []};
      return;
    }
    state = {...state, reelId: await b.comments(reelId)};
  }

  Future<void> add({required AppUser me, required String reelId, required String text}) async {
    final body = text.trim();
    if (body.isEmpty) throw ArgumentError('Tulis komentar terlebih dahulu.');
    if (body.length > 500) throw ArgumentError('Komentar maksimal 500 karakter.');
    if (me.role == Role.admin || (me.role == Role.health && !me.verified)) {
      throw AccessDenied('Akun ini tidak dapat menulis komentar.');
    }
    final b = ref.read(backendProvider);
    final c = b == null
        ? ReelComment(id: newId('k'), reelId: reelId, userId: me.id, authorName: me.name, authorRole: me.role, body: body, createdAt: DateTime.now())
        : await b.addComment(reelId, body);
    state = {...state, reelId: [...?state[reelId], c]};
    _refreshStatsSoon(ref);
  }

  /// Penulis menghapus komentarnya; nakes terverifikasi & admin boleh memoderasi.
  Future<void> remove({required AppUser me, required ReelComment c}) async {
    final mod = me.role == Role.admin || me.isVerifiedHealth;
    if (c.userId != me.id && !mod) throw AccessDenied('Hanya penulis atau moderator yang dapat menghapus komentar.');
    await ref.read(backendProvider)?.deleteComment(c.id);
    state = {...state, c.reelId: [for (final x in state[c.reelId] ?? <ReelComment>[]) if (x.id != c.id) x]};
    _refreshStatsSoon(ref);
  }
}

final reelCommentsProvider = NotifierProvider<ReelCommentsNotifier, Map<String, List<ReelComment>>>(ReelCommentsNotifier.new);

/// Laporan komentar (v0.9.3): pengguna melapor, admin meninjau.
class ReportedCommentsNotifier extends AsyncNotifier<List<ReportedComment>> {
  /// Mode lokal: laporan disimpan di memori (id komentar → pelapor → alasan).
  final _local = <String, (ReelComment, Map<String, ReportReason>)>{};

  @override
  Future<List<ReportedComment>> build() async {
    if (ref.watch(currentUserProvider)?.role != Role.admin) return const [];
    final b = ref.read(backendProvider);
    if (b != null) return b.reportedComments();
    return [for (final (c, r) in _local.values) ReportedComment(comment: c, reasons: r.values.toList())];
  }

  Future<void> report({required AppUser me, required ReelComment c, required ReportReason reason}) async {
    if (c.userId == me.id) throw ArgumentError('Ini komentar Anda sendiri. Hapus saja bila perlu.');
    final b = ref.read(backendProvider);
    if (b != null) return b.reportComment(c.id, reason);
    final (_, reports) = _local.putIfAbsent(c.id, () => (c, {}));
    if (reports.containsKey(me.id)) throw ArgumentError('Komentar ini sudah Anda laporkan.');
    reports[me.id] = reason;
    ref.invalidateSelf();
  }

  /// Admin menghapus komentarnya, atau menutup laporan dan membiarkan komentar tampil.
  Future<void> resolve({required AppUser me, required ReportedComment report, required bool deleteComment}) async {
    if (me.role != Role.admin) throw AccessDenied('Hanya admin yang dapat meninjau laporan.');
    if (deleteComment) {
      await ref.read(reelCommentsProvider.notifier).remove(me: me, c: report.comment);
    } else {
      await ref.read(backendProvider)?.dismissReports(report.comment.id);
    }
    _local.remove(report.comment.id);
    ref.invalidateSelf();
    await future;
  }
}

final reportedCommentsProvider = AsyncNotifierProvider<ReportedCommentsNotifier, List<ReportedComment>>(ReportedCommentsNotifier.new);

final likesProvider = NotifierProvider<LikesNotifier, Set<String>>(LikesNotifier.new);

/// Video edukasi singkat unggahan tenaga kesehatan (terbaru di depan).
/// Mode lokal: video diputar dari URL sementara browser dan hilang saat halaman dimuat ulang.
class EduVideosNotifier extends Notifier<List<Reel>> {
  static const maxBytes = 50 * 1024 * 1024;
  static const maxSeconds = 180;

  @override
  List<Reel> build() => [];

  void replaceAll(List<Reel> videos) => state = videos;

  /// Mengembalikan pesan kesalahan, atau null bila video boleh diunggah.
  static String? validate({required String title, required Set<Role> audience, required int sizeBytes, required int seconds}) {
    if (title.trim().length < 3) return 'Judul video minimal 3 karakter.';
    if (title.trim().length > 120) return 'Judul video maksimal 120 karakter.';
    if (audience.isEmpty || !audience.every((r) => r == Role.parent || r == Role.teen)) {
      return 'Pilih sasaran penonton: orang tua dan/atau remaja.';
    }
    if (sizeBytes > maxBytes) return 'Ukuran video maksimal 50 MB. Kompres atau potong video terlebih dahulu.';
    if (seconds < 1) return 'Durasi video tidak terbaca. Gunakan format MP4 (H.264).';
    if (seconds > maxSeconds) return 'Video singkat maksimal 3 menit (durasi video ini ${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}).';
    return null;
  }

  Future<Reel> upload({
    required AppUser actor,
    required String title,
    required String caption,
    required Set<Role> audience,
    required Uint8List bytes,
    required String mime,
    required String extension,
    required int seconds,
    required String localUrl,
  }) async {
    if (!actor.isVerifiedHealth) throw AccessDenied('Hanya tenaga kesehatan terverifikasi yang dapat mengunggah video.');
    final err = validate(title: title, audience: audience, sizeBytes: bytes.length, seconds: seconds);
    if (err != null) throw ArgumentError(err);
    final id = newId('v');
    var url = localUrl;
    String? path;
    final b = ref.read(backendProvider);
    if (b != null) {
      final uploaded = await b.uploadVideo(
        id: id,
        title: title.trim(),
        caption: caption.trim(),
        audience: audience,
        seconds: seconds,
        bytes: bytes,
        mime: mime,
        extension: extension,
      );
      (url, path) = (uploaded.url, uploaded.path);
    }
    final reel = Reel.video(
      id: id,
      author: actor.name,
      authorId: actor.id,
      title: title.trim(),
      caption: caption.trim(),
      audience: audience,
      seconds: seconds,
      videoUrl: url,
      storagePath: path,
      createdAt: DateTime.now(),
    );
    state = [reel, ...state.where((x) => x.id != id)];
    return reel;
  }

  /// Pengunggah atau admin boleh menghapus video.
  void remove({required AppUser actor, required String id}) {
    final v = state.firstWhere((x) => x.id == id);
    if (v.authorId != actor.id && actor.role != Role.admin) throw AccessDenied('Hanya pengunggah atau admin yang dapat menghapus video ini.');
    final before = state;
    state = state.where((x) => x.id != id).toList();
    syncToBackend(ref, (b) => b.deleteVideo(id: v.id, storagePath: v.storagePath), rollback: () => state = before);
  }
}

final eduVideosProvider = NotifierProvider<EduVideosNotifier, List<Reel>>(EduVideosNotifier.new);

/// Data milik pengguna yang dikosongkan saat keluar (mode database).
void _resetUserData(Ref ref) {
  ref
    ..invalidate(usersProvider)
    ..invalidate(childrenProvider)
    ..invalidate(measurementsProvider)
    ..invalidate(foodLogProvider)
    ..invalidate(consultProvider)
    ..invalidate(consultNotesProvider)
    ..invalidate(appointmentsProvider)
    ..invalidate(recommendationsProvider)
    ..invalidate(leaderboardProvider)
    ..invalidate(badgesProvider)
    ..invalidate(bookmarksProvider)
    ..invalidate(likesProvider)
    ..invalidate(eduVideosProvider)
    ..invalidate(selectedChildProvider)
    ..invalidate(posyanduProvider)
    ..invalidate(reportedCommentsProvider);
}
