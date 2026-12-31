import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/status.dart';
import '../../core/zscore.dart';
import '../../models.dart';
import '../../state/providers.dart';
import '../common.dart';
import '../growth_pages.dart' show showMeasurementDialog;

/// Nama lengkap indikator untuk tampilan (singkatan tetap di [IndicatorLabel.short]).
String indicatorTitle(Indicator i) => switch (i) {
      Indicator.heightForAge => 'Panjang menurut umur',
      Indicator.weightForAge => 'Berat menurut umur',
      Indicator.weightForHeight => 'Berat menurut panjang',
    };

// ---------------------------------------------------------------- Halaman Pertumbuhan (v2)
/// Urutan tetap: info anak → tiga indikator (Pita Tumbuh) → kurva → riwayat ukur.
/// Ketuk kartu indikator untuk mengganti kurva yang ditampilkan.
class GrowthPage extends ConsumerStatefulWidget {
  const GrowthPage({super.key, required this.childId, this.readOnly = false});
  final String childId;

  /// Tenaga kesehatan melihat data anak tanpa bisa mengubahnya.
  final bool readOnly;
  @override
  ConsumerState<GrowthPage> createState() => _GrowthPageState();
}

class _GrowthPageState extends ConsumerState<GrowthPage> {
  Indicator _ind = Indicator.heightForAge;

  Future<void> _delete(Measurement m) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Hapus pengukuran?'),
        content: Text('Data ${fmtDate(m.date)} (${fmtNum(m.heightCm)} cm, ${fmtNum(m.weightKg)} kg) akan dihapus dari riwayat dan kurva.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Batal')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Hapus')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    ref.read(measurementsProvider.notifier).remove(m.id);
    showInfo(context, 'Pengukuran dihapus.');
  }

  @override
  Widget build(BuildContext context) {
    final child = ref.watch(childrenProvider).where((c) => c.id == widget.childId).firstOrNull;
    if (child == null) {
      return Scaffold(appBar: AppBar(), body: const EmptyState(icon: Icons.child_care, text: 'Data anak tidak ditemukan.'));
    }
    final ms = ref.watch(childMeasurementsProvider(child.id));
    final last = ms.lastOrNull;
    final sex = child.sex == Sex.female ? 'Perempuan' : 'Laki-laki';
    return Scaffold(
      appBar: AppBar(
        title: Text('Pertumbuhan ${child.name}'),
        actions: [
          if (!widget.readOnly)
            IconButton(
              tooltip: 'Ubah data anak',
              icon: const Icon(Icons.edit_outlined),
              onPressed: () => context.push('/child/${child.id}/edit'),
            ),
        ],
      ),
      floatingActionButton: widget.readOnly
          ? null
          : FloatingActionButton.extended(
              onPressed: () => showMeasurementDialog(context, child),
              icon: const Icon(Icons.add_rounded),
              label: const Text('Tambah data'),
            ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(GwSpace.screen, GwSpace.s1, GwSpace.screen, GwSpace.navClearance),
        children: [
          Text('$sex · ${fmtAge(child.ageDays)} · lahir ${fmtDate(child.birthDate)}', style: GwText.bodyM.copyWith(color: GwColors.textSecondary)),
          Text('${child.posyandu}, ${child.region}', style: GwText.caption.copyWith(color: GwColors.textMuted)),
          const SizedBox(height: GwSpace.s5),
          if (last == null)
            LeafCard(
              padding: const EdgeInsets.all(GwSpace.s5),
              child: Text('Belum ada data pengukuran. Tambahkan hasil timbang & ukur untuk melihat posisi anak pada standar WHO.',
                  style: GwText.bodyM.copyWith(color: GwColors.textSecondary)),
            )
          else ...[
            SectionHeader('Tiga indikator WHO', trailing: 'Diukur ${fmtDate(last.date)}'),
            ResultSummary(
              result: last.result,
              showConsultButton: !widget.readOnly,
              selected: _ind,
              onSelect: (i) => setState(() => _ind = i),
            ),
          ],
          const SizedBox(height: GwSpace.s6),
          SectionHeader('Kurva pertumbuhan', trailing: indicatorTitle(_ind)),
          SegmentedButton<Indicator>(
            showSelectedIcon: false,
            style: SegmentedButton.styleFrom(
              selectedBackgroundColor: GwColors.brandSoft,
              selectedForegroundColor: GwColors.brand,
              foregroundColor: GwColors.textSecondary,
              side: const BorderSide(color: GwColors.border),
              textStyle: GwText.label,
            ),
            segments: [for (final i in Indicator.values) ButtonSegment(value: i, label: Text(i.short))],
            selected: {_ind},
            onSelectionChanged: (s) => setState(() => _ind = s.first),
          ),
          const SizedBox(height: GwSpace.s3),
          LeafCard(
            padding: const EdgeInsets.fromLTRB(GwSpace.s1, GwSpace.s4, GwSpace.s4, GwSpace.s3),
            child: Column(children: [
              SizedBox(height: 240, child: GrowthChart(child: child, measurements: ms, indicator: _ind)),
              const _Legend(),
            ]),
          ),
          const SizedBox(height: GwSpace.s6),
          SectionHeader(
            'Riwayat ukur',
            trailing: widget.readOnly ? '${ms.length} data' : 'Tambah',
            onTrailingTap: widget.readOnly ? null : () => showMeasurementDialog(context, child),
          ),
          if (ms.isEmpty)
            Text('Belum ada data pengukuran.', style: GwText.bodyM.copyWith(color: GwColors.textMuted))
          else
            LeafCard(
              padding: const EdgeInsets.symmetric(horizontal: GwSpace.s4, vertical: GwSpace.s2),
              child: Column(children: [
                for (var k = 0; k < ms.length; k++)
                  _HistoryRow(
                    m: ms[ms.length - 1 - k],
                    first: k == 0,
                    last: k == ms.length - 1,
                    onEdit: widget.readOnly ? null : () => showMeasurementDialog(context, child, editing: ms[ms.length - 1 - k]),
                    onDelete: widget.readOnly ? null : () => _delete(ms[ms.length - 1 - k]),
                  ),
              ]),
            ),
        ],
      ),
    );
  }
}

