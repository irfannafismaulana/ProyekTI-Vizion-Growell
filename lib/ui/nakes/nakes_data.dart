import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/status.dart';
import '../../core/zscore.dart';
import '../../models.dart';
import '../../state/providers.dart';

/// Kategori status pada desain Tenakes, dihitung dari pengukuran terakhir (z-score WHO):
/// - Indikasi stunting: TB/U < -2 SD
/// - Perlu perhatian: status aplikasi Kurang / Waspada / Gizi lebih (selain stunting)
/// - Sesuai acuan: Normal
/// - Belum diukur: belum ada pengukuran
const nakesStatuses = ['Indikasi stunting', 'Perlu perhatian', 'Sesuai acuan', 'Belum diukur'];

String nakesStatusOf(Measurement? m) {
  if (m == null) return 'Belum diukur';
  if (roundZ(m.result.zHeightForAge) < -2) return 'Indikasi stunting';
  return statusOf(m.result).status == GrowthStatus.normal ? 'Sesuai acuan' : 'Perlu perhatian';
}

int _rank(String s) => switch (s) {
  'Indikasi stunting' => 0,
  'Perlu perhatian' => 1,
  'Belum diukur' => 2,
  _ => 3,
};

/// Satu baris anak binaan untuk dashboard, daftar, dan ekspor.
class ChildRow {
  const ChildRow({required this.child, required this.parentName, required this.last, required this.status});
  final Child child;
  final String parentName;
  final Measurement? last;
  final String status;
  int get ageMonths => child.ageMonths.floor();
}

/// Filter posyandu dashboard (null = semua). Ekspor mengikuti filter ini.
class NakesPosyanduFilter extends Notifier<String?> {
  @override
  String? build() => null;
  void set(String? v) => state = v;
}

final nakesPosyanduProvider = NotifierProvider<NakesPosyanduFilter, String?>(NakesPosyanduFilter.new);

/// Semua anak yang terlihat oleh nakes (RLS), urut prioritas: stunting → perlu perhatian → belum diukur → sesuai.
final nakesAllRowsProvider = Provider<List<ChildRow>>((ref) {
  final users = {for (final u in ref.watch(usersProvider)) u.id: u.name};
  final rows =
      [
        for (final c in ref.watch(childrenProvider))
          () {
            final last = ref.watch(childMeasurementsProvider(c.id)).lastOrNull;
            return ChildRow(child: c, parentName: users[c.parentId] ?? 'Orang tua', last: last, status: nakesStatusOf(last));
          }(),
      ]..sort((a, b) {
        final r = _rank(a.status).compareTo(_rank(b.status));
        return r != 0 ? r : a.child.name.compareTo(b.child.name);
      });
  return rows;
});

final nakesRowsProvider = Provider<List<ChildRow>>((ref) {
  final p = ref.watch(nakesPosyanduProvider);
  return ref.watch(nakesAllRowsProvider).where((r) => p == null || r.child.posyandu == p).toList();
});

ChildRow? rowOf(WidgetRef ref, String childId) {
  for (final r in ref.watch(nakesAllRowsProvider)) {
    if (r.child.id == childId) return r;
  }
  return null;
}
