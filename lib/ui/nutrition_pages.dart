import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/nutrition.dart';
import '../core/status.dart';
import '../data/foods.dart';
import '../data/recipes.dart';
import '../models.dart';
import '../state/providers.dart';
import 'common.dart';

/// Gram ditampilkan bulat bila ≥ 10, satu desimal bila kecil.
String fmtG(double x) => x >= 10 ? x.round().toString() : fmtNum(x);

Meal mealForNow([DateTime? t]) {
  final h = (t ?? DateTime.now()).hour;
  if (h < 10) return Meal.pagi;
  if (h < 15) return Meal.siang;
  if (h < 18) return Meal.selingan;
  return Meal.malam;
}

/// Pemberitahuan untuk bayi < 6 bulan (ER-2.3).
class ExclusiveBreastfeedingNotice extends StatelessWidget {
  const ExclusiveBreastfeedingNotice({super.key, required this.child});
  final Child child;
  @override
  Widget build(BuildContext context) => NoticeCard(
        icon: Icons.child_friendly,
        color: brandBlue,
        title: 'ASI eksklusif sampai 6 bulan',
        text: '${child.name} berusia ${fmtAge(child.ageDays)}. Sampai usia 6 bulan bayi cukup diberi ASI saja, '
            'tanpa makanan atau minuman lain. Pencatatan makanan dimulai saat MPASI (6 bulan).',
        action: FilledButton.tonal(onPressed: () => context.push('/article/a3'), child: const Text('Baca: ASI eksklusif 6 bulan')),
      );
}

NutrientTotal _nutrientsOf(String foodId, double grams) {
  final f = foodById(foodId);
  final k = grams / 100;
  return NutrientTotal(kcal: f.kcal * k, protein: f.protein * k, carb: f.carb * k, fat: f.fat * k, fiber: f.fiber * k);
}

// ================================================================ Catat makanan manual (tombol +)
/// Porsi awal yang wajar untuk baduta per kelompok pangan (gram), bisa diubah.
double defaultPortion(Food f) => switch (f.group) {
      'Karbohidrat' => 50,
      'Protein hewani' || 'Protein nabati' => 25,
      'Sayur' => 20,
      'Buah' => 30,
      'Susu & olahan' => 100,
      'Lemak tambahan' => 3,
      _ => 30,
    };

const _quickFoods = ['bubur', 'nasi', 'telur', 'ayam', 'hati', 'ikan', 'tempe', 'tahu', 'wortel', 'bayam', 'pisang', 'alpukat', 'minyak'];

class _ManualItem {
  _ManualItem(this.foodId, double grams) : grams = TextEditingController(text: fmtShort(grams));
  final String foodId;
  final TextEditingController grams;
  double? get value => parseNum(grams.text);
}

class ManualFoodPage extends ConsumerStatefulWidget {
  const ManualFoodPage({super.key, required this.childId});
  final String childId;
  @override
  ConsumerState<ManualFoodPage> createState() => _ManualFoodPageState();
}

class _ManualFoodPageState extends ConsumerState<ManualFoodPage> {
  late DateTime _date = _today;
  Meal _meal = mealForNow();
  final List<_ManualItem> _items = [];

  static DateTime get _today {
    final n = DateTime.now();
    return DateTime(n.year, n.month, n.day);
  }

  @override
  void dispose() {
    for (final i in _items) {
      i.grams.dispose();
    }
    super.dispose();
  }

  void _add(String foodId) {
    final existing = _items.where((i) => i.foodId == foodId).firstOrNull;
    setState(() {
      if (existing != null) {
        existing.grams.text = fmtShort((existing.value ?? 0) + defaultPortion(foodById(foodId)));
      } else {
        _items.add(_ManualItem(foodId, defaultPortion(foodById(foodId))));
      }
    });
  }

  void _remove(_ManualItem i) {
    setState(() => _items.remove(i));
    i.grams.dispose();
  }

  void _step(_ManualItem i, double delta) {
    final v = ((i.value ?? 0) + delta).clamp(1, 1000).toDouble();
    setState(() => i.grams.text = fmtShort(v));
  }

  NutrientTotal get _total => _items.fold(const NutrientTotal(), (a, i) => a + _nutrientsOf(i.foodId, i.value ?? 0));

  void _save() {
    if (_items.isEmpty) return showError(context, ArgumentError('Belum ada makanan. Pilih minimal satu makanan.'));
    for (final i in _items) {
      final g = i.value;
      if (g == null || g <= 0 || g > 1000) {
        return showError(context, ArgumentError('Porsi ${foodById(i.foodId).name} harus diisi 1–1000 gram.'));
      }
    }
    try {
      ref.read(foodLogProvider.notifier).addAll([
        for (final i in _items) FoodEntry(id: newId('f'), childId: widget.childId, date: _date, meal: _meal, foodId: i.foodId, grams: i.value!),
      ]);
      showInfo(context, 'Makanan ${_meal.label.toLowerCase()} tersimpan (${_items.length} menu).');
      context.pushReplacement('/child/${widget.childId}/nutrition');
    } catch (e) {
      showError(context, e);
    }
  }

