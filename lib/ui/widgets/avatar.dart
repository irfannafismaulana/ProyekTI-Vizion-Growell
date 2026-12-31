import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../models.dart';
import '../../state/providers.dart';
import '../../util/files.dart';
import '../theme/theme.dart';

/// Foto bulat (pengguna/anak) dengan cadangan inisial. Foto disimpan di bucket
/// privat `avatars`; mode lokal membaca dari memori.
class PhotoAvatar extends ConsumerWidget {
  const PhotoAvatar({super.key, required this.path, required this.name, this.size = 44, this.onTap, this.tooltip, this.editBadge = false});

  final String? path;
  final String name;
  final double size;
  final VoidCallback? onTap;
  final String? tooltip;

  /// Tampilkan lencana kamera kecil (foto dapat diganti).
  final bool editBadge;

  static String initials(String name) {
    final words = name
        .replaceAll(RegExp(r'\b(dr|Dr|drg|Ns|Bd)\.\s*'), '')
        .split(RegExp(r'[\s,]+'))
        .where((w) => w.isNotEmpty && w[0].toUpperCase() != w[0].toLowerCase())
        .toList();
    if (words.isEmpty) return '?';
    return words.take(2).map((w) => w[0].toUpperCase()).join();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = path;
    ImageProvider? image;
    if (p != null) {
      final local = ref.watch(localPhotosProvider)[p];
      if (local != null) {
        image = MemoryImage(local);
      } else {
        final url = ref.watch(photoUrlProvider(p)).value;
        if (url != null) image = NetworkImage(url);
      }
    }
    final fallback = Center(
      child: Text(initials(name), style: (size >= 64 ? GwText.titleL : GwText.label).copyWith(color: GwColors.brandStrong)),
    );
    Widget circle = Container(
      width: size,
      height: size,
      clipBehavior: Clip.antiAlias,
      decoration: const BoxDecoration(color: GwColors.brandSoft, shape: BoxShape.circle),
      child: image == null
          ? fallback
          : Image(image: image, fit: BoxFit.cover, width: size, height: size, errorBuilder: (_, _, _) => fallback),
    );
    if (editBadge) {
      final badge = (size * 0.36).clamp(18.0, 30.0);
      circle = Stack(
        clipBehavior: Clip.none,
        children: [
          circle,
          Positioned(
            right: -2,
            bottom: -2,
            child: Container(
              width: badge,
              height: badge,
              decoration: BoxDecoration(
                color: GwColors.brand,
                shape: BoxShape.circle,
                border: Border.all(color: GwColors.surface, width: 2),
              ),
              child: Icon(Icons.photo_camera_rounded, size: badge * 0.55, color: GwColors.onBrand),
            ),
          ),
        ],
      );
    }
    final semantic = Semantics(label: tooltip ?? 'Foto $name', image: true, child: circle);
    if (onTap == null) return semantic;
    final tappable = InkWell(customBorder: const CircleBorder(), onTap: onTap, child: semantic);
    return tooltip == null ? tappable : Tooltip(message: tooltip!, child: tappable);
  }
}

class UserAvatar extends StatelessWidget {
  const UserAvatar({super.key, required this.user, this.size = 44, this.onTap, this.tooltip, this.editBadge = false});
  final AppUser user;
  final double size;
  final VoidCallback? onTap;
  final String? tooltip;
  final bool editBadge;
  @override
  Widget build(BuildContext context) =>
      PhotoAvatar(path: user.avatarPath, name: user.name, size: size, onTap: onTap, tooltip: tooltip, editBadge: editBadge);
}

class ChildAvatar extends StatelessWidget {
  const ChildAvatar({super.key, required this.child, this.size = 44, this.onTap, this.tooltip, this.editBadge = false});
  final Child child;
  final double size;
  final VoidCallback? onTap;
  final String? tooltip;
  final bool editBadge;
  @override
  Widget build(BuildContext context) =>
      PhotoAvatar(path: child.photoPath, name: child.name, size: size, onTap: onTap, tooltip: tooltip, editBadge: editBadge);
}

/// Hasil lembar "Ganti foto".
sealed class PhotoChoice {
  const PhotoChoice();
}

class PhotoPicked extends PhotoChoice {
  const PhotoPicked(this.file);
  final PickedBytes file;
}

class PhotoRemoved extends PhotoChoice {
  const PhotoRemoved();
}

/// Ambil satu foto, diperkecil agar sisi terpanjangnya paling besar [maxSide] piksel.
Future<PickedBytes?> pickPhoto(ImageSource source, {double maxSide = 800}) async {
  final x = await ImagePicker().pickImage(source: source, maxWidth: maxSide, maxHeight: maxSide, imageQuality: 85);
  if (x == null) return null;
  final bytes = await x.readAsBytes();
  final name = x.name.contains('.') ? x.name : '${x.name}.jpg';
  return PickedBytes(bytes: bytes, name: name, mime: x.mimeType ?? mimeOfImage(name) ?? 'image/jpeg');
}

