import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models.dart';
import '../../state/providers.dart';
import '../common.dart' show popOrGo;
import '../theme/theme.dart';
import '../widgets/widgets.dart';

/// Panggilan suara / video dengan tenaga kesehatan (v0.9) lewat Jitsi Meet.
/// Orang tua menekan "Mulai": undangan berisi tautan dikirim ke chat agar
/// tenaga kesehatan bisa bergabung, lalu ruang panggilan dibuka.
class CallPage extends ConsumerStatefulWidget {
  const CallPage({super.key, required this.doctorId, this.video = false});
  final String doctorId;
  final bool video;
  @override
  ConsumerState<CallPage> createState() => _CallPageState();
}

class _CallPageState extends ConsumerState<CallPage> {
  late bool _video = widget.video;
  bool _busy = false;
  bool _started = false;

  Future<void> _start(AppUser me) async {
    setState(() => _busy = true);
    try {
      final t = await ref.read(consultProvider.notifier).ensureThreadAsParent(parent: me, doctorId: widget.doctorId);
      if (!mounted) return;
      final ok = await startConsultCall(context, ref, me: me, threadId: t.id, video: _video);
      if (mounted) setState(() => _started = ok);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(describeBackendError(e)), backgroundColor: GwColors.kurangFg));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(currentUserProvider);
    final d = ref.watch(usersProvider).where((u) => u.id == widget.doctorId).firstOrNull;
    if (me == null || d == null) {
      return Scaffold(appBar: AppBar(), body: const Center(child: Text('Tenaga kesehatan tidak ditemukan.')));
    }
    Widget step(int n, String text) => Padding(
          padding: const EdgeInsets.only(bottom: GwSpace.s2),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Container(
              width: 24,
              height: 24,
              alignment: Alignment.center,
              decoration: const BoxDecoration(color: GwColors.brandSoft, shape: BoxShape.circle),
              child: Text('$n', style: GwText.caption.copyWith(color: GwColors.brandStrong, fontWeight: FontWeight.w700)),
            ),
            const SizedBox(width: GwSpace.s3),
            Expanded(child: Text(text, style: GwText.bodyM.copyWith(color: GwColors.textSecondary))),
          ]),
        );
    return Scaffold(
      appBar: AppBar(title: Text(_video ? 'Video call' : 'Panggilan suara')),
      body: ListView(padding: const EdgeInsets.all(GwSpace.screen), children: [
        Center(child: UserAvatar(user: d, size: 112)),
        const SizedBox(height: GwSpace.s4),
        Text(d.name, textAlign: TextAlign.center, style: GwText.titleL.copyWith(color: GwColors.textPrimary)),
        if (d.specialty != null || d.workplace != null)
          Text([d.specialty, d.workplace].whereType<String>().join(' · '),
              textAlign: TextAlign.center, style: GwText.bodyM.copyWith(color: GwColors.textMuted)),
        const SizedBox(height: GwSpace.s5),
        SegmentedButton<bool>(
          segments: const [
            ButtonSegment(value: true, icon: Icon(Icons.videocam_outlined), label: Text('Video')),
            ButtonSegment(value: false, icon: Icon(Icons.call_outlined), label: Text('Suara')),
          ],
          selected: {_video},
          onSelectionChanged: (s) => setState(() => _video = s.first),
        ),
        const SizedBox(height: GwSpace.s5),
        LeafCard(
          padding: const EdgeInsets.all(GwSpace.s4),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('Cara kerja', style: GwText.titleS.copyWith(color: GwColors.textPrimary)),
            const SizedBox(height: GwSpace.s3),
            step(1, 'Tautan ruang panggilan dikirim ke chat ${d.name.split(',').first} agar bisa bergabung.'),
            step(2, 'Ruang panggilan terbuka di Jitsi Meet. Pertama kali, masuk sekali dengan akun Google untuk memulai.'),
            step(3, 'Izinkan akses mikrofon${_video ? ' dan kamera' : ''} saat diminta.'),
          ]),
        ),
        const SizedBox(height: GwSpace.s5),
        FilledButton.icon(
          onPressed: _busy ? null : () => _start(me),
          icon: Icon(_video ? Icons.videocam_rounded : Icons.call_rounded),
          label: Text(_busy ? 'Menyiapkan...' : (_started ? 'Buka ruang panggilan lagi' : 'Mulai ${_video ? 'video call' : 'panggilan suara'}')),
        ),
        if (_started) ...[
          const SizedBox(height: GwSpace.s3),
          Text('Undangan sudah dikirim ke chat. Bila tenaga kesehatan belum bergabung, tunggu sebentar atau kirim pesan.',
              textAlign: TextAlign.center, style: GwText.caption.copyWith(color: GwColors.textMuted)),
        ],
        const SizedBox(height: GwSpace.s2),
        TextButton(onPressed: () => popOrGo(context, '/app?tab=2'), child: const Text('Kembali ke konsultasi')),
      ]),
    );
  }
}
