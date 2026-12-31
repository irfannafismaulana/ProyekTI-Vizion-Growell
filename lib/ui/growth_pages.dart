import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/status.dart';
import '../models.dart';
import '../state/providers.dart';
import 'common.dart';
import 'growth/growth_page.dart';

// Halaman Pertumbuhan v2 ada di growth/growth_page.dart.
export 'growth/growth_page.dart' show GrowthPage, GrowthChart, ResultSummary, indicatorTitle;

// ---------------------------------------------------------------- Ringkasan di Beranda
/// Satu batang per bulan (pengukuran terakhir di bulan itu), warna sesuai status.
List<Measurement> monthlyMeasurements(List<Measurement> ms, {int max = 12}) {
  final byMonth = <int, Measurement>{};
  for (final m in ms) {
    byMonth[m.date.year * 12 + m.date.month] = m; // ms sudah urut tanggal → yang terakhir menang
  }
  final keys = byMonth.keys.toList()..sort();
  return [for (final k in keys.skip(math.max(0, keys.length - max))) byMonth[k]!];
}

class GrowthSummaryCard extends ConsumerWidget {
  const GrowthSummaryCard({super.key, required this.child});
  final Child child;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ms = monthlyMeasurements(ref.watch(childMeasurementsProvider(child.id)));
    return GwCard(
      onTap: ms.isEmpty ? null : () => showGrowthDetailDialog(context, child),
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          const Expanded(
            child: Text('Ringkasan Tumbuh Kembang', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 17, color: textDark)),
          ),
          Text('Berat & Tinggi (Kg/cm)', style: TextStyle(color: Colors.grey.shade600, fontSize: 12.5)),
        ]),
        const SizedBox(height: 16),
        if (ms.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 24),
            child: Text('Belum ada data pengukuran.', textAlign: TextAlign.center, style: TextStyle(color: textGray)),
          )
        else
          SizedBox(height: 190, child: _MonthlyBars(ms: ms, onTap: () => showGrowthDetailDialog(context, child))),
        const Divider(height: 26),
        const Wrap(alignment: WrapAlignment.center, spacing: 22, runSpacing: 6, children: [
          _Dot(brandGreen, 'Normal'),
          _Dot(brandYellow, 'Waspada'),
          _Dot(brandPink, 'Kurang'),
        ]),
        if (ms.isNotEmpty)
          const Padding(
            padding: EdgeInsets.only(top: 8),
            child: Text('Ketuk untuk melihat detail bulanan', textAlign: TextAlign.center, style: TextStyle(color: textGray, fontSize: 12)),
          ),
      ]),
    );
  }
}

class _Dot extends StatelessWidget {
  const _Dot(this.color, this.label);
  final Color color;
  final String label;
  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        Container(width: 14, height: 14, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
        const SizedBox(width: 8),
        Text(label, style: const TextStyle(color: Color(0xFF4A5A54), fontSize: 14)),
      ]);
}

