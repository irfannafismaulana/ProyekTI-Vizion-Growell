import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/quiz_rules.dart';
import '../models.dart';
import '../state/providers.dart';
import '../state/quiz_engine.dart';
import 'common.dart';

// Layar kuis dipecah per tahap (aturan maksimal 800 baris per file):
part 'quiz/quiz_home.dart';
part 'quiz/quiz_room.dart';
part 'quiz/quiz_play.dart';
part 'quiz/quiz_result.dart';

// Tampilan kuis mengikuti desain "Growell • Multiplayer Quiz" dengan token v2 (teal, sudut daun):
// mode 2/4 pemain, lobi dengan status siap, kartu skor pemain, dan hasil pertandingan.

String _diff(Difficulty d) => switch (d) {
  Difficulty.mudah => 'Mudah',
  Difficulty.sedang => 'Sedang',
  Difficulty.sulit => 'Sulit',
};

/// Warna pemain per urutan: teal, ungu, kuning tua, hijau (pasangan teks + latar dari token).
const _playerColors = [
  (GwColors.brand, GwColors.brandSoft),
  (GwColors.ukurFg, GwColors.ukurBg),
  (GwColors.waspadaFg, GwColors.waspadaBg),
  (GwColors.normalFg, GwColors.normalBg),
];

(Color, Color) _colorOf(QuizSession s, Player p) => _playerColors[s.players.indexWhere((x) => x.id == p.id).clamp(0, 3)];

String _shown(Player p) => p.name.replaceFirst('Bot ', '');

String _modeLabel(int capacity) => capacity == 2 ? 'Mode 2 pemain' : 'Mode 4 pemain';

/// Keluar dari ruang setelah frame selesai: mengubah state kuis di tengah
/// pembangunan ulang navigator (saat halaman ditutup) memicu layar error merah.
void _leaveAfterFrame(WidgetRef ref) {
  final engine = ref.read(quizProvider.notifier);
  WidgetsBinding.instance.addPostFrameCallback((_) => engine.leave());
}

