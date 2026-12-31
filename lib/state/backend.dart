import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderListenable;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/zscore.dart';
import '../data/seed.dart';
import '../models.dart';
import 'providers.dart';

/// Pembaca provider generik; bisa `ref.read` (Notifier) atau `container.read`.
typedef Reader = T Function<T>(ProviderListenable<T> provider);

/// Null = mode lokal (data contoh di memori, dipakai uji otomatis).
/// Terisi bila aplikasi dijalankan dengan --dart-define SUPABASE_URL & SUPABASE_PUBLISHABLE_KEY.
final backendProvider = Provider<SupabaseBackend?>((ref) => null);

// ---------------------------------------------------------------- Pesan gagal sinkron
class SyncErrorNotifier extends Notifier<String?> {
  @override
  String? build() => null;
  void report(String message) => state = message;
}

final syncErrorProvider = NotifierProvider<SyncErrorNotifier, String?>(SyncErrorNotifier.new);

// ---------------------------------------------------------------- Push masuk saat aplikasi terbuka (PRD F8)
typedef PushMessage = ({String title, String body, String? route, DateTime at});

class PushMessageNotifier extends Notifier<PushMessage?> {
  @override
  PushMessage? build() => null;
  void show(String title, String body, String? route) => state = (title: title, body: body, route: route, at: DateTime.now());
}

final pushMessageProvider = NotifierProvider<PushMessageNotifier, PushMessage?>(PushMessageNotifier.new);

/// Pesan ramah untuk kesalahan dari Supabase.
String describeBackendError(Object e) {
  if (e is PostgrestException) {
    if (e.code == '42501') return 'Ditolak database (hak akses/RLS): ${e.message}';
    if (e.code == '23514' || e.code == 'P0001') return e.message;
    if (e.code == '23505') return 'Data sudah ada.';
    return 'Gagal menyimpan ke database: ${e.message}';
  }
  if (e is AuthException) return e.message;
  if (e is StorageException) {
    if (e.statusCode == '413') return 'Ukuran video melebihi batas penyimpanan (maks. 50 MB).';
    if (e.statusCode == '403') return 'Ditolak penyimpanan (hak akses): hanya nakes terverifikasi yang dapat mengunggah video.';
    return 'Gagal mengunggah berkas: ${e.message}';
  }
  return 'Gagal terhubung ke database: $e';
}

/// Perubahan sudah diterapkan di layar; tulis ke database di latar belakang.
/// Bila gagal, kembalikan keadaan semula dan tampilkan pesan.
void syncToBackend(Ref ref, Future<void> Function(SupabaseBackend b) write, {void Function()? rollback}) {
  final b = ref.read(backendProvider);
  if (b == null) return;
  unawaited(write(b).catchError((Object e) {
    rollback?.call();
    ref.read(syncErrorProvider.notifier).report(describeBackendError(e));
  }));
}

String ymd(DateTime d) => '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
double _num(Object? v) => (v as num).toDouble();
DateTime _ts(Object? v) => DateTime.parse(v as String).toLocal();

/// Email akun demo untuk rute `/demo/<userId>` pada mode database.
const demoEmails = {
  'u_rani': 'rani@demo.id',
  'u_fitri': 'fitri@demo.id',
  'u_wulan': 'wulan@demo.id',
  'u_dina': 'dina@demo.id',
  'u_irfan': 'irfan@demo.id',
  'u_siti': 'siti@demo.id',
  'u_budi': 'budi@demo.id',
  'u_sarah': 'sarah@demo.id',
  'u_rina': 'rina@demo.id',
  'u_candra': 'candra@demo.id',
  'u_dewi': 'dewi@demo.id',
  'u_admin': 'admin@demo.id',
};

/// Akses ke Supabase (PostgreSQL + Auth + Realtime). Semua query disaring RLS di server.
class SupabaseBackend {
  SupabaseBackend(this.client, {required this.url, this.key = ''});
  final SupabaseClient client;
  final String url;

  /// Publishable key; dipakai klien sementara saat memeriksa kata sandi lama.
  final String key;
  RealtimeChannel? _channel;
  final Map<String, Timer> _debounce = {};

  String? get userId => client.auth.currentUser?.id;

  // ------------------------------------------------------------ Auth
  Future<void> signIn(String email, String password) =>
      client.auth.signInWithPassword(email: email.trim(), password: password);