  Widget _label(String t) => Padding(
        padding: const EdgeInsets.only(top: 20, bottom: 10),
        child: Text(t, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: textDark)),
      );

  @override
  Widget build(BuildContext context) {
    final child = ref.watch(childrenProvider).firstWhere((c) => c.id == widget.childId);
    final today = _today;
    final yesterday = today.subtract(const Duration(days: 1));
    final t = _total;
    return Scaffold(
      backgroundColor: pageBg,
      appBar: AppBar(title: const Text('Catat Makanan')),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 16, 16, 40), children: [
        if (needsExclusiveBreastfeeding(child.ageMonths))
          ExclusiveBreastfeedingNotice(child: child)
        else ...[
          Text('Isi makanan yang dimakan ${child.name} (${fmtAge(child.ageDays)}).', style: const TextStyle(color: textGray, fontSize: 14.5)),
          _label('Kapan?'),
          Wrap(spacing: 8, runSpacing: 8, children: [
            ChoiceChip(label: const Text('Hari ini'), selected: _date == today, onSelected: (_) => setState(() => _date = today)),
            ChoiceChip(label: const Text('Kemarin'), selected: _date == yesterday, onSelected: (_) => setState(() => _date = yesterday)),
            ActionChip(
              avatar: const Icon(Icons.event, size: 18),
              label: Text(_date == today || _date == yesterday ? 'Tanggal lain' : fmtDmy(_date)),
              onPressed: () async {
                final d = await showDatePicker(
                  context: context,
                  firstDate: child.birthDate.isAfter(today.subtract(const Duration(days: 60))) ? child.birthDate : today.subtract(const Duration(days: 60)),
                  lastDate: today,
                  initialDate: _date,
                );
                if (d != null) setState(() => _date = DateTime(d.year, d.month, d.day));
              },
            ),
          ]),
          const SizedBox(height: 10),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final m in Meal.values) ChoiceChip(label: Text(m.label), selected: _meal == m, onSelected: (_) => setState(() => _meal = m)),
          ]),
          _label('Pilih menu'),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final id in _quickFoods)
              ActionChip(
                avatar: Icon(_items.any((i) => i.foodId == id) ? Icons.check_circle : Icons.add_circle_outline, size: 18, color: brandBlue),
                label: Text(foodById(id).name.split(' (').first),
                onPressed: () => _add(id),
              ),
            ActionChip(
              avatar: const Icon(Icons.search, size: 18),
              label: const Text('Cari makanan lain'),
              onPressed: () async {
                final id = await pickFood(context);
                if (id != null) _add(id);
              },
            ),
          ]),
          _label('Porsi (gram)'),
          if (_items.isEmpty)
            const GwCard(child: Text('Belum ada menu. Ketuk menu di atas untuk menambahkan.', style: TextStyle(color: textGray)))
          else
            GwCard(
              padding: const EdgeInsets.fromLTRB(14, 6, 6, 6),
              child: Column(children: [
                for (final i in _items)
                  Row(children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(foodById(i.foodId).name, style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600)),
                        Text('${_nutrientsOf(i.foodId, i.value ?? 0).kcal.round()} kkal', style: const TextStyle(fontSize: 12.5, color: textGray)),
                      ]),
                    ),
                    IconButton(tooltip: 'Kurangi', onPressed: () => _step(i, -5), icon: const Icon(Icons.remove_circle_outline)),
                    SizedBox(
                      width: 64,
                      child: TextField(
                        controller: i.grams,
                        textAlign: TextAlign.center,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: const InputDecoration(suffixText: 'g', contentPadding: EdgeInsets.symmetric(horizontal: 6, vertical: 10)),
                        onChanged: (_) => setState(() {}),
                      ),
                    ),
                    IconButton(tooltip: 'Tambah', onPressed: () => _step(i, 5), icon: const Icon(Icons.add_circle_outline)),
                    IconButton(
                      tooltip: 'Hapus',
                      onPressed: () => _remove(i),
                      icon: const Icon(Icons.delete_outline, color: Color(0xFFDC2626)),
                    ),
                  ]),
              ]),
            ),
          _label('Total gizi'),
          Row(children: [
            Expanded(child: MacroTile(label: 'Kalori', value: '${t.kcal.round()} kkal', color: brandBlue, bg: const Color(0xFFEFF6FF))),
            const SizedBox(width: 10),
            Expanded(child: MacroTile(label: 'Protein', value: '${fmtG(t.protein)} g', color: macroColors['Protein']!.$1, bg: macroColors['Protein']!.$2)),
          ]),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(child: MacroTile(label: 'Karbohidrat', value: '${fmtG(t.carb)} g', color: macroColors['Karbohidrat']!.$1, bg: macroColors['Karbohidrat']!.$2)),
            const SizedBox(width: 10),
            Expanded(child: MacroTile(label: 'Lemak', value: '${fmtG(t.fat)} g', color: macroColors['Lemak']!.$1, bg: macroColors['Lemak']!.$2)),
          ]),
          const SizedBox(height: 22),
          PrimaryButton('Simpan Catatan Makan', icon: Icons.check, onPressed: _items.isEmpty ? null : _save),
        ],
      ]),
    );
  }
}

