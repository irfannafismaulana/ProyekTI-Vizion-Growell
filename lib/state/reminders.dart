import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

/// Pengingat terjadwal di perangkat (TC-13): notifikasi tetap muncul walau
/// aplikasi ditutup, tanpa Firebase/server. Saat ini khusus Android.
class ReminderService {
  ReminderService._();
  static final instance = ReminderService._();

  final _plugin = FlutterLocalNotificationsPlugin();
  bool _ready = false;

  /// Web tidak bisa menjadwalkan notifikasi saat tab ditutup.
  static bool get supported => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  static const _details = NotificationDetails(
    android: AndroidNotificationDetails(
      'pengingat_jadwal',
      'Pengingat jadwal',
      channelDescription: 'Pengingat posyandu, imunisasi, vitamin, dan kontrol dokter',
      importance: Importance.max,
      priority: Priority.high,
    ),
  );

  Future<void> _init() async {
    if (_ready) return;
    tzdata.initializeTimeZones();
    await _plugin.initialize(settings: const InitializationSettings(android: AndroidInitializationSettings('@mipmap/ic_launcher')));
    _ready = true;
  }

  AndroidFlutterLocalNotificationsPlugin? get _android =>
      _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();

  /// Menjadwalkan pengingat. Mengembalikan true bila memakai alarm tepat waktu
  /// (selisih < 1 menit); false bila Android hanya mengizinkan jadwal perkiraan.
  Future<bool> schedule({required int id, required String title, required String body, required DateTime when}) async {
    await _init();
    final android = _android;
    final allowed = await android?.requestNotificationsPermission() ?? true;
    if (!allowed) {
      throw StateError('Izin notifikasi ditolak. Aktifkan di Pengaturan > Aplikasi > Growell > Notifikasi.');
    }
    var exact = await android?.canScheduleExactNotifications() ?? true;
    if (!exact) {
      await android?.requestExactAlarmsPermission();
      exact = await android?.canScheduleExactNotifications() ?? false;
    }
    await _plugin.zonedSchedule(
      id: id,
      // Waktu absolut (UTC): notifikasi muncul tepat pada detik yang sama di zona mana pun.
      scheduledDate: tz.TZDateTime.from(when, tz.UTC),
      notificationDetails: _details,
      androidScheduleMode: exact ? AndroidScheduleMode.exactAllowWhileIdle : AndroidScheduleMode.inexactAllowWhileIdle,
      title: title,
      body: body,
      payload: when.toIso8601String(),
    );
    return exact;
  }

  /// Pengingat yang masih menunggu, langsung dari sistem Android.
  Future<List<PendingNotificationRequest>> pending() async {
    await _init();
    return _plugin.pendingNotificationRequests();
  }

  Future<void> cancel(int id) async {
    await _init();
    await _plugin.cancel(id: id);
  }
}