  /// Mengembalikan true bila langsung masuk (konfirmasi email nonaktif di lokal).
  Future<bool> signUp({required String email, required String password, required Map<String, dynamic> data}) async {
    final r = await client.auth.signUp(email: email.trim(), password: password, data: data);
    return r.session != null;
  }

  Future<void> signOut() async {
    await unsubscribe();
    await client.auth.signOut();
  }

  Future<void> requestPasswordReset(String email) => client.auth.resetPasswordForEmail(email.trim());

  Future<void> verifyResetCode(String email, String code) =>
      client.auth.verifyOTP(type: OtpType.recovery, email: email.trim(), token: code.trim());

  Future<void> setNewPassword(String password) async {
    await client.auth.updateUser(UserAttributes(password: password));
    await client.auth.signOut();
  }

  // ------------------------------------------------------------ Muat data
  Future<List<AppUser>> _profiles() async {
    final rows = await client.from('profiles').select();
    return [
      for (final r in rows)
        AppUser(
          id: r['id'] as String,
          name: r['name'] as String,
          email: r['email'] as String,
          password: '',
          role: Role.values.byName(r['role'] as String),
          strNumber: r['str_number'] as String?,
          verified: r['verified'] as bool,
          title: r['title'] as String?,
          specialty: r['specialty'] as String?,
          experienceYears: r['experience_years'] as int?,
          workplace: r['workplace'] as String?,
          strDocumentPath: r['str_document_path'] as String?,
          strReviewNote: r['str_review_note'] as String?,
          avatarPath: r['avatar_path'] as String?,
          consentVersion: r['consent_version'] as String?,
          consentAt: r['consent_at'] == null ? null : DateTime.parse(r['consent_at'] as String),
        ),
    ];
  }

  Future<(List<Child>, List<Measurement>)> _childrenAndMeasurements() async {
    final (cRows, mRows) = await (
      client.from('children').select().order('created_at', ascending: true).order('id', ascending: true),
      client.from('measurements').select().order('measured_on', ascending: true),
    ).wait;
    final kids = [
      for (final r in cRows)
        Child(
          id: r['id'] as String,
          parentId: r['parent_id'] as String,
          name: r['name'] as String,
          sex: Sex.values.byName(r['sex'] as String),
          birthDate: DateTime.parse(r['birth_date'] as String),
          posyandu: r['posyandu'] as String,
          region: regionOfPosyandu[r['posyandu']] ?? '-',
          photoPath: r['photo_path'] as String?,
        ),
    ];
    final byId = {for (final c in kids) c.id: c};
    final ms = <Measurement>[];
    for (final r in mRows) {
      final child = byId[r['child_id']];
      if (child == null) continue;
      final date = DateTime.parse(r['measured_on'] as String);
      final w = _num(r['weight_kg']), h = _num(r['height_cm']);
      ms.add(Measurement(
        id: r['id'] as String,
        childId: child.id,
        date: date,
        weightKg: w,
        heightCm: h,
        result: assess(sex: child.sex, birthDate: child.birthDate, measuredAt: date, weightKg: w, heightCm: h),
        photoPath: r['photo_path'] as String?,
      ));
    }
    return (kids, ms);
  }

  Future<List<FoodEntry>> _food() async {
    final rows = await client.from('food_entries').select();
    return [
      for (final r in rows)
        FoodEntry(
          id: r['id'] as String,
          childId: r['child_id'] as String,
          date: DateTime.parse(r['eaten_on'] as String),
          meal: Meal.values.byName(r['meal'] as String),
          foodId: r['food_id'] as String,
          grams: _num(r['grams']),
          photoPath: r['photo_path'] as String?,
        ),
    ];
  }

  Future<List<ConsultThread>> _threads() async {
    final rows = await client.from('consult_threads').select('id, parent_id, doctor_id, consult_messages(sender_id, body, sent_at)').order('created_at', ascending: true);
    return [
      for (final r in rows)
        ConsultThread(
          id: r['id'] as String,
          parentId: r['parent_id'] as String,
          doctorId: r['doctor_id'] as String,
          messages: [
            for (final m in (r['consult_messages'] as List).cast<Map<String, dynamic>>())
              Message(senderId: m['sender_id'] as String, text: m['body'] as String, time: _ts(m['sent_at'])),
          ]..sort((a, b) => a.time.compareTo(b.time)),
        ),
    ];
  }

