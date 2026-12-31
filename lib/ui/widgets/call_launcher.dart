import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../models.dart';
import '../../state/providers.dart';
import '../theme/theme.dart';

/// Panggilan suara/video konsultasi (v0.9) memakai Jitsi Meet: gratis, berjalan di
/// web & Android tanpa memasang SDK. Pembuat ruang masuk sekali (Google/GitHub/
/// Facebook) sesuai aturan meet.jit.si; peserta lain cukup membuka tautannya.
final _rng = Random.secure();

/// Nama ruang acak yang sulit ditebak, atau tetap untuk satu jadwal ([key]).
String callRoomUrl({required bool video, String? key}) {
  final id = key == null
      ? List.generate(12, (_) => 'abcdefghjkmnpqrstuvwxyz23456789'[_rng.nextInt(31)]).join()
      : key.replaceAll(RegExp(r'[^A-Za-z0-9]'), '');
  final base = 'https://meet.jit.si/GrowellKonsultasi$id';
  return video ? base : '$base#config.startWithVideoMuted=true';
}

/// Kirim undangan ke chat [threadId] lalu buka ruang panggilan.
/// Mengembalikan false bila ruang panggilan tidak bisa dibuka.
Future<bool> startConsultCall(
  BuildContext context,
  WidgetRef ref, {
  required AppUser me,
  required String threadId,
  required bool video,
  String? roomKey,
  String? label,
}) async {
  final messenger = ScaffoldMessenger.of(context);
  final url = callRoomUrl(video: video, key: roomKey);
  final kind = video ? 'video call' : 'panggilan suara';
  try {
    ref.read(consultProvider.notifier).send(
          sender: me,
          threadId: threadId,
          text: '${label ?? 'Mengajak $kind'}. Ketuk tautan ini untuk bergabung: $url',
        );
  } catch (e) {
    messenger.showSnackBar(SnackBar(content: Text(describeBackendError(e)), backgroundColor: GwColors.kurangFg));
    return false;
  }
  final ok = await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
  if (!ok) {
    messenger.showSnackBar(const SnackBar(content: Text('Ruang panggilan tidak dapat dibuka. Tautannya sudah dikirim di chat.')));
  }
  return ok;
}

/// Buka ruang panggilan untuk jadwal (orang tua & nakes memakai ruang yang sama).
Future<bool> joinScheduledCall(Appointment a) =>
    launchUrl(Uri.parse(callRoomUrl(video: a.kind == VisitKind.video, key: a.id)), mode: LaunchMode.externalApplication);