/// Pilih jenis makanan dari tabel pangan (bisa dicari).
Future<String?> pickFood(BuildContext context) {
  var query = '';
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    builder: (c) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.75,
      builder: (c, scroll) => StatefulBuilder(builder: (c, setSheet) {
        final q = query.trim().toLowerCase();
        final list = foods.where((f) => q.isEmpty || f.name.toLowerCase().contains(q) || f.group.toLowerCase().contains(q)).toList();
        return ListView(controller: scroll, children: [
          const Padding(padding: EdgeInsets.fromLTRB(16, 16, 16, 8), child: Text('Pilih makanan', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700))),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
            child: TextField(
              decoration: InputDecoration(
                prefixIcon: const Icon(Icons.search),
                hintText: 'Cari, mis. telur, ikan, pisang',
                filled: true,
                fillColor: const Color(0xFFF1F5F9),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
              ),
              onChanged: (v) => setSheet(() => query = v),
            ),
          ),
          if (list.isEmpty) const Padding(padding: EdgeInsets.all(24), child: Text('Makanan tidak ditemukan.', style: TextStyle(color: textGray))),
          for (final g in {for (final f in list) f.group}) ...[
            Padding(padding: const EdgeInsets.fromLTRB(16, 8, 16, 4), child: Text(g, style: const TextStyle(color: textGray, fontWeight: FontWeight.w600))),
            for (final f in list.where((f) => f.group == g))
              ListTile(
                dense: true,
                title: Text(f.name),
                subtitle: Text('${f.kcal.round()} kkal • protein ${fmtNum(f.protein)} g per 100 g'),
                onTap: () => Navigator.pop(c, f.id),
              ),
          ],
        ]);
      }),
    ),
  );
}

// ================================================================ Laporan Gizi Harian Anak
const _dayShort = ['Sen', 'Sel', 'Rab', 'Kam', 'Jum', 'Sab', 'Min'];

class NutritionPage extends ConsumerStatefulWidget {
  const NutritionPage({super.key, required this.childId});
  final String childId;
  @override
  ConsumerState<NutritionPage> createState() => _NutritionPageState();
}