  Future<List<ConsultNote>> _notes(List<ConsultThread> threads) async {
    final rows = await client.from('consult_notes').select().order('created_at', ascending: true);
    final parentOf = {for (final t in threads) t.id: t.parentId};
    return [
      for (final r in rows)
        ConsultNote(
          id: r['id'] as String,
          threadId: r['thread_id'] as String,
          parentId: parentOf[r['thread_id']] ?? '',
          doctorId: r['doctor_id'] as String,
          childId: r['child_id'] as String,
          title: r['title'] as String,
          date: _ts(r['created_at']),
          keterangan: r['keterangan'] as String,
          diagnosis: r['diagnosis'] as String,
          anjuran: r['anjuran'] as String,
          catatan: r['catatan'] as String,
        ),
    ];
  }

  Future<List<Appointment>> _appointments() async {
    final rows = await client.from('appointments').select();
    return [
      for (final r in rows)
        Appointment(
          id: r['id'] as String,
          childId: r['child_id'] as String,
          doctorId: r['doctor_id'] as String,
          date: _ts(r['scheduled_at']),
          kind: VisitKind.values.byName(r['kind'] as String),
          location: r['location'] as String,
          note: r['note'] as String,
          status: VisitStatus.values.byName(r['status'] as String),
        ),
    ];
  }

  Future<Map<String, int>> _leaderboard() async {
    final rows = await client.from('weekly_leaderboard').select();
    return {for (final r in rows) r['display_name'] as String: r['points'] as int};
  }

  Future<(Set<String>, int)> _badges() async {
    final uid = userId!;
    final (rows, games) = await (
      client.from('user_badges').select('badge').eq('user_id', uid),
      client.from('quiz_scores').select('id').eq('user_id', uid),
    ).wait;
    return ({for (final r in rows) r['badge'] as String}, games.length);
  }

  Future<Set<String>> _ids(String table, String column) async {
    final rows = await client.from(table).select(column);
    return {for (final r in rows) r[column] as String};
  }

  // ------------------------------------------------------------ Video edukasi
  static const videoBucket = 'edu-videos';

  /// Terbaru di depan; nama pengunggah diambil dari profil nakes (terlihat semua pengguna).
  Future<List<Reel>> _videos(List<AppUser> users) async {
    final rows = await client.from('edu_videos').select().order('created_at', ascending: false);
    final names = {for (final u in users) u.id: u.name};
    final storage = client.storage.from(videoBucket);
    return [
      for (final r in rows)
        Reel.video(
          id: r['id'] as String,
          author: names[r['author_id']] ?? 'Tenaga kesehatan',
          authorId: r['author_id'] as String,
          title: r['title'] as String,
          caption: r['caption'] as String,
          audience: {for (final a in r['audience'] as List) Role.values.byName(a as String)},
          seconds: r['duration_seconds'] as int,
          videoUrl: storage.getPublicUrl(r['storage_path'] as String),
          storagePath: r['storage_path'] as String,
          createdAt: _ts(r['created_at']),
        ),
    ];
  }

  /// Unggah berkas ke Storage (folder milik nakes) lalu simpan metadatanya.
  /// Bila penyimpanan metadata ditolak, berkas yang terlanjur terunggah dihapus kembali.
  Future<({String url, String path})> uploadVideo({
    required String id,
    required String title,
    required String caption,
    required Set<Role> audience,
    required int seconds,
    required Uint8List bytes,
    required String mime,
    required String extension,
  }) async {
    final path = '$userId/$id.$extension';
    final storage = client.storage.from(videoBucket);
    await storage.uploadBinary(path, bytes, fileOptions: FileOptions(contentType: mime));
    try {
      await client.from('edu_videos').insert({
        'id': id,
        'title': title,
        'caption': caption,
        'audience': [for (final r in audience) r.name],
        'storage_path': path,
        'duration_seconds': seconds,
        'size_bytes': bytes.length,
      });
    } catch (_) {
      await storage.remove([path]).catchError((Object _) => <FileObject>[]);
      rethrow;
    }
    return (url: storage.getPublicUrl(path), path: path);
  }

  // ------------------------------------------------------------ Berkas privat (PRD F2)
  static const strBucket = 'str-documents';