// ---------------------------------------------------------------- Komponen bersama
/// Kepala teal dengan sudut daun di kanan-bawah, judul, subjudul, dan bilah progres opsional.
class _QuizHeader extends StatelessWidget {
  const _QuizHeader({required this.title, required this.subtitle, this.progress, this.onBack});
  final String title;
  final String subtitle;
  final double? progress;
  final VoidCallback? onBack;
  @override
  Widget build(BuildContext context) {
    Widget bubble(double size) => Container(
          width: size,
          height: size,
          decoration: BoxDecoration(shape: BoxShape.circle, color: GwColors.onBrand.withValues(alpha: 0.1)),
        );
    return Container(
      decoration: const BoxDecoration(
        color: GwColors.brand,
        borderRadius: BorderRadius.only(bottomRight: Radius.circular(GwRadius.xl), bottomLeft: Radius.circular(GwRadius.sm)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Positioned(right: -30, top: 30, child: bubble(110)),
          Positioned(right: 30, top: -20, child: bubble(60)),
          const Positioned(right: 26, top: 74, child: Icon(Icons.star_rounded, color: GwColors.star, size: 26)),
          Padding(
            padding: EdgeInsets.fromLTRB(onBack == null ? GwSpace.s6 : GwSpace.s3, MediaQuery.paddingOf(context).top + GwSpace.s4,
                GwSpace.s6, progress == null ? GwSpace.s8 : GwSpace.s6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    if (onBack != null) ...[
                      Material(
                        color: GwColors.onBrand.withValues(alpha: 0.18),
                        shape: const CircleBorder(),
                        child: InkWell(
                          customBorder: const CircleBorder(),
                          onTap: onBack,
                          child: const SizedBox(
                            width: 40,
                            height: 40,
                            child: Icon(Icons.chevron_left_rounded, color: GwColors.onBrand, size: 28, semanticLabel: 'Kembali'),
                          ),
                        ),
                      ),
                      const SizedBox(width: GwSpace.s3),
                    ],
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(title, style: GwText.titleL.copyWith(color: GwColors.onBrand)),
                          const SizedBox(height: GwSpace.s1),
                          Text(subtitle, style: GwText.bodyM.copyWith(color: GwColors.onBrand)),
                        ],
                      ),
                    ),
                  ],
                ),
                if (progress != null) ...[
                  const SizedBox(height: GwSpace.s4),
                  ClipRRect(
                    borderRadius: GwRadius.pill,
                    child: LinearProgressIndicator(
                      value: progress!.clamp(0.0, 1.0),
                      minHeight: 7,
                      color: GwColors.onBrand,
                      backgroundColor: GwColors.onBrand.withValues(alpha: 0.3),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Kartu kuis: sudut daun kecil + garis tepi, seperti kartu lain di Growell.
class _Card extends StatelessWidget {
  const _Card({required this.child, this.padding = const EdgeInsets.all(GwSpace.s4), this.color = GwColors.surface, this.border, this.onTap, this.margin});
  final Widget child;
  final EdgeInsets padding;
  final Color color;
  final Color? border;
  final VoidCallback? onTap;
  final EdgeInsets? margin;
  @override
  Widget build(BuildContext context) => Padding(
        padding: margin ?? const EdgeInsets.only(bottom: GwSpace.s3),
        child: Material(
          color: color,
          shape: RoundedRectangleBorder(
            borderRadius: GwRadius.leafSm,
            side: BorderSide(color: border ?? GwColors.border, width: border == null ? 1 : 2),
          ),
          child: InkWell(
            customBorder: const RoundedRectangleBorder(borderRadius: GwRadius.leafSm),
            onTap: onTap,
            child: Padding(padding: padding, child: child),
          ),
        ),
      );
}

class _Letter extends StatelessWidget {
  const _Letter(this.text, {required this.fg, required this.bg, this.size = 40});
  final String text;
  final Color fg;
  final Color bg;
  final double size;
  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(color: bg, shape: BoxShape.circle),
        alignment: Alignment.center,
        child: Text(text, style: GwText.titleS.copyWith(color: fg, fontWeight: FontWeight.w800, height: 1)),
      );
}

class _Tag extends StatelessWidget {
  const _Tag(this.text, {this.fg = GwColors.brand, this.bg = GwColors.brandSoft, this.icon});
  final String text;
  final Color fg;
  final Color bg;
  final IconData? icon;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: GwSpace.s2 + 2, vertical: GwSpace.s1),
        decoration: BoxDecoration(color: bg, borderRadius: GwRadius.pill),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[Icon(icon, size: 13, color: fg), const SizedBox(width: GwSpace.s1)],
            Flexible(
              child: Text(
                text,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GwText.caption.copyWith(color: fg, fontWeight: FontWeight.w800),
              ),
            ),
          ],
        ),
      );
}

/// Tombol utama kuis ("Buat Ruang", "Mulai Quiz", "Main Lagi"): teal solid, tinggi 56.
class _GradientButton extends StatelessWidget {
  const _GradientButton(this.label, {required this.onPressed});
  final String label;
  final VoidCallback? onPressed;
  @override
  Widget build(BuildContext context) => SizedBox(
        height: 56,
        width: double.infinity,
        child: FilledButton(
          style: FilledButton.styleFrom(
            textStyle: GwText.titleS.copyWith(fontWeight: FontWeight.w800),
            disabledBackgroundColor: GwColors.brand.withValues(alpha: 0.4),
            disabledForegroundColor: GwColors.onBrand,
          ),
          onPressed: onPressed,
          child: Text(label),
        ),
      );
}

class _FooterNote extends StatelessWidget {
  const _FooterNote(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: GwSpace.s4, vertical: GwSpace.s3 + 2),
        decoration: const BoxDecoration(color: GwColors.brandSoft, borderRadius: GwRadius.rMd),
        child: Text(text, style: GwText.caption.copyWith(color: GwColors.brandStrong, fontWeight: FontWeight.w600)),
      );
}