class _MonthlyBars extends StatelessWidget {
  const _MonthlyBars({required this.ms, required this.onTap});
  final List<Measurement> ms;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    final hs = ms.map((m) => m.heightCm);
    // Sumbu Y dimulai sedikit di bawah nilai terkecil agar kenaikan panjang badan terlihat.
    final minY = (hs.reduce(math.min) - 6).floorToDouble();
    final maxY = hs.reduce(math.max) + 1;
    return BarChart(
      BarChartData(
        minY: minY,
        maxY: maxY,
        alignment: BarChartAlignment.spaceAround,
        gridData: const FlGridData(show: false),
        borderData: FlBorderData(show: false),
        titlesData: FlTitlesData(
          leftTitles: const AxisTitles(),
          rightTitles: const AxisTitles(),
          topTitles: const AxisTitles(),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 28,
              getTitlesWidget: (v, meta) => Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(monthsShort[ms[v.toInt()].date.month - 1], style: const TextStyle(color: Color(0xFF4A5A54), fontSize: 12.5)),
              ),
            ),
          ),
        ),
        barTouchData: BarTouchData(
          // Ketukan pada batang juga membuka Detail Pertumbuhan.
          touchCallback: (event, response) {
            if (event is FlTapUpEvent) onTap();
          },
          touchTooltipData: BarTouchTooltipData(
            getTooltipColor: (_) => Colors.white,
            tooltipBorder: const BorderSide(color: Color(0xFFCDD3CC)),
            getTooltipItem: (group, gi, rod, ri) {
              final m = ms[group.x];
              return BarTooltipItem(
                '${fmtDate(m.date)}\n${fmtNum(m.weightKg)} kg • ${fmtNum(m.heightCm)} cm\n${statusOf(m.result).status.label}',
                const TextStyle(color: textDark, fontSize: 12, fontWeight: FontWeight.w600),
              );
            },
          ),
        ),
        barGroups: [
          for (var i = 0; i < ms.length; i++)
            BarChartGroupData(x: i, barRods: [
              BarChartRodData(
                toY: ms[i].heightCm,
                width: ms.length > 8 ? 16 : 26,
                color: statusChartColor(statusOf(ms[i].result).status),
                borderRadius: const BorderRadius.vertical(top: Radius.circular(5)),
              ),
            ]),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------- Dialog "Detail Pertumbuhan"
void showGrowthDetailDialog(BuildContext context, Child child) {
  showBlueDialog<void>(context, title: 'Detail Pertumbuhan', builder: (c) => _GrowthDetail(child: child));
}

class _GrowthDetail extends ConsumerWidget {
  const _GrowthDetail({required this.child});
  final Child child;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final all = ref.watch(childMeasurementsProvider(child.id));
    final ms = monthlyMeasurements(all);
    if (all.isEmpty) return const Padding(padding: EdgeInsets.all(24), child: Text('Belum ada data pengukuran.'));
    final first = all.first, last = all.last;
    Widget big(String label, String value, String delta, Color fg, Color bg) => Expanded(
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(18)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(label, style: const TextStyle(color: Color(0xFF4A5A54), fontSize: 13.5)),
              const SizedBox(height: 4),
              FittedBox(child: Text(value, style: TextStyle(color: fg, fontSize: 26, fontWeight: FontWeight.w800))),
              const SizedBox(height: 4),
              Text(delta, style: const TextStyle(color: textGray, fontSize: 12)),
            ]),
          ),
        );
    String sign(double d) => d >= 0 ? '+' : '−';
    const head = TextStyle(fontWeight: FontWeight.w700, color: Color(0xFF4A5A54));
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          big('Berat Saat Ini', '${fmtShort(last.weightKg)} kg', '${sign(last.weightKg - first.weightKg)}${fmtNum((last.weightKg - first.weightKg).abs())} kg dari awal',
              const Color(0xFF1A7A72), const Color(0xFFEEF6F4)),
          const SizedBox(width: 12),
          big('Tinggi Saat Ini', '${fmtShort(last.heightCm)} cm', '${sign(last.heightCm - first.heightCm)}${fmtNum((last.heightCm - first.heightCm).abs())} cm dari awal',
              const Color(0xFF16A34A), const Color(0xFFEFFBF2)),
        ]),
        const SizedBox(height: 20),
        const Text('Data Detail Bulanan', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 17, color: textDark)),
        const SizedBox(height: 12),
        Table(
          columnWidths: const {0: FlexColumnWidth(1.1), 1: FlexColumnWidth(1), 2: FlexColumnWidth(1), 3: FlexColumnWidth(1.5)},
          defaultVerticalAlignment: TableCellVerticalAlignment.middle,
          children: [
            const TableRow(
              decoration: BoxDecoration(color: Color(0xFFEEF1EC)),
              children: [
                Padding(padding: EdgeInsets.fromLTRB(12, 14, 4, 14), child: Text('Bulan', style: head)),
                Text('Berat\n(kg)', style: head),
                Text('Tinggi\n(cm)', style: head),
                Text('Status', style: head),
              ],
            ),
            for (var i = 0; i < ms.length; i++)
              TableRow(
                decoration: BoxDecoration(color: i.isOdd ? const Color(0xFFF6F7F4) : Colors.white),
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 12, 4, 12),
                    child: Text('${monthsShort[ms[i].date.month - 1]} ${ms[i].date.year % 100}'),
                  ),
                  Text(fmtShort(ms[i].weightKg)),
                  Text(fmtShort(ms[i].heightCm)),
                  Align(alignment: Alignment.centerLeft, child: StatusPill(statusOf(ms[i].result).status)),
                ],
              ),
          ],
        ),
        const SizedBox(height: 18),
        PrimaryButton('Lihat Grafik WHO & Z-score', icon: Icons.show_chart, onPressed: () {
          Navigator.pop(context);
          context.push('/child/${child.id}');
        }),
      ]),
    );
  }
}

