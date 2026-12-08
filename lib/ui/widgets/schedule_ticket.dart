import 'package:flutter/material.dart';

import '../theme/theme.dart';

const _days = ['SEN', 'SEL', 'RAB', 'KAM', 'JUM', 'SAB', 'MIN'];
const _months = ['JAN', 'FEB', 'MAR', 'APR', 'MEI', 'JUN', 'JUL', 'AGU', 'SEP', 'OKT', 'NOV', 'DES'];

/// "Tiket jadwal": blok tanggal besar berwarna merek di kiri, rincian di kanan.
class ScheduleTicket extends StatelessWidget {
  const ScheduleTicket({super.key, required this.date, required this.title, required this.subtitle, this.note, this.onTap});

  final DateTime date;
  final String title;
  final String subtitle;

  /// Baris kecil berwarna merek di bawah (mis. "Besok · catatan tersedia").
  final String? note;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: GwColors.surface,
      clipBehavior: Clip.antiAlias,
      shape: const RoundedRectangleBorder(borderRadius: GwRadius.leaf, side: BorderSide(color: GwColors.border)),
      child: InkWell(
        onTap: onTap,
        child: IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Container(
              width: 84,
              color: GwColors.brand,
              padding: const EdgeInsets.symmetric(vertical: GwSpace.s3),
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                Text(_days[date.weekday - 1], style: GwText.caption.copyWith(color: GwColors.onBrand)),
                Text('${date.day}'.padLeft(2, '0'), style: GwText.number.copyWith(color: GwColors.onBrand, height: 1.1)),
                Text(_months[date.month - 1], style: GwText.caption.copyWith(color: GwColors.onBrand)),
              ]),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(GwSpace.s4),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
                  Text(title, style: GwText.titleS.copyWith(color: GwColors.textPrimary)),
                  const SizedBox(height: 2),
                  Text(subtitle, style: GwText.bodyM.copyWith(color: GwColors.textSecondary)),
                  if (note != null) ...[
                    const SizedBox(height: GwSpace.s1),
                    Text(note!, style: GwText.caption.copyWith(color: GwColors.brand, fontWeight: FontWeight.w600)),
                  ],
                ]),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}