  /// Unggah dokumen STR ke folder sendiri lalu catat jalurnya di profil.
  Future<String> uploadStrDocument({required Uint8List bytes, required String mime, required String extension}) async {
    final path = '$userId/str-${DateTime.now().millisecondsSinceEpoch}.$extension';
    await client.storage.from(strBucket).uploadBinary(path, bytes, fileOptions: FileOptions(contentType: mime));
    await client.from('profiles').update({'str_document_path': path, 'str_review_note': null}).eq('id', userId!);
    return path;
  }

  // ------------------------------------------------------------ Foto profil (v0.8)
  static const avatarBucket = 'avatars';

  /// Unggah foto ke folder `u/<id pengguna>` atau `c/<id anak>`; mengembalikan jalurnya.
  Future<String> uploadPhoto({required String folder, required Uint8List bytes, required String mime, required String extension}) async {
    final path = '$folder/${DateTime.now().millisecondsSinceEpoch}.$extension';
    await client.storage.from(avatarBucket).uploadBinary(path, bytes, fileOptions: FileOptions(contentType: mime, upsert: true));
    return path;
  }

  Future<void> removePhoto(String path) async {
    await client.storage.from(avatarBucket).remove([path]);
  }

  Future<void> setAvatarPath(String? path) => client.from('profiles').update({'avatar_path': path}).eq('id', userId!);

  Future<void> setChildPhotoPath(String childId, String? path) =>
      client.from('children').update({'photo_path': path}).eq('id', childId);

  Future<void> updateProfile({required String name, String? workplace}) => client
      .from('profiles')
      .update({'name': name, 'workplace': ?workplace}).eq('id', userId!);

  /// Ganti kata sandi pengguna yang sedang masuk. Sandi lama diperiksa lewat klien
  /// sementara (tanpa menyimpan sesi) agar sesi aplikasi tidak ikut berganti, yang
  /// akan memuat ulang halaman dan menghilangkan pesan konfirmasi.
  Future<void> changePassword({required String email, required String current, required String next}) async {
    final probe = SupabaseClient(url, key, authOptions: const AuthClientOptions(autoRefreshToken: false));
    try {
      await probe.auth.signInWithPassword(email: email, password: current);
    } finally {
      await probe.dispose();
    }
    await client.auth.updateUser(UserAttributes(password: next));
  }

  // ------------------------------------------------------------ Persetujuan & akun (v0.9)
  Future<void> recordConsent(String version) =>
      client.from('profiles').update({'consent_version': version, 'consent_at': DateTime.now().toUtc().toIso8601String()}).eq('id', userId!);

  /// Hapus akun sendiri beserta semua datanya (Edge Function `account`).
  Future<void> deleteAccount() async {
    final r = await client.functions.invoke('account', body: {'action': 'delete', 'confirm': 'HAPUS'});
    if (r.status != 200) throw StateError('Akun gagal dihapus (${r.status}).');
    await unsubscribe();
    await client.auth.signOut();
  }

  // ------------------------------------------------------------ Reels: suka & komentar (v0.9)
  /// Jumlah suka & komentar per reel (dihitung server).
  Future<Map<String, (int, int)>> reelStats() async {
    final rows = await client.rpc('reel_stats') as List<dynamic>;
    return {
      for (final r in rows.cast<Map<String, dynamic>>())
        r['reel_id'] as String: ((r['likes'] as num).toInt(), (r['comments'] as num).toInt()),
    };
  }

  ReelComment _comment(Map<String, dynamic> r) => ReelComment(
        id: r['id'] as String,
        reelId: r['reel_id'] as String,
        userId: r['user_id'] as String,
        authorName: r['author_name'] as String,
        authorRole: r['author_role'] == null ? null : Role.values.byName(r['author_role'] as String),
        body: r['body'] as String,
        createdAt: DateTime.parse(r['created_at'] as String).toLocal(),
      );

  Future<List<ReelComment>> comments(String reelId) async {
    final rows = await client.from('reel_comments').select().eq('reel_id', reelId).order('created_at', ascending: true);
    return [for (final r in rows) _comment(r)];
  }

  Future<ReelComment> addComment(String reelId, String body) async {
    final r = await client.from('reel_comments').insert({'reel_id': reelId, 'body': body}).select().single();
    return _comment(r);
  }

  Future<void> deleteComment(String id) => client.from('reel_comments').delete().eq('id', id);

  /// Tautan sementara untuk berkas privat (dicek RLS Storage).
  Future<String> signedUrl(String bucket, String path, {int seconds = 300}) =>
      client.storage.from(bucket).createSignedUrl(path, seconds);