// ---------------------------------------------------------------- Dialog "Catat Pertumbuhan Anak" (desain update v0.5)
/// Rentang input yang diterima (sama dengan validasi aplikasi & database untuk baduta).
const heightRange = (40.0, 120.0);
const weightRange = (1.0, 30.0);

/// Input manual tinggi & berat dari tombol +: form → ringkasan "Data Berhasil Disimpan!".
/// [editing] diisi = memperbaiki pengukuran lama dari riwayat.
void showMeasurementDialog(BuildContext context, Child child, {Measurement? editing}) {
  showBlueDialog<void>(
    context,
    title: editing == null ? 'Catat Pertumbuhan Anak' : 'Perbaiki Pengukuran',
    builder: (c) => _MeasurementFlow(child: child, outer: context, editing: editing),
  );
}

class _MeasurementFlow extends ConsumerStatefulWidget {
  const _MeasurementFlow({required this.child, required this.outer, this.editing});
  final Child child;
  final Measurement? editing;

  /// Context halaman di belakang dialog (untuk navigasi "Lihat Detail").
  final BuildContext outer;
  @override
  ConsumerState<_MeasurementFlow> createState() => _MeasurementFlowState();
}

class _MeasurementFlowState extends ConsumerState<_MeasurementFlow> {
  DateTime _date = DateTime.now();
  final _h = TextEditingController();
  final _w = TextEditingController();
  Measurement? _saved;

  /// Pengukuran yang sedang diperbaiki; data lamanya baru diganti saat disimpan.
  Measurement? _editing;
  String? _error;

  @override
  void initState() {
    super.initState();
    if (widget.editing case final m?) _fill(m);
  }

  void _fill(Measurement m) {
    _editing = m;
    _date = m.date;
    _h.text = fmtNum(m.heightCm);
    _w.text = fmtNum(m.weightKg);
  }

  @override
  void dispose() {
    _h.dispose();
    _w.dispose();
    super.dispose();
  }

  double? _valid(TextEditingController c, (double, double) range) {
    final v = parseNum(c.text);
    return v != null && v >= range.$1 && v <= range.$2 ? v : null;
  }

  void _save() {
    final h = _valid(_h, heightRange), w = _valid(_w, weightRange);
    if (h == null || w == null) return;
    final notifier = ref.read(measurementsProvider.notifier);
    try {
      final old = _editing;
      final m = old == null
          ? notifier.add(child: widget.child, date: _date, weightKg: w, heightCm: h)
          : notifier.replace(old: old, child: widget.child, date: _date, weightKg: w, heightCm: h);
      setState(() {
        _saved = m;
        _editing = null;
        _error = null;
      });
    } on RangeError {
      setState(() => _error = 'Umur anak pada tanggal ukur di luar cakupan pemantauan 0–24 bulan.');
    } on ArgumentError catch (e) {
      setState(() => _error = '${e.message}');
    }
  }

  /// "Ubah Data": kembali ke form dengan isian yang sama. Data tersimpan tidak dihapus,
  /// jadi menutup dialog di sini tidak menghilangkan pengukuran.
  void _edit() => setState(() {
        _fill(_saved!);
        _saved = null;
      });