/// Satu baris garis waktu: tanggal di kiri, titik pada garis ukur, angka & status di kanan.
class _HistoryRow extends StatelessWidget {
  const _HistoryRow({required this.m, required this.first, required this.last, this.onEdit, this.onDelete});

  final Measurement m;
  final bool first;
  final bool last;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final s = statusOf(m.result).status;
    final tone = switch (s) {
      GrowthStatus.normal => GwTone.normal,
      GrowthStatus.waspada => GwTone.waspada,
      GrowthStatus.kurang || GrowthStatus.lebih => GwTone.kurang,
    };
    return IntrinsicHeight(
      child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SizedBox(
          width: 44,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: GwSpace.s3),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${m.date.day}', style: GwText.titleS.copyWith(color: GwColors.textPrimary)),
              Text('${monthsShort[m.date.month - 1]} ${m.date.year % 100}', style: GwText.caption.copyWith(color: GwColors.textMuted)),
            ]),
          ),
        ),
        SizedBox(
          width: 20,
          child: Column(children: [
            Expanded(child: Container(width: 2, color: first ? Colors.transparent : GwColors.border)),
            Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(
                color: first ? GwColors.brand : GwColors.surface,
                shape: BoxShape.circle,
                border: Border.all(color: first ? GwColors.brand : GwColors.borderStrong, width: 2),
              ),
            ),
            Expanded(child: Container(width: 2, color: last ? Colors.transparent : GwColors.border)),
          ]),
        ),
        const SizedBox(width: GwSpace.s3),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: GwSpace.s3),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${fmtNum(m.heightCm)} cm · ${fmtNum(m.weightKg)} kg', style: GwText.label.copyWith(color: GwColors.textPrimary)),
              Text('${fmtAge(m.result.ageDays)} · TB/U ${fmtZ(m.result.zHeightForAge)}', style: GwText.caption.copyWith(color: GwColors.textMuted)),
            ]),
          ),
        ),
        Center(child: StatusBadge(s.label, tone)),
        if (onEdit != null)
          Center(
            child: PopupMenuButton<VoidCallback?>(
              tooltip: 'Ubah atau hapus pengukuran ${fmtDate(m.date)}',
              icon: const Icon(Icons.more_vert, color: GwColors.textMuted),
              onSelected: (f) => f?.call(),
              itemBuilder: (_) => [
                PopupMenuItem(value: onEdit, child: const Text('Perbaiki')),
                PopupMenuItem(value: onDelete, child: const Text('Hapus')),
              ],
            ),
          ),
      ]),
    );
  }
}