  Future<void> deleteVideo({required String id, String? storagePath}) async {
    await client.from('edu_videos').delete().eq('id', id);
    if (storagePath != null) await client.storage.from(videoBucket).remove([storagePath]);
  }

  /// Muat semua data yang boleh dilihat pengguna yang sedang masuk.
  Future<void> loadAll(Reader read) async {
    final (users, cm, food, threads, appts, lb, badges, saved, liked) = await (
      _profiles(),
      _childrenAndMeasurements(),
      _food(),
      _threads(),
      _appointments(),
      _leaderboard(),
      _badges(),
      _ids('bookmarks', 'item_id'),
      _ids('reel_likes', 'reel_id'),
    ).wait;
    final (notes, videos, recs) = await (_notes(threads), _videos(users), _recommendations()).wait;
    read(usersProvider.notifier).replaceAll(users);
    read(eduVideosProvider.notifier).replaceAll(videos);
    read(childrenProvider.notifier).replaceAll(cm.$1);
    read(measurementsProvider.notifier).replaceAll(cm.$2);
    read(foodLogProvider.notifier).replaceAll(food);
    read(consultProvider.notifier).replaceAll(threads);
    read(consultNotesProvider.notifier).replaceAll(notes);
    read(appointmentsProvider.notifier).replaceAll(appts);
    read(leaderboardProvider.notifier).replaceAll(lb);
    read(badgesProvider.notifier).restore(userId!, badges.$1, badges.$2);
    read(bookmarksProvider.notifier).replaceAll(saved);
    read(likesProvider.notifier).replaceAll(liked);
    read(recommendationsProvider.notifier).replaceAll(recs);
  }

  // ------------------------------------------------------------ Realtime
  /// Dengarkan perubahan dari pengguna lain (chat, catatan, jadwal, verifikasi, pengukuran).
  void subscribe(Reader read) {
    unawaited(unsubscribe());
    void later(String key, Future<void> Function() reload) {
      _debounce[key]?.cancel();
      _debounce[key] = Timer(const Duration(milliseconds: 300), () => reload().catchError((Object _) {}));
    }

    Future<void> threads() async {
      final t = await _threads();
      read(consultProvider.notifier).replaceAll(t);
      read(consultNotesProvider.notifier).replaceAll(await _notes(t));
    }

    final reloaders = <String, Future<void> Function()>{
      'profiles': () async => read(usersProvider.notifier).replaceAll(await _profiles()),
      'children': () async {
        final (c, m) = await _childrenAndMeasurements();
        read(childrenProvider.notifier).replaceAll(c);
        read(measurementsProvider.notifier).replaceAll(m);
      },
      'consult_threads': threads,
      'consult_messages': threads,
      'consult_notes': threads,
      'appointments': () async => read(appointmentsProvider.notifier).replaceAll(await _appointments()),
      'child_recommendations': () async => read(recommendationsProvider.notifier).replaceAll(await _recommendations()),
      'edu_videos': () async => read(eduVideosProvider.notifier).replaceAll(await _videos(read(usersProvider))),
    };
    reloaders['measurements'] = reloaders['children']!;

    var ch = client.channel('growell-changes');
    for (final e in reloaders.entries) {
      final group = e.key == 'measurements' ? 'children' : (e.key.startsWith('consult_') ? 'consult' : e.key);
      ch = ch.onPostgresChanges(
        event: PostgresChangeEvent.all,
        schema: 'public',
        table: e.key,
        callback: (_) => later(group, e.value),
      );
    }
    _channel = ch..subscribe();
  }

  Future<void> unsubscribe() async {
    final c = _channel;
    _channel = null;
    for (final t in _debounce.values) {
      t.cancel();
    }
    if (c != null) await client.removeChannel(c);
  }

  // ------------------------------------------------------------ Tulis data
  Future<void> insertChild(Child c) => client.from('children').insert({
        'id': c.id,
        'parent_id': c.parentId,
        'name': c.name,
        'sex': c.sex.name,
        'birth_date': ymd(c.birthDate),
        'posyandu': c.posyandu,
      });

  Future<void> insertMeasurement(Measurement m, {required String source}) => client.from('measurements').insert({
        'id': m.id,
        'child_id': m.childId,
        'measured_on': ymd(m.date),
        'weight_kg': m.weightKg,
        'height_cm': m.heightCm,
        'source': source,
        'photo_path': m.photoPath,
      });