  InputDecoration _dec(String hint, String suffix, String helper, String? error) => InputDecoration(
        hintText: hint,
        hintStyle: const TextStyle(color: Color(0xFF8E9C96)),
        suffixIcon: suffix.isEmpty ? null : Padding(padding: const EdgeInsets.only(right: 14), child: Text(suffix, style: const TextStyle(color: textGray, fontWeight: FontWeight.w600))),
        suffixIconConstraints: const BoxConstraints(minWidth: 0, minHeight: 0),
        helperText: helper,
        helperStyle: const TextStyle(fontSize: 12, color: textGray),
        errorText: error,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFCDD3CC))),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: brandBlue, width: 2)),
      );

  Widget _label(String t) =>
      Padding(padding: const EdgeInsets.only(top: 14, bottom: 6), child: Text(t, style: const TextStyle(fontWeight: FontWeight.w700, color: textDark)));

  String _helper(TextEditingController c, (double, double) r, String unit) => c.text.trim().isEmpty
      ? 'Isi dengan angka, boleh memakai satu angka desimal'
      : 'Rentang yang dapat diisi: ${fmtShort(r.$1)} – ${fmtShort(r.$2)} $unit';

  String? _errorFor(TextEditingController c, (double, double) r, String unit) {
    if (c.text.trim().isEmpty) return null;
    final v = parseNum(c.text);
    if (v == null) return 'Isi dengan angka, contoh ${unit == 'cm' ? '72,5' : '8,5'}';
    if (v < r.$1 || v > r.$2) return 'Di luar rentang ${fmtShort(r.$1)} – ${fmtShort(r.$2)} $unit';
    return null;
  }

  @override
  Widget build(BuildContext context) => _saved == null ? _form(context) : _summary(context, _saved!);

  Widget _form(BuildContext context) {
    final ready = _valid(_h, heightRange) != null && _valid(_w, weightRange) != null;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text.rich(
          TextSpan(children: [
            TextSpan(text: _editing == null ? 'Masukkan hasil pengukuran terbaru\n' : 'Perbaiki hasil pengukuran\n'),
            TextSpan(text: '${widget.child.name} secara manual', style: const TextStyle(fontWeight: FontWeight.w700)),
          ]),
          textAlign: TextAlign.center,
          style: const TextStyle(color: Color(0xFF4A5A54), height: 1.4),
        ),
        _label('Tanggal Pengukuran'),
        InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () async {
            final d = await showDatePicker(context: context, firstDate: widget.child.birthDate, lastDate: DateTime.now(), initialDate: _date);
            if (d != null) setState(() => _date = d);
          },
          child: InputDecorator(
            decoration: InputDecoration(
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
              suffixIcon: const Icon(Icons.calendar_today_outlined, size: 20),
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: Color(0xFFCDD3CC))),
            ),
            child: Text(fmtDmy(_date)),
          ),
        ),
        _label('Tinggi / Panjang Badan'),
        TextField(
          controller: _h,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          onChanged: (_) => setState(() {}),
          decoration: _dec('Contoh: 72,5', 'cm', _helper(_h, heightRange, 'cm'), _errorFor(_h, heightRange, 'cm')),
        ),
        _label('Berat Badan'),
        TextField(
          controller: _w,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          onChanged: (_) => setState(() {}),
          decoration: _dec('Contoh: 8,5', 'kg', _helper(_w, weightRange, 'kg'), _errorFor(_w, weightRange, 'kg')),
        ),
        const SizedBox(height: 14),
        const TipsBox(title: 'Tips Mengukur Manual:', items: [
          'Timbang tanpa sepatu dan pakaian tebal',
          'Di bawah 2 tahun: ukur panjang badan sambil berbaring',
          '2 tahun ke atas: ukur tinggi badan sambil berdiri tegak',
          'Gunakan alat ukur yang sama setiap kali',
        ]),
        if (_error != null) ...[
          const SizedBox(height: 10),
          Text(_error!, style: const TextStyle(color: Color(0xFFDC2626), fontWeight: FontWeight.w600)),
        ],
        const SizedBox(height: 16),
        Row(children: [
          Expanded(child: SecondaryButton('Batal', onPressed: () => Navigator.pop(context))),
          const SizedBox(width: 12),
          Expanded(child: PrimaryButton('Simpan Data', onPressed: ready ? _save : null)),
        ]),
      ]),
    );
  }

  Widget _summary(BuildContext context, Measurement m) {
    final history = ref.watch(childMeasurementsProvider(widget.child.id));
    final previous = history.where((x) => x.id != m.id && !x.date.isAfter(m.date)).lastOrNull;
    final status = statusOf(m.result).status;
    String signed(double v, String unit) => '${v >= 0 ? '+' : '−'}${fmtNum(v.abs())} $unit';
    Widget valueCard(String label, String value, IconData icon, Color fg, Color bg) => Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
          decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(14)),
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(label, style: const TextStyle(fontSize: 12.5, color: textGray)),
                const SizedBox(height: 2),
                Text(value, style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: fg)),
              ]),
            ),
            CircleAvatar(radius: 20, backgroundColor: Colors.white.withValues(alpha: 0.7), child: Icon(icon, color: fg)),
          ]),
        );
    Widget infoRow(String label, Widget trailing) => Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(12), border: Border.all(color: const Color(0xFFE3E7E1))),
          child: Row(children: [Expanded(child: Text(label, style: const TextStyle(color: Color(0xFF4A5A54)))), trailing]),
        );
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 20),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const Center(
          child: CircleAvatar(radius: 28, backgroundColor: Color(0xFFDCFCE7), child: Icon(Icons.check_rounded, color: Color(0xFF16A34A), size: 34)),
        ),
        const SizedBox(height: 10),
        const Text('Data Berhasil Disimpan!', textAlign: TextAlign.center, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: textDark)),
        Text('Pengukuran ${widget.child.name} pada ${fmtDmy(m.date)}', textAlign: TextAlign.center, style: const TextStyle(color: textGray)),
        const SizedBox(height: 16),
        valueCard('Tinggi Badan', '${fmtNum(m.heightCm)} cm', Icons.arrow_upward_rounded, brandBlue, const Color(0xFFEEF6F4)),
        valueCard('Berat Badan', '${fmtNum(m.weightKg)} kg', Icons.monitor_weight_outlined, const Color(0xFF16A34A), const Color(0xFFF0FDF4)),
        infoRow('Status pertumbuhan', StatusPill(status)),
        GrowthWarnings(
          result: m.result,
          onConsult: () {
            Navigator.pop(context);
            widget.outer.go('/app?tab=2');
          },
        ),
        infoRow(
          previous == null ? 'Perubahan' : 'Perubahan dari ${fmtDate(previous.date)}',
          Text(
            previous == null ? 'Pengukuran pertama' : '${signed(m.weightKg - previous.weightKg, 'kg')}  ${signed(m.heightCm - previous.heightCm, 'cm')}',
            style: TextStyle(
              color: previous != null && (m.weightKg < previous.weightKg || m.heightCm < previous.heightCm) ? const Color(0xFFD97706) : const Color(0xFF16A34A),
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(color: const Color(0xFFFFFBEB), borderRadius: BorderRadius.circular(12), border: Border.all(color: const Color(0xFFFDE68A))),
          child: const Text('Catatan: Data ini diinput manual oleh orang tua. Dokter dapat mengonfirmasinya saat jadwal kontrol.',
              style: TextStyle(color: Color(0xFF92400E), fontSize: 13, height: 1.35)),
        ),
        const SizedBox(height: 16),
        Row(children: [
          Expanded(child: SecondaryButton('Ubah Data', onPressed: _edit)),
          const SizedBox(width: 12),
          Expanded(
            child: PrimaryButton('Lihat Detail', onPressed: () {
              Navigator.pop(context);
              widget.outer.push('/child/${widget.child.id}');
            }),
          ),
        ]),
      ]),
    );
  }
}