class _NutritionPageState extends ConsumerState<NutritionPage> {
  bool _monthly = false;
  late DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);

  @override
  Widget build(BuildContext context) {
    final child = ref.watch(childrenProvider).firstWhere((c) => c.id == widget.childId);
    final log = ref.watch(foodLogProvider).where((e) => e.childId == child.id).toList();
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    NutrientTotal dayTotal(DateTime d) => totalOf(log.where((e) => sameDay(e.date, d)));
    final todayEntries = log.where((e) => sameDay(e.date, today)).toList();
    final t = totalOf(todayEntries);

    return Scaffold(
      backgroundColor: pageBg,
      appBar: AppBar(title: const Text('Laporan Gizi Harian Anak')),
      floatingActionButton: needsExclusiveBreastfeeding(child.ageMonths)
          ? null
          : FloatingActionButton(
              tooltip: 'Catat makanan',
              backgroundColor: const Color(0xFF1E88E5),
              foregroundColor: Colors.white,
              shape: const CircleBorder(),
              onPressed: () => context.push('/child/${child.id}/food/manual'),
              child: const Icon(Icons.add, size: 32),
            ),
      body: ListView(padding: const EdgeInsets.fromLTRB(16, 20, 16, 100), children: [
        if (needsExclusiveBreastfeeding(child.ageMonths))
          ExclusiveBreastfeedingNotice(child: child)
        else ...[
          GwCard(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Ringkasan Hari Ini • ${child.name}', style: const TextStyle(color: textGray)),
              const SizedBox(height: 4),
              Text('Kalori: ${t.kcal.round()} kcal', style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: Colors.black)),
            ]),
          ),
          const SizedBox(height: 14),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 12,
            crossAxisSpacing: 12,
            childAspectRatio: 2.1,
            children: [
              for (final (k, v) in [('Protein', t.protein), ('Karbohidrat', t.carb), ('Lemak', t.fat), ('Serat', t.fiber)])
                MacroTile(label: k, value: '${fmtG(v)} g', color: macroColors[k]!.$1, bg: macroColors[k]!.$2),
            ],
          ),
          const SizedBox(height: 18),
          Row(children: [
            Expanded(child: _TabButton('Tren 7 Hari', !_monthly, () => setState(() => _monthly = false))),
            const SizedBox(width: 12),
            Expanded(child: _TabButton('Tren Bulanan', _monthly, () => setState(() => _monthly = true))),
          ]),
          const SizedBox(height: 16),
          GwCard(
            padding: const EdgeInsets.fromLTRB(16, 18, 16, 16),
            child: _monthly ? _monthlyChart(log) : _weeklyChart(today, dayTotal),
          ),
          const SizedBox(height: 6),
          _AdequacyCard(child: child, today: t),
          const SectionTitle('Catatan makan hari ini'),
          if (todayEntries.isEmpty)
            const Text('Belum ada catatan hari ini. Tekan + untuk memotret makanan.', style: TextStyle(color: textGray))
          else
            for (final m in Meal.values)
              if (todayEntries.any((e) => e.meal == m))
                GwCard(
                  padding: const EdgeInsets.fromLTRB(16, 10, 6, 10),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(m.label, style: const TextStyle(fontWeight: FontWeight.w700)),
                    for (final e in todayEntries.where((e) => e.meal == m))
                      Row(children: [
                        Expanded(child: Text('${foodById(e.foodId).name} • ${fmtShort(e.grams)} g')),
                        Text('${nutrientsOf(e).kcal.round()} kkal', style: const TextStyle(color: textGray)),
                        IconButton(
                          tooltip: 'Hapus',
                          icon: const Icon(Icons.delete_outline, size: 20),
                          onPressed: () => ref.read(foodLogProvider.notifier).remove(e.id),
                        ),
                      ]),
                  ]),
                ),
        ],
      ]),
    );
  }

  Widget _weeklyChart(DateTime today, NutrientTotal Function(DateTime) dayTotal) {
    final days = [for (var i = 6; i >= 0; i--) today.subtract(Duration(days: i))];
    final totals = [for (final d in days) dayTotal(d)];
    return _TrendChart(
      title: 'Tren 7 hari',
      labels: [for (final d in days) _dayShort[d.weekday - 1]],
      totals: totals,
    );
  }

  Widget _monthlyChart(List<FoodEntry> log) {
    // Rata-rata asupan harian per minggu dalam bulan terpilih (M1 = tanggal 1–7, dst.), hanya hari yang punya catatan.
    final weeks = <NutrientTotal>[];
    final labels = <String>[];
    final daysInMonth = DateTime(_month.year, _month.month + 1, 0).day;
    for (var w = 0; w * 7 < daysInMonth; w++) {
      final days = [
        for (var d = w * 7 + 1; d <= math.min(daysInMonth, w * 7 + 7); d++) DateTime(_month.year, _month.month, d),
      ];
      final withData = days.where((d) => log.any((e) => sameDay(e.date, d))).toList();
      final sum = withData.fold(const NutrientTotal(), (a, d) => a + totalOf(log.where((e) => sameDay(e.date, d))));
      final n = math.max(1, withData.length);
      weeks.add(NutrientTotal(kcal: sum.kcal / n, protein: sum.protein / n, carb: sum.carb / n, fat: sum.fat / n, fiber: sum.fiber / n));
      labels.add('M${w + 1}');
    }
    final now = DateTime.now();
    final canNext = _month.isBefore(DateTime(now.year, now.month));
    return _TrendChart(
      title: 'Tren ${monthsLong[_month.month - 1]} ${_month.year}',
      labels: labels,
      totals: weeks,
      onPrev: () => setState(() => _month = DateTime(_month.year, _month.month - 1)),
      onNext: canNext ? () => setState(() => _month = DateTime(_month.year, _month.month + 1)) : null,
      monthly: true,
    );
  }
}

class _TabButton extends StatelessWidget {
  const _TabButton(this.label, this.selected, this.onTap);
  final String label;
  final bool selected;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => SizedBox(
        height: 46,
        child: TextButton(
          style: TextButton.styleFrom(
            backgroundColor: selected ? const Color(0xFF2E7EFE) : Colors.transparent,
            foregroundColor: selected ? Colors.white : const Color(0xFF4B5563),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            textStyle: const TextStyle(fontSize: 16),
          ),
          onPressed: onTap,
          child: Text(label),
        ),
      );
}

class _TrendChart extends StatelessWidget {
  const _TrendChart({required this.title, required this.labels, required this.totals, this.onPrev, this.onNext, this.monthly = false});
  final String title;
  final List<String> labels;
  final List<NutrientTotal> totals;
  final VoidCallback? onPrev;
  final VoidCallback? onNext;
  final bool monthly;

  static const _carb = Color(0xFF2E7EFE);
  static const _prot = Color(0xFF10B981);
  static const _fib = Color(0xFFF59E0B);
  static const _fat = Color(0xFFEF4444);