// ---------------------------------------------------------------- Tiga indikator
/// Ringkasan ketiga indikator dengan Pita Tumbuh + peringatan stunting (ER-1.3) dan gizi lebih/obesitas.
/// Bila [onSelect] diisi, kartu bisa diketuk untuk memilih indikator.
class ResultSummary extends StatelessWidget {
  const ResultSummary({super.key, required this.result, this.showConsultButton = true, this.selected, this.onSelect});
  final GrowthResult result;
  final bool showConsultButton;
  final Indicator? selected;
  final ValueChanged<Indicator>? onSelect;

  @override
  Widget build(BuildContext context) {
    Widget card(Indicator ind, double? z) {
      final isSel = selected == ind;
      final pick = onSelect;
      return Padding(
        padding: const EdgeInsets.only(bottom: GwSpace.s3),
        child: Material(
          color: GwColors.surface,
          shape: RoundedRectangleBorder(
            borderRadius: GwRadius.leafSm,
            side: BorderSide(color: isSel ? GwColors.brand : GwColors.border, width: isSel ? 2 : 1),
          ),
          child: InkWell(
            customBorder: const RoundedRectangleBorder(borderRadius: GwRadius.leafSm),
            onTap: pick == null ? null : () => pick(ind),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(GwSpace.s4, GwSpace.s3, GwSpace.s4, GwSpace.s2),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(
                    child: Text('${indicatorTitle(ind)} (${ind.short})', style: GwText.label.copyWith(color: GwColors.textPrimary)),
                  ),
                  if (z != null) _badge(ind, z),
                ]),
                const SizedBox(height: GwSpace.s1),
                if (z == null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: GwSpace.s2),
                    child: Text('Panjang badan di luar tabel WHO 45–110 cm', style: GwText.caption.copyWith(color: GwColors.textMuted)),
                  )
                else
                  GrowthRuler(z: z, valueLabel: fmtZ(z), semanticsLabel: '${indicatorTitle(ind)}, z-score ${fmtZ(z)}'),
              ]),
            ),
          ),
        ),
      );
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      GrowthWarnings(result: result, onConsult: showConsultButton ? () => context.go('/app?tab=2') : null),
      card(Indicator.heightForAge, result.zHeightForAge),
      card(Indicator.weightForAge, result.zWeightForAge),
      card(Indicator.weightForHeight, result.zWeightForHeight),
    ]);
  }

  static Widget _badge(Indicator ind, double z) {
    final c = classify(ind, z);
    return StatusBadge(c.label.split(' (').first, GwToneColors.fromLevel(c.level));
  }
}

// ---------------------------------------------------------------- Kurva WHO
class _Legend extends StatelessWidget {
  const _Legend();
  @override
  Widget build(BuildContext context) {
    Widget item(Color c, String t) => Row(mainAxisSize: MainAxisSize.min, children: [
          Container(width: 14, height: 3, color: c),
          const SizedBox(width: GwSpace.s1),
          Text(t, style: GwText.caption.copyWith(color: GwColors.textMuted)),
        ]);
    return Padding(
      padding: const EdgeInsets.only(top: GwSpace.s2, left: GwSpace.s3),
      child: Wrap(spacing: GwSpace.s3, runSpacing: GwSpace.s1, alignment: WrapAlignment.center, children: [
        item(GwColors.kurangFg, '-3 SD'),
        item(GwColors.waspadaFg, '-2 SD'),
        item(GwColors.normalFg, 'Median'),
        item(GwColors.waspadaFg.withValues(alpha: 0.5), '+2 SD'),
        item(GwColors.brand, 'Anak'),
      ]),
    );
  }
}