// ---------------------------------------------------------------- Input manual hasil timbang & ukur (halaman, dari notifikasi)
class AddMeasurementPage extends ConsumerStatefulWidget {
  const AddMeasurementPage({super.key, required this.childId});
  final String childId;
  @override
  ConsumerState<AddMeasurementPage> createState() => _AddMeasurementPageState();
}

class _AddMeasurementPageState extends ConsumerState<AddMeasurementPage> {
  DateTime _date = DateTime.now();
  final _w = TextEditingController();
  final _h = TextEditingController();

  void _save() {
    final child = ref.read(childrenProvider.notifier).byId(widget.childId);
    final w = parseNum(_w.text), h = parseNum(_h.text);
    if (w == null || h == null) {
      return showError(context, ArgumentError('Berat dan panjang/tinggi badan wajib diisi angka, contoh 8,5 dan 72,5.'));
    }
    try {
      final m = ref.read(measurementsProvider.notifier).add(child: child, date: _date, weightKg: w, heightCm: h);
      final info = statusOf(m.result);
      showDialog<void>(
        context: context,
        builder: (c) => AlertDialog(
          title: Row(children: [const Expanded(child: Text('Hasil pengukuran')), StatusPill(info.status)]),
          content: SingleChildScrollView(child: ResultSummary(result: m.result, showConsultButton: false)),
          actions: [
            if (m.result.stuntingRisk || m.result.overweightRisk)
              TextButton(
                onPressed: () {
                  Navigator.pop(c);
                  context.go('/app?tab=2');
                },
                child: const Text('Konsultasi'),
              ),
            FilledButton(
              onPressed: () {
                Navigator.pop(c);
                popOrGo(context);
              },
              child: const Text('Selesai'),
            ),
          ],
        ),
      );
    } on RangeError {
      showError(context, ArgumentError('Umur anak pada tanggal ukur di luar cakupan pemantauan 0–24 bulan.'));
    } catch (e) {
      showError(context, e);
    }
  }

