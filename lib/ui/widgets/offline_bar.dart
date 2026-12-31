import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../state/providers.dart';
import '../theme/theme.dart';

/// Pita di bawah layar saat internet mati atau masih ada catatan yang belum terkirim (v0.9.3).
class OfflineBar extends ConsumerWidget {
  const OfflineBar({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final (:offline, :pending) = ref.watch(offlineStatusProvider);
    if (!offline && pending == 0) return const SizedBox.shrink();
    final waiting = pending == 0 ? '' : ' $pending catatan menunggu dikirim.';
    return Material(
      color: GwColors.waspadaBg,
      child: SafeArea(
        top: false,
        child: Semantics(
          liveRegion: true,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: GwSpace.s4, vertical: GwSpace.s2),
            child: Row(children: [
              Icon(offline ? Icons.cloud_off_rounded : Icons.cloud_upload_outlined, size: 18, color: GwColors.waspadaFg),
              const SizedBox(width: GwSpace.s2),
              Expanded(
                child: Text(offline ? 'Tidak ada internet, menampilkan data terakhir.$waiting' : waiting.trim(),
                    style: GwText.caption.copyWith(color: GwColors.waspadaFg)),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}
