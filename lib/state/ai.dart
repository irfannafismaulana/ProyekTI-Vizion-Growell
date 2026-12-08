
import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/status.dart';
import '../models.dart';

/// Kegagalan AI dengan pesan yang bisa ditampilkan ke pengguna.
class AiUnavailable implements Exception {
  AiUnavailable(this.message, {this.code = 'error'});
  final String message;
  final String code;
  @override
  String toString() => message;
}

/// Klien Edge Function `ai` (PRD F6: asisten gizi). Kunci NanoGPT hanya ada di server.
class AiClient {
  AiClient(this.client);
  final SupabaseClient client;

  static Map<String, dynamic> childJson(Child? c, GrowthStatus? status) => {
        if (c != null) ...{
          'name': c.name,
          'age_months': double.parse(c.ageMonths.toStringAsFixed(1)),
          'sex': c.sex.name,
        },
        'status': status?.label ?? 'belum diukur',
      };

  Future<Map<String, dynamic>> _call(Map<String, dynamic> body) async {
    try {
      final r = await client.functions.invoke('ai', body: body);
      return (r.data as Map).cast<String, dynamic>();
    } on FunctionException catch (e) {
      final d = e.details;
      final msg = d is Map ? d['error'] as String? : null;
      final code = d is Map ? (d['code'] as String? ?? 'error') : 'error';
      throw AiUnavailable(msg ?? 'Layanan AI tidak tersedia (${e.status}).', code: code);
    } catch (e) {
      if (e is AiUnavailable) rethrow;
      throw AiUnavailable('Tidak dapat menghubungi layanan AI. Periksa koneksi internet.', code: 'network');
    }
  }

  /// [history]: (dari pengguna?, teks), urut lama → baru; pesan terakhir = pertanyaan.
  Future<String> chat(List<(bool, String)> history, {Child? child, GrowthStatus? status}) async {
    final r = await _call({
      'action': 'chat',
      'messages': [
        for (final (mine, text) in history) {'role': mine ? 'user' : 'assistant', 'content': text},
      ],
      'child': childJson(child, status),
    });
    final reply = (r['reply'] as String?)?.trim() ?? '';
    if (reply.isEmpty) throw AiUnavailable('AI tidak memberi jawaban.');
    return reply;
  }

}