  Future<void> deleteMeasurement(String id) => client.from('measurements').delete().eq('id', id);

  Future<void> insertFood(List<FoodEntry> entries) => client.from('food_entries').insert([
        for (final e in entries)
          {
            'id': e.id,
            'child_id': e.childId,
            'eaten_on': ymd(e.date),
            'meal': e.meal.name,
            'food_id': e.foodId,
            'grams': e.grams,
            'photo_path': e.photoPath,
          },
      ]);

  Future<void> deleteFood(String id) => client.from('food_entries').delete().eq('id', id);

  Future<void> insertThread(ConsultThread t) =>
      client.from('consult_threads').insert({'id': t.id, 'parent_id': t.parentId, 'doctor_id': t.doctorId});

  /// Minta server mengirim push ke penerima (PRD F8). Gagal diam-diam: push bersifat tambahan.
  void _notify(Map<String, dynamic> body) =>
      unawaited(client.functions.invoke('notify', body: body).then((_) {}, onError: (Object _) {}));

  Future<void> insertMessage(String threadId, String text) async {
    await client.from('consult_messages').insert({'thread_id': threadId, 'sender_id': userId, 'body': text});
    _notify({'type': 'message', 'thread_id': threadId});
  }

  Future<void> insertNote(ConsultNote n) async {
    await _insertNote(n);
    _notify({'type': 'note', 'id': n.id});
  }

  Future<void> _insertNote(ConsultNote n) => client.from('consult_notes').insert({
        'id': n.id,
        'thread_id': n.threadId,
        'child_id': n.childId,
        'doctor_id': n.doctorId,
        'title': n.title,
        'keterangan': n.keterangan,
        'diagnosis': n.diagnosis,
        'anjuran': n.anjuran,
        'catatan': n.catatan,
      });

  Future<void> insertAppointment(Appointment a) async {
    await client.from('appointments').insert({
      'id': a.id,
      'child_id': a.childId,
      'doctor_id': a.doctorId,
      'scheduled_at': a.date.toUtc().toIso8601String(),
      'kind': a.kind.name,
      'location': a.location,
      'note': a.note,
    });
    _notify({'type': 'appointment', 'id': a.id});
  }

  /// Ubah waktu/lokasi/catatan, batalkan, atau selesaikan jadwal (RLS: nakes pembuatnya).
  Future<void> updateAppointment(Appointment a) => client.from('appointments').update({
        'scheduled_at': a.date.toUtc().toIso8601String(),
        'location': a.location,
        'note': a.note,
        'status': a.status.name,
      }).eq('id', a.id);

  Future<List<Recommendation>> _recommendations() async {
    final rows = await client.from('child_recommendations').select().order('created_at', ascending: true);
    return [
      for (final r in rows)
        Recommendation(
          id: r['id'] as String,
          childId: r['child_id'] as String,
          doctorId: r['doctor_id'] as String,
          body: r['body'] as String,
          date: _ts(r['created_at']),
        ),
    ];
  }

  Future<void> insertRecommendation(Recommendation r) =>
      client.from('child_recommendations').insert({'id': r.id, 'child_id': r.childId, 'doctor_id': r.doctorId, 'body': r.body});

  /// Admin meminta nakes memperbaiki dokumen STR.
  Future<void> requestStrRevision(String userId, String note) =>
      client.from('profiles').update({'str_review_note': note}).eq('id', userId);

  Future<void> verifyHealthWorker(String userId) async {
    await client.from('profiles').update({'verified': true, 'str_review_note': null}).eq('id', userId);
    _notify({'type': 'verified', 'user_id': userId});
  }

  Future<void> insertScore({required String name, required int points, required int correct, required int total}) =>
      client.from('quiz_scores').insert({'user_id': userId, 'display_name': name, 'points': points, 'correct': correct, 'total': total});

  Future<void> insertBadges(Set<String> badges) => client.from('user_badges').upsert(
        [for (final b in badges) {'user_id': userId, 'badge': b}],
        onConflict: 'user_id,badge',
        ignoreDuplicates: true,
      );

  Future<void> setFlag(String table, String column, String id, bool on) => on
      ? client.from(table).insert({'user_id': userId, column: id})
      : client.from(table).delete().eq('user_id', userId!).eq(column, id);
}
