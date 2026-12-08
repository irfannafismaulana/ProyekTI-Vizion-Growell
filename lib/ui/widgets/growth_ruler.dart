import 'package:flutter/material.dart';

import '../theme/theme.dart';

/// "Pita Tumbuh": penggaris z-score WHO dari −4 sampai +4 dengan zona warna
/// dan penanda posisi anak. Diambil dari garis ukur pada logo Growell.
///
/// Zona: < −2 merah muda, −2…−1 kuning, −1…+1 hijau, +1…+2 kuning, > +2 merah muda.
class GrowthRuler extends StatelessWidget {
  const GrowthRuler({super.key, required this.z, required this.valueLabel, this.semanticsLabel});

  /// Z-score anak (akan dibatasi ke −4…+4 untuk tampilan).
  final double z;

  /// Teks di atas penanda, mis. "−2,50".
  final String valueLabel;

  final String? semanticsLabel;

  static const double _min = -4, _max = 4;

  // (batas atas zona, warna)
  static const _zones = [
    (-2.0, GwColors.zoneSevere),
    (-1.0, GwColors.zoneRisk),
    (1.0, GwColors.zoneNormal),
    (2.0, GwColors.zoneRisk),
    (_max, GwColors.zoneSevere),
  ];

  static const _ticks = [-3, -2, 0, 2];

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: semanticsLabel ?? 'Posisi z-score $valueLabel',
      child: ExcludeSemantics(
        child: LayoutBuilder(builder: (context, c) {
          final w = c.maxWidth;
          double xOf(double v) => (v.clamp(_min, _max) - _min) / (_max - _min) * w;
          final markerX = xOf(z);
          const labelW = 56.0;
          return SizedBox(
            height: 64,
            child: Stack(clipBehavior: Clip.none, children: [
              // Zona warna
              Positioned(
                left: 0,
                right: 0,
                top: 30,
                height: 8,
                child: ClipRRect(
                  borderRadius: GwRadius.pill,
                  child: Row(children: [
                    for (var i = 0; i < _zones.length; i++)
                      Expanded(
                        flex: ((_zones[i].$1 - (i == 0 ? _min : _zones[i - 1].$1)) * 10).round(),
                        child: ColoredBox(color: _zones[i].$2),
                      ),
                  ]),
                ),
              ),
              // Garis skala
              for (final t in _ticks) ...[
                Positioned(left: xOf(t.toDouble()) - 0.5, top: 42, width: 1, height: 6, child: const ColoredBox(color: GwColors.borderStrong)),
                Positioned(
                  left: xOf(t.toDouble()) - 12,
                  top: 50,
                  width: 24,
                  child: Text(
                    t > 0 ? '+$t' : t < 0 ? '−${-t}' : '0',
                    textAlign: TextAlign.center,
                    style: GwText.caption.copyWith(color: GwColors.textMuted),
                  ),
                ),
              ],
              // Penanda
              AnimatedPositioned(
                duration: GwMotion.normal,
                curve: GwMotion.curve,
                left: markerX - 9,
                top: 25,
                child: Container(
                  width: 18,
                  height: 18,
                  decoration: BoxDecoration(
                    color: GwColors.surface,
                    shape: BoxShape.circle,
                    border: Border.all(color: GwColors.textPrimary, width: 3),
                  ),
                ),
              ),
              AnimatedPositioned(
                duration: GwMotion.normal,
                curve: GwMotion.curve,
                left: (markerX - labelW / 2).clamp(0.0, w - labelW),
                top: 0,
                width: labelW,
                child: Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: GwSpace.s2, vertical: 2),
                    decoration: const BoxDecoration(color: GwColors.textPrimary, borderRadius: GwRadius.rSm),
                    child: Text(valueLabel, style: GwText.caption.copyWith(color: GwColors.onBrand, fontWeight: FontWeight.w700)),
                  ),
                ),
              ),
            ]),
          );
        }),
      ),
    );
  }
}
