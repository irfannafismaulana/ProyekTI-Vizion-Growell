import 'package:flutter/material.dart';

import '../theme/theme.dart';

/// Kartu utama Growell dengan "sudut daun" dan garis tepi tipis.
/// Pakai ini untuk semua kartu baru, jangan membuat BoxDecoration sendiri.
class LeafCard extends StatelessWidget {
  const LeafCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(GwSpace.s4),
    this.onTap,
    this.color = GwColors.surface,
    this.small = false,
    this.clip = false,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final Color color;

  /// Sudut daun versi kecil (baris pilihan, kartu sekunder).
  final bool small;

  /// Potong isi mengikuti sudut (mis. daftar dengan garis pemisah).
  final bool clip;

  @override
  Widget build(BuildContext context) {
    final radius = small ? GwRadius.leafSm : GwRadius.leaf;
    return Material(
      color: color,
      clipBehavior: clip ? Clip.antiAlias : Clip.none,
      shape: RoundedRectangleBorder(borderRadius: radius, side: const BorderSide(color: GwColors.border)),
      child: InkWell(
        onTap: onTap,
        customBorder: RoundedRectangleBorder(borderRadius: radius),
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}

/// Judul bagian: teks kiri, keterangan/aksi kecil di kanan.
class SectionHeader extends StatelessWidget {
  const SectionHeader(this.title, {super.key, this.trailing, this.onTrailingTap});

  final String title;
  final String? trailing;
  final VoidCallback? onTrailingTap;

  @override
  Widget build(BuildContext context) {
    final t = trailing;
    return Padding(
      padding: const EdgeInsets.only(top: GwSpace.s2, bottom: GwSpace.s3),
      child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
        Expanded(child: Text(title, style: GwText.titleS.copyWith(color: GwColors.textPrimary))),
        if (t != null)
          onTrailingTap == null
              ? Text(t, style: GwText.caption.copyWith(color: GwColors.textMuted))
              : InkWell(
                  onTap: onTrailingTap,
                  borderRadius: GwRadius.rSm,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: GwSpace.s1, vertical: GwSpace.s1),
                    child: Text(t, style: GwText.label.copyWith(color: GwColors.brand)),
                  ),
                ),
      ]),
    );
  }
}

/// Lingkaran ikon 40 px (tombol header, ikon baris daftar).
class IconCircle extends StatelessWidget {
  const IconCircle(
    this.icon, {
    super.key,
    this.size = 40,
    this.background = GwColors.surface,
    this.foreground = GwColors.textPrimary,
    this.bordered = true,
    this.onTap,
    this.tooltip,
  });

  final IconData icon;
  final double size;
  final Color background;
  final Color foreground;
  final bool bordered;
  final VoidCallback? onTap;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    final circle = Material(
      color: background,
      shape: CircleBorder(side: bordered ? const BorderSide(color: GwColors.border) : BorderSide.none),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: SizedBox.square(dimension: size, child: Icon(icon, size: size * 0.5, color: foreground)),
      ),
    );
    return tooltip == null ? circle : Tooltip(message: tooltip, child: circle);
  }
}

/// Nada status — selalu dipakai berpasangan latar + teks dari token.
enum GwTone { normal, waspada, kurang, info }

extension GwToneColors on GwTone {
  Color get bg => switch (this) {
        GwTone.normal => GwColors.normalBg,
        GwTone.waspada => GwColors.waspadaBg,
        GwTone.kurang => GwColors.kurangBg,
        GwTone.info => GwColors.infoBg,
      };

  Color get fg => switch (this) {
        GwTone.normal => GwColors.normalFg,
        GwTone.waspada => GwColors.waspadaFg,
        GwTone.kurang => GwColors.kurangFg,
        GwTone.info => GwColors.infoFg,
      };

  /// Tingkat klasifikasi WHO (0 normal … 3 berat) → nada.
  static GwTone fromLevel(int level) => switch (level) {
        0 => GwTone.normal,
        1 => GwTone.waspada,
        _ => GwTone.kurang,
      };
}

/// Lencana status kecil dengan titik warna, mis. "• Pendek".
class StatusBadge extends StatelessWidget {
  const StatusBadge(this.label, this.tone, {super.key});

  final String label;
  final GwTone tone;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: GwSpace.s2 + 2, vertical: GwSpace.s1),
        decoration: BoxDecoration(color: tone.bg, borderRadius: GwRadius.pill),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Container(width: 6, height: 6, decoration: BoxDecoration(color: tone.fg, shape: BoxShape.circle)),
          const SizedBox(width: 6),
          Text(label, style: GwText.caption.copyWith(color: tone.fg, fontWeight: FontWeight.w700)),
        ]),
      );
}
