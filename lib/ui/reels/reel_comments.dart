import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models.dart';
import '../../state/providers.dart';
import '../theme/theme.dart';

/// Lembar komentar Reels (v0.9): tulis, lihat, dan hapus komentar.
/// Penulis menghapus miliknya; nakes terverifikasi & admin memoderasi.
Future<void> showReelComments(BuildContext context, Reel reel) => showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => _CommentsSheet(reel: reel),
    );

class _CommentsSheet extends ConsumerStatefulWidget {
  const _CommentsSheet({required this.reel});
  final Reel reel;
  @override
  ConsumerState<_CommentsSheet> createState() => _CommentsSheetState();
}

class _CommentsSheetState extends ConsumerState<_CommentsSheet> {
  final _text = TextEditingController();
  bool _loading = true;
  bool _sending = false;
  String? _error;
  String? _info;

  @override
  void initState() {
    super.initState();
    ref.read(reelCommentsProvider.notifier).load(widget.reel.id).then(
          (_) => mounted ? setState(() => _loading = false) : null,
          onError: (Object e) => mounted ? setState(() {
            _loading = false;
            _error = describeBackendError(e);
          }) : null,
        );
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  String _msg(Object e) => switch (e) {
        ArgumentError(:final message) => '$message',
        AccessDenied(:final message) => message,
        _ => describeBackendError(e),
      };

  Future<void> _send(AppUser me) async {
    if (_sending) return;
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      await ref.read(reelCommentsProvider.notifier).add(me: me, reelId: widget.reel.id, text: _text.text);
      _text.clear();
    } catch (e) {
      _error = _msg(e);
    }
    if (mounted) setState(() => _sending = false);
  }

  Future<void> _delete(AppUser me, ReelComment c) async {
    try {
      await ref.read(reelCommentsProvider.notifier).remove(me: me, c: c);
    } catch (e) {
      if (mounted) setState(() => _error = _msg(e));
    }
  }

  Future<void> _report(AppUser me, ReelComment c) async {
    final reason = await showDialog<ReportReason>(
      context: context,
      builder: (d) => SimpleDialog(title: const Text('Laporkan komentar'), children: [
        for (final r in ReportReason.values) SimpleDialogOption(onPressed: () => Navigator.pop(d, r), child: Text(r.label)),
      ]),
    );
    if (reason == null || !mounted) return;
    String? error;
    try {
      await ref.read(reportedCommentsProvider.notifier).report(me: me, c: c, reason: reason);
    } catch (e) {
      error = _msg(e);
    }
    if (!mounted) return;
    setState(() {
      _error = error;
      _info = error == null ? 'Laporan dikirim ke admin. Terima kasih.' : null;
    });
  }

  static String _ago(DateTime t) {
    final d = DateTime.now().difference(t);
    if (d.inMinutes < 1) return 'baru saja';
    if (d.inMinutes < 60) return '${d.inMinutes} mnt';
    if (d.inHours < 24) return '${d.inHours} jam';
    return '${d.inDays} hari';
  }

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(currentUserProvider);
    final list = ref.watch(reelCommentsProvider)[widget.reel.id] ?? const <ReelComment>[];
    final canWrite = me != null && me.role != Role.admin && (me.role != Role.health || me.verified);
    final mod = me != null && (me.role == Role.admin || me.isVerifiedHealth);
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.75),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(GwSpace.screen, 0, GwSpace.screen, GwSpace.s2),
              child: Text('Komentar · ${list.length}', style: GwText.titleM.copyWith(color: GwColors.textPrimary)),
            ),
            Flexible(
              child: _loading
                  ? const Padding(padding: EdgeInsets.all(GwSpace.s6), child: Center(child: CircularProgressIndicator()))
                  : list.isEmpty
                      ? Padding(
                          padding: const EdgeInsets.all(GwSpace.s6),
                          child: Text('Belum ada komentar. Jadilah yang pertama bertanya atau berbagi pengalaman.',
                              textAlign: TextAlign.center, style: GwText.bodyM.copyWith(color: GwColors.textMuted)),
                        )
                      : ListView.separated(
                          shrinkWrap: true,
                          padding: const EdgeInsets.symmetric(horizontal: GwSpace.screen),
                          itemCount: list.length,
                          separatorBuilder: (_, _) => const Divider(height: GwSpace.s5),
                          itemBuilder: (_, i) {
                            final c = list[i];
                            final mine = c.userId == me?.id;
                            final nakes = c.authorRole == Role.health;
                            return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Expanded(
                                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                  Row(children: [
                                    Flexible(
                                      child: Text(c.authorName,
                                          maxLines: 1, overflow: TextOverflow.ellipsis, style: GwText.label.copyWith(color: GwColors.textPrimary)),
                                    ),
                                    if (nakes) ...[
                                      const SizedBox(width: GwSpace.s1),
                                      const Icon(Icons.verified_rounded, size: 16, color: GwColors.brand),
                                    ],
                                    const SizedBox(width: GwSpace.s2),
                                    Text(_ago(c.createdAt), style: GwText.caption.copyWith(color: GwColors.textMuted)),
                                  ]),
                                  const SizedBox(height: 2),
                                  Text(c.body, style: GwText.bodyM.copyWith(color: GwColors.textSecondary)),
                                ]),
                              ),
                              if (me != null && !mine && !mod)
                                IconButton(
                                  tooltip: 'Laporkan komentar',
                                  onPressed: () => _report(me, c),
                                  icon: const Icon(Icons.flag_outlined, color: GwColors.textMuted),
                                ),
                              if (me != null && (mine || mod))
                                IconButton(
                                  tooltip: mine ? 'Hapus komentar' : 'Hapus komentar (moderasi)',
                                  onPressed: () => _delete(me, c),
                                  icon: const Icon(Icons.delete_outline_rounded, color: GwColors.textMuted),
                                ),
                            ]);
                          },
                        ),
            ),
            if (_info != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(GwSpace.screen, GwSpace.s2, GwSpace.screen, 0),
                child: Text(_info!, style: GwText.caption.copyWith(color: GwColors.normalFg)),
              ),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(GwSpace.screen, GwSpace.s2, GwSpace.screen, 0),
                child: Text(_error!, style: GwText.caption.copyWith(color: GwColors.kurangFg)),
              ),
            if (canWrite)
              Padding(
                padding: const EdgeInsets.fromLTRB(GwSpace.screen, GwSpace.s3, GwSpace.screen, GwSpace.s3),
                child: Row(children: [
                  Expanded(
                    child: TextField(
                      controller: _text,
                      maxLength: 500,
                      minLines: 1,
                      maxLines: 3,
                      decoration: const InputDecoration(hintText: 'Tulis komentar...', counterText: ''),
                      onSubmitted: (_) => _send(me),
                    ),
                  ),
                  const SizedBox(width: GwSpace.s2),
                  IconButton.filled(
                    tooltip: 'Kirim komentar',
                    onPressed: _sending ? null : () => _send(me),
                    icon: const Icon(Icons.send_rounded),
                  ),
                ]),
              ),
          ]),
        ),
      ),
    );
  }
}
