import 'package:flutter/material.dart';

import '../../core/zscore.dart';
import '../theme/theme.dart';

/// Peringatan hasil pengukuran: risiko stunting (TB/U < -2 SD) dan gizi lebih /
/// obesitas (BB/TB > +2 / > +3 SD, Permenkes 2/2020). Bukan diagnosis.
class GrowthWarnings extends StatelessWidget {
  const GrowthWarnings({super.key, required this.result, this.onConsult});

  final GrowthResult result;

  /// Bila diisi, tiap peringatan menampilkan tombol "Konsultasi sekarang".
  final VoidCallback? onConsult;

  static String _z(double z) {
    final r = roundZ(z);
    return '${r > 0 ? '+' : ''}${r.toStringAsFixed(2).replaceAll('.', ',')}';
  }

  @override
  Widget build(BuildContext context) {
    final wh = result.zWeightForHeight;
    final cards = <Widget>[
      if (result.stuntingRisk)
        WarningCard(
          title: 'Peringatan risiko stunting',
          text: 'Z-score TB/U ${_z(result.zHeightForAge)} berada di bawah -2 SD. Hasil ini bukan diagnosis; '
              'segera konsultasikan dengan tenaga kesehatan.',
          onConsult: onConsult,
        ),
      if (result.obese && wh != null)
        WarningCard(
          title: 'Peringatan obesitas',
          text: 'Z-score BB/TB ${_z(wh)} berada di atas +3 SD: berat badan jauh berlebih untuk panjang badannya. '
              'Hasil ini bukan diagnosis; segera konsultasikan dengan tenaga kesehatan. Sementara itu, hindari minuman '
              'manis, camilan kemasan, dan gorengan, dan jangan memaksa anak menghabiskan makanan.',
          onConsult: onConsult,
        )
      else if (result.overweightRisk && wh != null)
        WarningCard(
          title: 'Peringatan gizi lebih',
          text: 'Z-score BB/TB ${_z(wh)} berada di atas +2 SD: berat badan berlebih untuk panjang badannya. '
              'Hasil ini bukan diagnosis; konsultasikan pola makan dengan tenaga kesehatan dan kurangi makanan/minuman manis.',
          onConsult: onConsult,
        ),
    ];
    if (cards.isEmpty) return const SizedBox.shrink();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      for (final c in cards) Padding(padding: const EdgeInsets.only(bottom: GwSpace.s3), child: c),
    ]);
  }
}

/// Kotak peringatan merah (latar + teks berpasangan, sesuai token status).
class WarningCard extends StatelessWidget {
  const WarningCard({super.key, required this.title, required this.text, this.onConsult});
  final String title;
  final String text;
  final VoidCallback? onConsult;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(GwSpace.s4),
        decoration: BoxDecoration(
          color: GwColors.kurangBg,
          borderRadius: GwRadius.rLg,
          border: Border.all(color: GwColors.zoneSevere),
        ),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Icon(Icons.warning_amber_rounded, color: GwColors.kurangFg),
          const SizedBox(width: GwSpace.s3),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: GwText.label.copyWith(color: GwColors.kurangFg)),
              const SizedBox(height: GwSpace.s1),
              Text(text, style: GwText.bodyM.copyWith(color: GwColors.textPrimary)),
              if (onConsult != null) ...[
                const SizedBox(height: GwSpace.s3),
                FilledButton(
                  style: FilledButton.styleFrom(backgroundColor: GwColors.kurangFg),
                  onPressed: onConsult,
                  child: const Text('Konsultasi sekarang'),
                ),
              ],
            ]),
          ),
        ]),
      );
}
