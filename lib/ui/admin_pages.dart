import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models.dart';
import '../state/backend.dart' show SupabaseBackend;
import '../state/providers.dart';
import 'common.dart';

/// Verifikasi STR tenaga kesehatan oleh admin (Gambar E1, ER-6.5).
class AdminPage extends ConsumerWidget {
  const AdminPage({super.key, this.embedded = false});
  final bool embedded;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(currentUserProvider)!;
    final health = ref.watch(usersProvider).where((u) => u.role == Role.health).toList();
    final pending = health.where((u) => !u.verified).toList();
    final done = health.where((u) => u.verified).toList();
    return Scaffold(
      appBar: AppBar(title: const Text('Verifikasi STR tenaga kesehatan')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        SectionTitle('Menunggu verifikasi (${pending.length})'),
        if (pending.isEmpty) const Text('Tidak ada pengajuan baru.'),
        for (final u in pending)
          Card(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Icon(u.strStatus == 'revision' ? Icons.edit_note : Icons.hourglass_top, color: Colors.orange),
                  const SizedBox(width: 10),
                  Expanded(child: Text(u.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16))),
                ]),
                const SizedBox(height: 6),
                Text('${u.title ?? 'Tenaga kesehatan'} • STR ${u.strNumber}'),
                if (u.strDocumentPath == null)
                  const Text('Dokumen STR belum diunggah', style: TextStyle(color: Colors.orange))
                else
                  InkWell(
                    onTap: () => _openStr(context, ref, u),
                    child: const Padding(
                      padding: EdgeInsets.symmetric(vertical: 4),
                      child: Text('Lihat dokumen STR', style: TextStyle(color: brandBlue, fontWeight: FontWeight.w700, decoration: TextDecoration.underline)),
                    ),
                  ),
                if (u.strStatus == 'revision')
                  Text('Menunggu perbaikan: ${u.strReviewNote}', style: const TextStyle(color: Color(0xFFB42318), fontSize: 13)),
                const SizedBox(height: 8),
                Row(children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => _requestRevision(context, ref, me, u),
                      child: const Text('Minta perbaikan'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton(
                      onPressed: () {
                        try {
                          ref.read(usersProvider.notifier).verifyHealthWorker(actor: me, userId: u.id);
                          showInfo(context, '${u.name} terverifikasi.');
                        } catch (e) {
                          showError(context, e);
                        }
                      },
                      child: const Text('Verifikasi'),
                    ),
                  ),
                ]),
              ]),
            ),
          ),
        SectionTitle('Terverifikasi (${done.length})'),
        for (final u in done)
          Card(
            child: ListTile(
              leading: const Icon(Icons.verified, color: brandBlue),
              title: Text(u.name),
              subtitle: Text('${u.title} • STR ${u.strNumber}'),
            ),
          ),
        const SizedBox(height: 8),
        const Text('Pemeriksaan keaslian STR dilakukan manual oleh Admin (cocokkan nomor STR dengan dokumen).',
            style: TextStyle(fontSize: 11, color: Colors.black54)),
      ]),
    );
  }

  /// Minta nakes memperbaiki dokumen STR (status "Perlu perbaikan").
  Future<void> _requestRevision(BuildContext context, WidgetRef ref, AppUser me, AppUser u) async {
    final note = TextEditingController(text: u.strReviewNote ?? 'Nomor STR pada dokumen belum terbaca jelas. Unggah ulang hasil pindai yang lebih jelas.');
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text('Minta perbaikan STR ${u.name}'),
        content: TextField(controller: note, maxLines: 3, maxLength: 500, decoration: const InputDecoration(labelText: 'Bagian yang perlu diperbaiki')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Batal')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Kirim')),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    try {
      ref.read(usersProvider.notifier).requestStrRevision(actor: me, userId: u.id, note: note.text);
      showInfo(context, 'Permintaan perbaikan dikirim ke ${u.name}.');
    } catch (e) {
      showError(context, e);
    }
  }

  /// Buka dokumen STR lewat tautan sementara 5 menit (bucket privat, hanya admin & pemilik).
  Future<void> _openStr(BuildContext context, WidgetRef ref, AppUser u) async {
    final b = ref.read(backendProvider);
    if (b == null) {
      showInfo(context, 'Mode lokal: ${u.strDocumentPath!.split('/').last} (berkas tidak disimpan).');
      return;
    }
    try {
      final url = await b.signedUrl(SupabaseBackend.strBucket, u.strDocumentPath!);
      await launchUrl(Uri.parse(url), webOnlyWindowName: '_blank');
    } catch (e) {
      if (context.mounted) showError(context, ArgumentError(describeBackendError(e)));
    }
  }
}