/// Lembar bawah: ambil foto, pilih dari galeri, atau hapus foto.
Future<PhotoChoice?> showPhotoSheet(BuildContext context, {required String title, required Widget preview, required bool hasPhoto}) {
  return showModalBottomSheet<PhotoChoice>(
    context: context,
    isScrollControlled: true,
    builder: (c) {
      Future<void> pick(ImageSource s) async {
        try {
          final f = await pickPhoto(s);
          if (f != null && c.mounted) Navigator.pop(c, PhotoPicked(f));
        } catch (_) {
          if (c.mounted) {
            ScaffoldMessenger.of(c).showSnackBar(const SnackBar(content: Text('Kamera atau galeri tidak dapat dibuka di perangkat ini.')));
          }
        }
      }

      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(GwSpace.screen, 0, GwSpace.screen, GwSpace.s4),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(child: preview),
              const SizedBox(height: GwSpace.s3),
              Text(
                title,
                textAlign: TextAlign.center,
                style: GwText.titleM.copyWith(color: GwColors.textPrimary),
              ),
              const SizedBox(height: GwSpace.s5),
              Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: () => pick(ImageSource.camera),
                      icon: const Icon(Icons.photo_camera_outlined),
                      label: const Text('Ambil foto'),
                    ),
                  ),
                  const SizedBox(width: GwSpace.s3),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => pick(ImageSource.gallery),
                      icon: const Icon(Icons.photo_library_outlined),
                      label: const Text('Pilih dari galeri'),
                    ),
                  ),
                ],
              ),
              if (hasPhoto) ...[
                const SizedBox(height: GwSpace.s2),
                TextButton.icon(
                  style: TextButton.styleFrom(foregroundColor: GwColors.kurangFg),
                  onPressed: () => Navigator.pop(c, const PhotoRemoved()),
                  icon: const Icon(Icons.delete_outline_rounded),
                  label: const Text('Hapus foto'),
                ),
              ],
              const SizedBox(height: GwSpace.s3),
              Container(
                padding: const EdgeInsets.all(GwSpace.s3),
                decoration: const BoxDecoration(color: GwColors.subtle, borderRadius: GwRadius.rMd),
                child: Row(
                  children: [
                    const Icon(Icons.lock_outline_rounded, size: 18, color: GwColors.textMuted),
                    const SizedBox(width: GwSpace.s2),
                    Expanded(
                      child: Text(
                        'Foto hanya terlihat oleh Anda dan tenaga kesehatan yang memantau.',
                        style: GwText.caption.copyWith(color: GwColors.textMuted),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}

/// Alur lengkap ganti foto profil pengguna yang sedang masuk.
Future<void> changeMyPhoto(BuildContext context, WidgetRef ref) async {
  final me = ref.read(currentUserProvider);
  if (me == null) return;
  final choice = await showPhotoSheet(
    context,
    title: 'Foto profil',
    preview: UserAvatar(user: me, size: 96),
    hasPhoto: me.avatarPath != null,
  );
  if (choice == null || !context.mounted) return;
  await _run(
    context,
    () => ref.read(usersProvider.notifier).setAvatar(me: me, file: choice is PhotoPicked ? choice.file : null),
    choice is PhotoPicked ? 'Foto profil diperbarui.' : 'Foto profil dihapus.',
  );
}

/// Alur lengkap ganti foto anak (khusus orang tuanya).
Future<void> changeChildPhoto(BuildContext context, WidgetRef ref, Child child) async {
  final me = ref.read(currentUserProvider);
  if (me == null) return;
  final choice = await showPhotoSheet(
    context,
    title: 'Foto ${child.name}',
    preview: ChildAvatar(child: child, size: 96),
    hasPhoto: child.photoPath != null,
  );
  if (choice == null || !context.mounted) return;
  await _run(
    context,
    () => ref.read(childrenProvider.notifier).setPhoto(me: me, childId: child.id, file: choice is PhotoPicked ? choice.file : null),
    choice is PhotoPicked ? 'Foto ${child.name} diperbarui.' : 'Foto ${child.name} dihapus.',
  );
}

Future<void> _run(BuildContext context, Future<void> Function() action, String ok) async {
  final messenger = ScaffoldMessenger.of(context);
  try {
    await action();
    messenger.showSnackBar(SnackBar(content: Text(ok)));
  } catch (e) {
    final msg = switch (e) {
      ArgumentError(:final message) => '$message',
      AccessDenied(:final message) => message,
      _ => describeBackendError(e),
    };
    messenger.showSnackBar(SnackBar(content: Text(msg), backgroundColor: GwColors.kurangFg));
  }
}