/// Grafik dengan kurva acuan WHO (dihitung dari parameter LMS) dan titik pengukuran anak.
class GrowthChart extends StatelessWidget {
  const GrowthChart({super.key, required this.child, required this.measurements, required this.indicator});
  final Child child;
  final List<Measurement> measurements;
  final Indicator indicator;

  @override
  Widget build(BuildContext context) {
    final byLength = indicator == Indicator.weightForHeight;
    // Sumbu X: umur (bulan) untuk TB/U & BB/U, panjang badan (cm) untuk BB/TB.
    double xOf(Measurement m) => byLength ? m.heightCm : m.result.ageDays / 30.4375;
    double yOf(Measurement m) => indicator == Indicator.heightForAge ? m.heightCm : m.weightKg;

    final pts = measurements.where((m) => !byLength || (m.heightCm >= minLengthCm && m.heightCm <= maxLengthCm)).toList();
    late double minX, maxX;
    if (byLength) {
      final hs = pts.map((m) => m.heightCm);
      minX = math.max(minLengthCm, (hs.isEmpty ? 60 : hs.reduce(math.min)) - 8);
      maxX = math.min(maxLengthCm, (hs.isEmpty ? 80 : hs.reduce(math.max)) + 8);
    } else {
      minX = 0;
      maxX = 24;
    }

    List<FlSpot> curve(double z) {
      final spots = <FlSpot>[];
      for (var x = minX; x <= maxX + 1e-9; x += 0.5) {
        final key = byLength ? x : x * 30.4375;
        spots.add(FlSpot(x, lmsFor(indicator, child.sex, key).valueAt(z)));
      }
      return spots;
    }

    LineChartBarData ref(double z, Color c, {double width = 1.5}) =>
        LineChartBarData(spots: curve(z), color: c, barWidth: width, dotData: const FlDotData(show: false), isCurved: true);

    final childLine = LineChartBarData(
      spots: [for (final m in pts) FlSpot(xOf(m), yOf(m))],
      color: GwColors.brand,
      barWidth: 3,
      dotData: FlDotData(
        getDotPainter: (spot, percent, bar, index) =>
            FlDotCirclePainter(radius: 4, color: GwColors.surface, strokeWidth: 2.5, strokeColor: GwColors.brand),
      ),
    );

    final lines = [
      ref(-3, GwColors.kurangFg),
      ref(-2, GwColors.waspadaFg),
      ref(0, GwColors.normalFg, width: 2),
      ref(2, GwColors.waspadaFg.withValues(alpha: 0.5)),
      childLine,
    ];
    final ys = [for (final l in lines) for (final s in l.spots) s.y];
    final minY = (ys.reduce(math.min) - 1).floorToDouble();
    final maxY = (ys.reduce(math.max) + 1).ceilToDouble();
    final axis = GwText.caption.copyWith(color: GwColors.textMuted);

    return LineChart(
      LineChartData(
        minX: minX,
        maxX: maxX,
        minY: minY,
        maxY: maxY,
        lineBarsData: lines,
        lineTouchData: const LineTouchData(enabled: false),
        gridData: FlGridData(
          drawVerticalLine: false,
          getDrawingHorizontalLine: (_) => FlLine(color: GwColors.border, strokeWidth: 1),
        ),
        borderData: FlBorderData(show: false),
        titlesData: FlTitlesData(
          topTitles: const AxisTitles(),
          rightTitles: const AxisTitles(),
          bottomTitles: AxisTitles(
            axisNameWidget: Text(byLength ? 'Panjang/tinggi badan (cm)' : 'Umur (bulan)', style: axis),
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 24,
              interval: byLength ? 5 : 3,
              getTitlesWidget: (v, meta) => Text(v.toStringAsFixed(0), style: axis),
            ),
          ),
          leftTitles: AxisTitles(
            axisNameWidget: Text(indicator == Indicator.heightForAge ? 'cm' : 'kg', style: axis),
            sideTitles: SideTitles(showTitles: true, reservedSize: 32, getTitlesWidget: (v, meta) => Text(v.toStringAsFixed(0), style: axis)),
          ),
        ),
      ),
    );
  }
}