  @override
  Widget build(BuildContext context) {
    final withData = totals.where((t) => t.kcal > 0).toList();
    double avg(double Function(NutrientTotal) f) => withData.isEmpty ? 0 : withData.map(f).reduce((a, b) => a + b) / withData.length;
    Widget legend(Color c, String name, double v) => Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(padding: const EdgeInsets.only(top: 3), child: CircleAvatar(radius: 7, backgroundColor: c)),
          const SizedBox(width: 10),
          Flexible(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(name, style: const TextStyle(fontSize: 15)),
              Text('Rata-rata: ${fmtG(v)}g', style: const TextStyle(color: Color(0xFF4B5563), fontSize: 12.5)),
            ]),
          ),
        ]);
    LineChartBarData line(double Function(NutrientTotal) f, Color c, {bool area = false}) => LineChartBarData(
          spots: [for (var i = 0; i < totals.length; i++) FlSpot(i.toDouble(), f(totals[i]))],
          color: c,
          barWidth: 2.5,
          isCurved: true,
          preventCurveOverShooting: true,
          dotData: FlDotData(show: !area),
          belowBarData: area
              ? BarAreaData(
                  show: true,
                  gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [c.withValues(alpha: 0.18), c.withValues(alpha: 0.02)]),
                )
              : BarAreaData(show: false),
        );
    final maxV = totals.fold<double>(0, (m, t) => math.max(m, math.max(t.carb, math.max(t.protein, math.max(t.fat, t.fiber)))));
    final maxY = maxV <= 0 ? 10.0 : (maxV * 1.2 / 5).ceil() * 5.0;
    const names = ['Karbohidrat', 'Protein', 'Serat', 'Lemak'];
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (monthly)
        Row(children: [
          IconButton(tooltip: 'Bulan sebelumnya', onPressed: onPrev, icon: const Icon(Icons.chevron_left)),
          Expanded(child: Text(title, textAlign: TextAlign.center, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700))),
          IconButton(tooltip: 'Bulan berikutnya', onPressed: onNext, icon: const Icon(Icons.chevron_right)),
        ])
      else
        Padding(padding: const EdgeInsets.only(left: 6), child: Text(title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700))),
      const SizedBox(height: 14),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6),
        child: Column(children: [
          Row(children: [Expanded(child: legend(_carb, 'Karbo', avg((t) => t.carb))), Expanded(child: legend(_prot, 'Protein', avg((t) => t.protein)))]),
          const SizedBox(height: 12),
          Row(children: [Expanded(child: legend(_fib, 'Serat', avg((t) => t.fiber))), Expanded(child: legend(_fat, 'Lemak', avg((t) => t.fat)))]),
        ]),
      ),
      const SizedBox(height: 18),
      SizedBox(
        height: 230,
        child: LineChart(
          LineChartData(
            minY: 0,
            maxY: maxY,
            minX: 0,
            maxX: (totals.length - 1).toDouble(),
            lineBarsData: [
              line((t) => t.carb, _carb, area: true),
              line((t) => t.protein, _prot),
              line((t) => t.fiber, _fib),
              line((t) => t.fat, _fat),
            ],
            borderData: FlBorderData(show: false),
            gridData: FlGridData(drawVerticalLine: false, horizontalInterval: maxY / 4, getDrawingHorizontalLine: (_) => const FlLine(color: Color(0xFFE5E7EB), strokeWidth: 1)),
            titlesData: FlTitlesData(
              topTitles: const AxisTitles(),
              rightTitles: const AxisTitles(),
              leftTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: 36,
                  interval: maxY / 4,
                  getTitlesWidget: (v, m) => Text(v.round().toString(), style: const TextStyle(color: textGray, fontSize: 12)),
                ),
              ),
              bottomTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  interval: 1,
                  reservedSize: 26,
                  getTitlesWidget: (v, m) => Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(labels[v.toInt()], style: const TextStyle(color: textGray, fontSize: 12.5)),
                  ),
                ),
              ),
            ),
            lineTouchData: LineTouchData(
              touchTooltipData: LineTouchTooltipData(
                getTooltipColor: (_) => const Color(0xFFFDFDFD),
                tooltipBorder: const BorderSide(color: Color(0xFFD1D5DB)),
                getTooltipItems: (spots) => [
                  for (final s in spots)
                    LineTooltipItem(
                      '${s.barIndex == 0 ? '${labels[s.x.toInt()]}\n' : ''}${names[s.barIndex]}: ${fmtG(s.y)}g',
                      TextStyle(color: [_carb, _prot, _fib, _fat][s.barIndex], fontWeight: FontWeight.w700, fontSize: 12.5),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
      const SizedBox(height: 14),
      Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: tipsBg, borderRadius: BorderRadius.circular(14)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Icon(Icons.info_outline, color: brandBlue, size: 20),
            const SizedBox(width: 8),
            Expanded(child: Text('Cara Membaca Grafik ${monthly ? 'Bulanan' : '7 Hari'}', style: const TextStyle(fontWeight: FontWeight.w700))),
          ]),
          const SizedBox(height: 6),
          Text(
            monthly
                ? 'Setiap titik (M1–M5) adalah rata-rata asupan harian pada minggu itu, dihitung dari hari yang memiliki catatan. '
                    'Ketuk grafik untuk melihat angka tiap zat gizi.'
                : 'Setiap titik adalah total asupan satu hari dari catatan makan. Hari tanpa catatan bernilai 0. '
                    'Ketuk grafik untuk melihat angka tiap zat gizi.',
            style: const TextStyle(color: Color(0xFF374151), fontSize: 13),
          ),
        ]),
      ),
    ]);
  }
}

