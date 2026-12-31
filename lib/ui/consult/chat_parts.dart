import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../models.dart';
import '../../state/providers.dart';
import '../theme/theme.dart';
import '../widgets/widgets.dart';

/// Bagian chat yang dipakai bersama halaman orang tua dan nakes (v0.9.3).

String _error(Object e) => switch (e) {
      ArgumentError(:final message) => '$message',
      AccessDenied(:final message) => message,
      _ => describeBackendError(e),
    };

/// Tandai percakapan terbaca setelah bingkai ini selesai digambar.
void markReadAfterBuild(WidgetRef ref, {required AppUser me, required ConsultThread thread}) {
  if (thread.unreadFor(me.id) == 0) return;
  WidgetsBinding.instance.addPostFrameCallback((_) {
    if (ref.context.mounted) ref.read(consultProvider.notifier).markRead(me: me, threadId: thread.id);
  });
}

/// Daftar chat yang selalu terbuka di pesan terbaru dan mengikutinya saat ada pesan baru.
/// Percakapan pendek tetap rata atas.
class LatestFirstList extends StatelessWidget {
  const LatestFirstList({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Align(
        alignment: Alignment.topCenter,
        child: ListView(reverse: true, shrinkWrap: true, padding: const EdgeInsets.all(GwSpace.s4), children: children.reversed.toList()),
      );
}

/// Isi gelembung pesan: teks, foto, atau keterangan pesan terhapus.
/// Tekan lama pesan sendiri untuk menghapusnya.
class MessageContent extends ConsumerWidget {
  const MessageContent({super.key, required this.message, required this.threadId, required this.me, required this.color, required this.linkColor});

  final Message message;
  final String threadId;
  final AppUser me;
  final Color color;
  final Color linkColor;

  Future<void> _delete(BuildContext context, WidgetRef ref) async {
    final messenger = ScaffoldMessenger.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Hapus pesan ini?'),
        content: const Text('Pesan dihapus untuk Anda dan lawan bicara.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Batal')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Hapus')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await ref.read(consultProvider.notifier).deleteMessage(me: me, threadId: threadId, message: message);
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(_error(e)), backgroundColor: GwColors.kurangFg));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (message.deleted) {
      return Text(message.text, style: GwText.bodyM.copyWith(color: color, fontStyle: FontStyle.italic));
    }
    final content = message.imagePath == null
        ? LinkText(message.text, style: GwText.bodyL.copyWith(color: color), linkColor: linkColor)
        : ChatPhoto(path: message.imagePath!);
    if (message.senderId != me.id) return content;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onLongPress: () => _delete(context, ref),
      child: Semantics(hint: 'Tekan lama untuk menghapus', child: content),
    );
  }
}

/// Foto chat; ketuk untuk memperbesar.
class ChatPhoto extends ConsumerWidget {
  const ChatPhoto({super.key, required this.path});
  final String path;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final local = ref.watch(localPhotosProvider)[path];
    final url = local == null ? ref.watch(chatPhotoUrlProvider(path)) : null;
    Widget note(String t) => Center(child: Text(t, textAlign: TextAlign.center, style: GwText.caption.copyWith(color: GwColors.textMuted)));
    Widget image(BoxFit fit) {
      if (local != null) return Image.memory(local, fit: fit, gaplessPlayback: true);
      if (url?.value case final u?) {
        return Image.network(u, fit: fit, gaplessPlayback: true, errorBuilder: (_, _, _) => note('Foto tidak dapat dimuat'));
      }
      return url?.hasError ?? false ? note('Foto tidak dapat dimuat') : const Center(child: CircularProgressIndicator());
    }

    return Semantics(
      button: true,
      label: 'Foto, ketuk untuk memperbesar',
      child: GestureDetector(
        onTap: () => showDialog<void>(
          context: context,
          builder: (c) => Dialog(
            insetPadding: const EdgeInsets.all(GwSpace.s3),
            child: Stack(children: [
              InteractiveViewer(child: image(BoxFit.contain)),
              Positioned(
                right: GwSpace.s1,
                top: GwSpace.s1,
                child: IconCircle(Icons.close_rounded, tooltip: 'Tutup foto', onTap: () => Navigator.pop(c)),
              ),
            ]),
          ),
        ),
        child: ClipRRect(
          borderRadius: GwRadius.rMd,
          child: Container(width: 220, height: 220, color: GwColors.subtle, child: image(BoxFit.cover)),
        ),
      ),
    );
  }
}

/// Tombol kirim foto dari kamera atau galeri.
class ChatPhotoButton extends ConsumerStatefulWidget {
  const ChatPhotoButton({super.key, required this.threadId});
  final String threadId;
  @override
  ConsumerState<ChatPhotoButton> createState() => _ChatPhotoButtonState();
}

class _ChatPhotoButtonState extends ConsumerState<ChatPhotoButton> {
  bool _busy = false;

  Future<void> _pick() async {
    final messenger = ScaffoldMessenger.of(context);
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (c) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(leading: const Icon(Icons.photo_camera_outlined), title: const Text('Ambil foto'), onTap: () => Navigator.pop(c, ImageSource.camera)),
          ListTile(leading: const Icon(Icons.photo_library_outlined), title: const Text('Pilih dari galeri'), onTap: () => Navigator.pop(c, ImageSource.gallery)),
        ]),
      ),
    );
    if (source == null || !mounted) return;
    setState(() => _busy = true);
    try {
      final file = await pickPhoto(source, maxSide: 1600);
      if (file != null) {
        await ref
            .read(consultProvider.notifier)
            .sendPhoto(sender: ref.read(currentUserProvider)!, threadId: widget.threadId, file: file);
      }
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(_error(e)), backgroundColor: GwColors.kurangFg));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => IconButton(
        tooltip: 'Kirim foto',
        onPressed: _busy ? null : _pick,
        icon: _busy
            ? const SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2))
            : const Icon(Icons.add_photo_alternate_outlined),
      );
}

/// Penanda jumlah pesan belum dibaca.
class UnreadBadge extends StatelessWidget {
  const UnreadBadge(this.count, {super.key});
  final int count;
  @override
  Widget build(BuildContext context) => count == 0
      ? const SizedBox.shrink()
      : Semantics(label: '$count pesan belum dibaca', excludeSemantics: true, child: Badge(label: Text('$count baru'), backgroundColor: GwColors.brand));
}