  InputDecoration _dec(String label, String hint, {String? helper}) => InputDecoration(
        labelText: label,
        hintText: hint,
        helperText: helper,
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: Color(0xFFCDD3CC))),
      );

  @override
  Widget build(BuildContext context) {
    final child = ref.watch(childrenProvider).firstWhere((c) => c.id == widget.childId);
    final last = ref.watch(childMeasurementsProvider(child.id)).lastOrNull;
    return Scaffold(
      backgroundColor: pageBg,
      appBar: AppBar(title: const Text('Catat Pertumbuhan')),
      body: ListView(padding: const EdgeInsets.all(20), children: [
        Text('Isi hasil timbang dan ukur ${child.name} dari posyandu/puskesmas.', style: const TextStyle(color: textGray)),
        if (last != null) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(color: tipsBg, borderRadius: BorderRadius.circular(14)),
            child: Row(children: [
              const Icon(Icons.history, color: tipsText),
              const SizedBox(width: 10),
              Expanded(
                child: Text('Terakhir (${fmtDate(last.date)}): ${fmtNum(last.heightCm)} cm • ${fmtNum(last.weightKg)} kg',
                    style: const TextStyle(color: tipsText, fontWeight: FontWeight.w600)),
              ),
            ]),
          ),
        ],
        const SizedBox(height: 16),
        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(
            padding: const EdgeInsets.all(16),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            backgroundColor: Colors.white,
          ),
          icon: const Icon(Icons.event),
          label: Text('Tanggal pengukuran: ${fmtDmy(_date)}'),
          onPressed: () async {
            final d = await showDatePicker(context: context, firstDate: child.birthDate, lastDate: DateTime.now(), initialDate: _date);
            if (d != null) setState(() => _date = d);
          },
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _h,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: _dec('Panjang/tinggi badan (cm)', 'contoh 72,5', helper: 'Anak < 2 tahun diukur berbaring (panjang badan)'),
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _w,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: _dec('Berat badan (kg)', 'contoh 8,5'),
        ),
        const SizedBox(height: 24),
        PrimaryButton('Simpan Data', onPressed: _save),
        const SizedBox(height: 4),
        const Text('Z-score dihitung dengan tabel WHO Child Growth Standards (Permenkes 2/2020).',
            style: TextStyle(fontSize: 12, color: textGray)),
      ]),
    );
  }
}