/// Kecukupan energi/protein hari ini (ER-2.1/ER-2.2) dan rekomendasi protein hewani.
class _AdequacyCard extends StatelessWidget {
  const _AdequacyCard({required this.child, required this.today});
  final Child child;
  final NutrientTotal today;
  @override
  Widget build(BuildContext context) {
    final akg = akgForAgeMonths(child.ageMonths);
    final mpasi = mpasiEnergyTarget(child.ageMonths);
    final recs = proteinRecommendations();
    Widget bar(String label, double v, double target, String unit) {
      final r = target <= 0 ? 0.0 : (v / target).clamp(0.0, 1.0);
      return Padding(
        padding: const EdgeInsets.only(top: 10),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text(label)),
            Text('${v.round()} / ${target.round()} $unit', style: const TextStyle(fontWeight: FontWeight.w600)),
          ]),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: r,
              minHeight: 10,
              backgroundColor: const Color(0xFFE5E7EB),
              color: r >= 1 ? brandGreen : brandBlue,
            ),
          ),
        ]),
      );
    }

    return GwCard(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Kecukupan hari ini', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
        if (mpasi != null) bar('Energi dari MPASI', today.kcal, mpasi, 'kkal'),
        const SizedBox(height: 10),
        Text(
          'Target energi MPASI untuk anak yang masih menyusu (WHO): ${mpasi?.round() ?? '-'} kkal/hari; sisanya dari ASI, yang tidak dicatat. '
          'AKG total ${akg.group.toLowerCase()} (Permenkes 28/2019): ${akg.kcal.round()} kkal dan protein ${akg.protein.round()} g per hari.',
          style: const TextStyle(color: textGray, fontSize: 12.5),
        ),
        const SizedBox(height: 14),
        const Text('Sumber protein hewani yang dianjurkan', style: TextStyle(fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final f in recs)
            Chip(
              avatar: const Icon(Icons.egg_alt_outlined, size: 18, color: brandBlue),
              label: Text('${f.name.split(' (').first} • ${fmtNum(f.protein)} g/100 g'),
            ),
        ]),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton(onPressed: () => context.push('/child/${child.id}/recipes'), child: const Text('Lihat menu rekomendasi ›')),
        ),
      ]),
    );
  }
}

// ================================================================ Rekomendasi Makanan
IconData recipeIcon(String id) => switch (id) {
      'bubur_hati' || 'bubur_ayam_kacang_hijau' => Icons.rice_bowl,
      'puree_labu_ikan' || 'nasi_tim_salmon' => Icons.set_meal,
      'bubur_telur_bayam' || 'telur_dadar_sayur' => Icons.egg_alt,
      'puree_pisang_alpukat' => Icons.spa,
      'sup_telur_bayam' => Icons.soup_kitchen,
      'nasi_tim_hati_tempe' => Icons.ramen_dining,
      _ => Icons.icecream,
    };

List<Color> recipeColors(String id) {
  const palettes = [
    [Color(0xFFFFE0C2), Color(0xFFF8B07A)],
    [Color(0xFFD9F2E1), Color(0xFF7CCB97)],
    [Color(0xFFDCE8FF), Color(0xFF86AEFA)],
    [Color(0xFFFCE1EC), Color(0xFFF29BBE)],
    [Color(0xFFFFF2C2), Color(0xFFF2CB54)],
  ];
  return palettes[id.codeUnits.fold(0, (a, b) => a + b) % palettes.length];
}

class RecipeImage extends StatelessWidget {
  const RecipeImage({super.key, required this.recipe, this.size, this.radius = 16, this.iconSize = 44});
  final Recipe recipe;
  final double? size;
  final double radius;
  final double iconSize;
  @override
  Widget build(BuildContext context) {
    final c = recipeColors(recipe.id);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: c),
      ),
      child: Icon(recipeIcon(recipe.id), color: Colors.white, size: iconSize, shadows: const [Shadow(color: Color(0x33000000), blurRadius: 6)]),
    );
  }
}

class RecipesPage extends ConsumerWidget {
  const RecipesPage({super.key, required this.childId});
  final String childId;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final child = ref.watch(childrenProvider).firstWhere((c) => c.id == childId);
    final last = ref.watch(childMeasurementsProvider(childId)).lastOrNull;
    final status = last == null ? null : statusOf(last.result).status;
    final color = status == null ? brandBlue : statusColor(status);
    final m = child.ageMonths;
    final list = recipesForAge(m);
    final (freq, portion) = m < 9
        ? ('2–3 kali makan utama + 1–2 kali selingan', 'mulai 2–3 sendok makan, bertahap hingga ½ mangkuk 250 ml')
        : m < 12
            ? ('3–4 kali makan utama + 1–2 kali selingan', '½–¾ mangkuk 250 ml')
            : ('3–4 kali makan utama + 1–2 kali selingan', '¾–1 mangkuk 250 ml');
    return Scaffold(
      backgroundColor: pageBg,
      appBar: AppBar(title: const Text('Rekomendasi Makanan')),
      body: ListView(padding: EdgeInsets.zero, children: [
        Container(
          color: color,
          padding: const EdgeInsets.fromLTRB(16, 22, 20, 24),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            CircleAvatar(
              radius: 28,
              backgroundColor: Colors.white,
              child: Icon(status == GrowthStatus.normal ? Icons.check_circle_outline : Icons.warning_amber_rounded,
                  color: color == brandYellow ? const Color(0xFFD97706) : color, size: 32),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(status == null ? 'Menu untuk ${child.name}' : 'Status: ${status.label}',
                    style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w800)),
                const SizedBox(height: 6),
                Text(
                  switch (status) {
                    GrowthStatus.kurang => 'Rekomendasi makanan tinggi kalori dan protein untuk pemulihan gizi',
                    GrowthStatus.waspada => 'Perbanyak protein hewani dan makanan padat energi',
                    GrowthStatus.lebih => 'Menu seimbang; batasi makanan manis dan gorengan',
                    GrowthStatus.normal => 'Menu bergizi seimbang untuk menjaga pertumbuhan optimal',
                    null => 'Menu sesuai usia ${fmtAge(child.ageDays)}',
                  },
                  style: const TextStyle(color: Colors.white, fontSize: 15.5, height: 1.35),
                ),
              ]),
            ),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 32),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (needsExclusiveBreastfeeding(m))
              ExclusiveBreastfeedingNotice(child: child)
            else ...[
              TipsBox(
                title: 'Tips Nutrisi',
                bg: const Color(0xFFFEF9C3),
                fg: const Color(0xFF1F2937),
                border: const Color(0xFFFDE047),
                items: [
                  'Berikan makanan dengan protein hewani minimal 2x sehari',
                  'Sertakan sayuran hijau dalam setiap menu',
                  'Usia ${child.ageMonths.floor()} bulan: $freq, porsi $portion',
                  if (m < 12) 'Tanpa gula dan garam tambahan sebelum usia 1 tahun',
                  'Variasikan menu untuk menghindari kebosanan',
                ],
              ),
              const SectionTitle('Menu Rekomendasi'),
              for (final r in list) _RecipeCard(recipe: r, childId: childId),
              const SizedBox(height: 10),
              const Align(alignment: Alignment.centerLeft, child: DraftBadge(text: 'Draf resep — perlu ditinjau ahli gizi')),
            ],
          ]),
        ),
      ]),
    );
  }
}

class _RecipeCard extends StatelessWidget {
  const _RecipeCard({required this.recipe, required this.childId});
  final Recipe recipe;
  final String childId;
  @override
  Widget build(BuildContext context) {
    final n = recipeNutrients(recipe);
    return GwCard(
      margin: const EdgeInsets.only(bottom: 14),
      onTap: () => context.push('/recipe/${recipe.id}?child=$childId'),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        RecipeImage(recipe: recipe, size: 96),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: Text(recipe.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16.5, color: textDark))),
              const Icon(Icons.chevron_right, color: textGray),
            ]),
            const SizedBox(height: 4),
            Text(recipe.description, style: const TextStyle(color: Color(0xFF4B5563), fontSize: 14)),
            const SizedBox(height: 8),
            Wrap(spacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
              const Icon(Icons.schedule, size: 16, color: textGray),
              Text('${recipe.minutes} menit', style: const TextStyle(color: textGray, fontSize: 13)),
              const Text('•', style: TextStyle(color: textGray)),
              Text('${n.kcal.round()} kkal', style: const TextStyle(color: textGray, fontSize: 13)),
              const Text('•', style: TextStyle(color: textGray)),
              Text('${fmtG(n.protein)}g protein', style: const TextStyle(color: textGray, fontSize: 13)),
            ]),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
              decoration: BoxDecoration(color: const Color(0xFFDCFCE7), borderRadius: BorderRadius.circular(6)),
              child: Text(recipe.difficulty, style: const TextStyle(color: Color(0xFF15803D), fontSize: 13)),
            ),
          ]),
        ),
      ]),
    );
  }
}

// ================================================================ Detail Makanan
class RecipeDetailPage extends ConsumerWidget {
  const RecipeDetailPage({super.key, required this.recipeId, this.childId});
  final String recipeId;
  final String? childId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final r = recipeById(recipeId);
    final n = recipeNutrients(r);
    Widget tag(String t) => Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          decoration: BoxDecoration(color: const Color(0xFFDCFCE7), borderRadius: BorderRadius.circular(20)),
          child: Text(t, style: const TextStyle(color: Color(0xFF15803D), fontSize: 14)),
        );
    Widget heading(String t, {IconData? icon}) => Padding(
          padding: const EdgeInsets.only(top: 26, bottom: 10),
          child: Row(children: [
            if (icon != null) ...[Icon(icon, color: brandBlue), const SizedBox(width: 10)],
            Text(t, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: textDark)),
          ]),
        );
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(title: const Text('Detail Makanan')),
      body: ListView(padding: EdgeInsets.zero, children: [
        SizedBox(height: 240, width: double.infinity, child: RecipeImage(recipe: r, radius: 0, iconSize: 110)),
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 18, 18, 36),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(r.name, style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: Color(0xFF111827))),
            const SizedBox(height: 12),
            Wrap(spacing: 16, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
              Row(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.schedule, color: Color(0xFF4B5563)),
                const SizedBox(width: 6),
                Text('${r.minutes} menit', style: const TextStyle(fontSize: 15.5, color: Color(0xFF4B5563))),
              ]),
              Row(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.people_outline, color: Color(0xFF4B5563)),
                const SizedBox(width: 6),
                Text('${r.servings} porsi', style: const TextStyle(fontSize: 15.5, color: Color(0xFF4B5563))),
              ]),
              Row(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.restaurant, color: brandBlue),
                const SizedBox(width: 6),
                Text('${n.kcal.round()} kcal/porsi', style: const TextStyle(fontSize: 15.5, color: brandBlue, fontWeight: FontWeight.w700)),
              ]),
            ]),
            const SizedBox(height: 12),
            Wrap(spacing: 10, runSpacing: 8, children: [
              if (n.protein >= 8) tag('Bergizi Tinggi'),
              tag(r.difficulty),
              tag('Untuk Anak ${r.minMonths}–${r.maxMonths} bln'),
            ]),
            heading('Deskripsi', icon: Icons.restaurant_menu),
            Text(r.description, style: const TextStyle(fontSize: 15.5, color: Color(0xFF374151))),
            const SizedBox(height: 6),
            Text('Tekstur: ${r.texture}', style: const TextStyle(color: textGray)),
            heading('Informasi Gizi (per porsi)'),
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: 2.4,
              children: [
                MacroTile(label: 'Protein', value: '${fmtG(n.protein)}g', color: const Color(0xFF1D5BF6), bg: const Color(0xFFEEF4FF)),
                MacroTile(label: 'Karbohidrat', value: '${fmtG(n.carb)}g', color: const Color(0xFF16A34A), bg: const Color(0xFFEFFBF2)),
                MacroTile(label: 'Lemak', value: '${fmtG(n.fat)}g', color: const Color(0xFFCA8A04), bg: const Color(0xFFFEFCE8)),
                MacroTile(label: 'Serat', value: '${fmtG(n.fiber)}g', color: const Color(0xFF9333EA), bg: const Color(0xFFFAF5FF)),
              ],
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: MacroTile(label: 'Vitamin & mineral utama', value: r.vitamins, color: const Color(0xFFEA580C), bg: const Color(0xFFFFF5EC)),
            ),
            heading('Bahan-Bahan'),
            for (final (id, g) in r.ingredients) _Bullet('${foodById(id).name.split(' (').first} — ${fmtShort(g * r.servings)} g'),
            for (final s in r.seasonings) _Bullet(s),
            heading('Cara Membuat'),
            for (var i = 0; i < r.steps.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  CircleAvatar(radius: 13, backgroundColor: brandBlue, child: Text('${i + 1}', style: const TextStyle(color: Colors.white, fontSize: 13))),
                  const SizedBox(width: 12),
                  Expanded(child: Text(r.steps[i], style: const TextStyle(fontSize: 15, height: 1.4))),
                ]),
              ),
            const SizedBox(height: 8),
            Text('Nilai gizi dihitung dari bahan per porsi (tabel pangan perkiraan). Bahan untuk ${r.servings} porsi.',
                style: const TextStyle(color: textGray, fontSize: 12.5)),
            const SizedBox(height: 8),
            const DraftBadge(text: 'Draf resep — perlu ditinjau ahli gizi'),
            if (childId != null) ...[
              const SizedBox(height: 22),
              PrimaryButton('Catat sebagai Makanan Hari Ini', icon: Icons.playlist_add, onPressed: () {
                final now = DateTime.now();
                final day = DateTime(now.year, now.month, now.day);
                ref.read(foodLogProvider.notifier).addAll([
                  for (final (id, g) in r.ingredients)
                    FoodEntry(id: newId('f'), childId: childId!, date: day, meal: mealForNow(now), foodId: id, grams: g),
                ]);
                showInfo(context, '1 porsi ${r.name} dicatat (${mealForNow(now).label}).');
              }),
            ],
          ]),
        ),
      ]),
    );
  }
}

class _Bullet extends StatelessWidget {
  const _Bullet(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Row(children: [
          const CircleAvatar(radius: 6, backgroundColor: brandBlue),
          const SizedBox(width: 16),
          Expanded(child: Text(text, style: const TextStyle(fontSize: 15.5, color: Color(0xFF374151)))),
        ]),
      );
}
