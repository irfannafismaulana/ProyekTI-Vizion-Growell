import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/nutrition.dart';
import '../../models.dart';
import '../../state/providers.dart';
import '../common.dart' show fmtAge, fmtNum, fmtZ;
import '../growth_pages.dart' show GrowthPage;
import '../theme/theme.dart';
import '../widgets/avatar.dart';
import 'nakes_comm.dart';
import 'nakes_data.dart';
import 'nakes_ui.dart';
import 'nakes_visits.dart';

class ChildTile extends StatelessWidget {
  const ChildTile({super.key, required this.row});
  final ChildRow row;
  @override
  Widget build(BuildContext context) => Panel(
    children: [
      Row(
        children: [
          ChildAvatar(child: row.child, size: 44),
          const SizedBox(width: GwSpace.s3),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(row.child.name, style: GwText.titleS),
                Text(
                  '${fmtAge(row.child.ageDays)} • ${row.parentName} • ${row.child.posyandu}',
                  style: GwText.caption.copyWith(color: NakesColors.muted),
                ),
              ],
            ),
          ),
        ],
      ),
      StatusText(row.status),
      ActionButton('Lihat detail', () => openPage(context, ChildDetail(childId: row.child.id)), secondary: true),
    ],
  );
}

class ChildrenPage extends ConsumerStatefulWidget {
  const ChildrenPage({super.key});
  @override
  ConsumerState<ChildrenPage> createState() => _ChildrenPageState();
}

class _ChildrenPageState extends ConsumerState<ChildrenPage> {
  String _query = '';
  String _status = 'Semua status';
  @override
  Widget build(BuildContext context) {
    final p = ref.watch(nakesPosyanduProvider);
    final rows = ref
        .watch(nakesRowsProvider)
        .where(
          (r) =>
              '${r.child.name} ${r.parentName}'.toLowerCase().contains(_query.toLowerCase()) &&
              (_status == 'Semua status' || r.status == _status),
        )
        .toList();
    return NakesPage(
      title: 'Baduta binaan',
      subtitle: p ?? 'Semua posyandu',
      back: true,
      children: [
        TextField(
          onChanged: (v) => setState(() => _query = v),
          decoration: const InputDecoration(hintText: 'Cari nama anak atau orang tua', prefixIcon: Icon(Icons.search)),
        ),
        DropdownButtonFormField<String>(
          initialValue: _status,
          isExpanded: true,
          items: ['Semua status', ...nakesStatuses].map((s) => DropdownMenuItem(value: s, child: Text(s))).toList(),
          onChanged: (v) => setState(() => _status = v!),
        ),
        Text('${rows.length} anak ditemukan', style: const TextStyle(color: NakesColors.muted)),
        if (rows.isEmpty) const Panel(children: [Text('Anak tidak ditemukan. Coba ubah pencarian atau filter.')]),
        for (final r in rows) ChildTile(row: r),
      ],
    );
  }
}

class ChildDetail extends ConsumerWidget {
  const ChildDetail({super.key, required this.childId});
  final String childId;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final r = rowOf(ref, childId);
    if (r == null) return const NakesPage(title: 'Anak', back: true, children: [Text('Data anak tidak ditemukan.')]);
    final m = r.last;
    final rec = ref.watch(latestRecommendationProvider(childId));
    final next = ref.watch(nextAppointmentProvider(childId));
    return NakesPage(
      title: r.child.name,
      subtitle: 'Binaan / detail anak',
      back: true,
      children: [
        Row(
          children: [
            ChildAvatar(child: r.child, size: 64),
            const SizedBox(width: GwSpace.s4),
            Expanded(
              child: Text('${fmtAge(r.child.ageDays)} • ${r.status}', style: GwText.label.copyWith(color: nakesStatusColor(r.status))),
            ),
          ],
        ),
        Panel(
          children: [
            Text('Orang tua: ${r.parentName}'),
            Text('${r.child.posyandu} • ${r.child.region}'),
            Label(m == null ? 'Belum ada pengukuran' : 'Pengukuran terakhir • ${dateLabel(m.date)}'),
          ],
        ),
        Panel(
          children: [
            Text(
              m == null ? 'Belum ada pengukuran' : '${fmtNum(m.weightKg)} kg        ${fmtNum(m.heightCm)} cm',
              style: GwText.titleL.copyWith(color: NakesColors.brand),
            ),
            if (m != null) const Label('Berat badan              Panjang badan'),
            if (m != null)
              Text(
                'TB/U ${fmtZ(m.result.zHeightForAge)} • BB/U ${fmtZ(m.result.zWeightForAge)}'
                '${m.result.zWeightForHeight == null ? '' : ' • BB/TB ${fmtZ(m.result.zWeightForHeight!)}'} SD',
                style: GwText.caption.copyWith(color: NakesColors.muted),
              ),
          ],
        ),
        if (next != null)
          Panel(
            color: NakesColors.brandSoft,
            children: [
              const Label('Jadwal berikutnya'),
              Text(
                '${next.kind.label} • ${dateLabel(next.date)} • ${timeLabel(next.date)}',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ],
          ),
        if (rec != null)
          Panel(
            children: [
              Label('Rekomendasi terakhir • ${dateLabel(rec.date)}'),
              Text(rec.body, maxLines: 3, overflow: TextOverflow.ellipsis),
            ],
          ),
        Text(
          'Status dihitung dari z-score WHO; indikator risiko tetap perlu ditinjau tenaga kesehatan.',
          style: GwText.caption.copyWith(color: NakesColors.muted),
        ),
        ActionButton('Grafik pertumbuhan', () => openPage(context, GrowthPage(childId: childId, readOnly: true)), secondary: true),
        ActionButton('Laporan gizi harian', () => openPage(context, NakesNutritionPage(childId: childId)), secondary: true),
        ActionButton('Rekomendasi gizi', () => openPage(context, RecommendationPage(childId: childId)), secondary: true),
        ActionButton('Jadwalkan konsultasi', () => openPage(context, VisitForm(childId: childId))),
        ActionButton('Buka pesan orang tua', () => openChatWithParent(context, ref, r.child), secondary: true),
      ],
    );
  }
}

/// Laporan gizi dari catatan makan orang tua (7 hari terakhir) dibanding AKG.
class NakesNutritionPage extends ConsumerWidget {
  const NakesNutritionPage({super.key, required this.childId});
  final String childId;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final r = rowOf(ref, childId);
    if (r == null) return const NakesPage(title: 'Laporan Gizi', back: true, children: [Text('Data anak tidak ditemukan.')]);
    final log = ref.watch(foodLogProvider).where((e) => e.childId == childId).toList();
    final akg = akgForAgeMonths(r.child.ageMonths);
    final now = DateTime.now();
    final days = [for (var i = 0; i < 7; i++) DateTime(now.year, now.month, now.day).subtract(Duration(days: i))];
    return NakesPage(
      title: 'Laporan Gizi',
      subtitle: '${r.child.name} • catatan orang tua',
      back: true,
      children: [
        if (needsExclusiveBreastfeeding(r.child.ageMonths))
          const Panel(children: [Text('Anak di bawah 6 bulan: ASI eksklusif, belum ada catatan MPASI.')]),
        Label('Acuan AKG ${akg.group}: ${akg.kcal.round()} kkal • protein ${akg.protein.round()} g per hari'),
        for (final d in days)
          () {
            final entries = log.where((e) => sameDay(e.date, d)).toList();
            final t = totalOf(entries);
            return Panel(
              children: [
                Text(dateLabel(d), style: const TextStyle(fontWeight: FontWeight.bold)),
                if (entries.isEmpty)
                  const Text('Belum ada catatan makan.', style: TextStyle(color: NakesColors.muted))
                else ...[
                  Text('${t.kcal.round()} kkal • Protein ${fmtNum(t.protein)} g'),
                  Text('Karbohidrat ${fmtNum(t.carb)} g • Lemak ${fmtNum(t.fat)} g'),
                  Label('${entries.length} item tercatat'),
                ],
              ],
            );
          }(),
        ActionButton('Grafik pertumbuhan', () => openPage(context, GrowthPage(childId: childId, readOnly: true)), secondary: true),
        ActionButton('Rekomendasi gizi', () => openPage(context, RecommendationPage(childId: childId))),
      ],
    );
  }
}

/// Menu "Rekomendasi Gizi": pilih anak.
class RecommendationIndexPage extends ConsumerWidget {
  const RecommendationIndexPage({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rows = ref.watch(nakesRowsProvider);
    return NakesPage(
      title: 'Rekomendasi Gizi',
      subtitle: 'Pilih anak binaan',
      back: true,
      children: [
        for (final r in rows)
          () {
            final rec = ref.watch(latestRecommendationProvider(r.child.id));
            return Panel(
              onTap: () => openPage(context, RecommendationPage(childId: r.child.id)),
              children: [
                Text(r.child.name, style: GwText.titleS),
                StatusText(r.status),
                Label(rec == null ? 'Belum ada rekomendasi' : 'Terakhir ${dateLabel(rec.date)}'),
              ],
            );
          }(),
      ],
    );
  }
}

class RecommendationPage extends ConsumerStatefulWidget {
  const RecommendationPage({super.key, required this.childId});
  final String childId;
  @override
  ConsumerState<RecommendationPage> createState() => _RecommendationPageState();
}

class _RecommendationPageState extends ConsumerState<RecommendationPage> {
  final _text = TextEditingController();
  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _save() {
    final me = ref.read(currentUserProvider)!;
    try {
      ref.read(recommendationsProvider.notifier).add(actor: me, childId: widget.childId, body: _text.text);
      _text.clear();
      toast(context, 'Rekomendasi tersimpan dan terlihat oleh orang tua.');
    } catch (e) {
      toast(context, errorText(e), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final r = rowOf(ref, widget.childId);
    final users = {for (final u in ref.watch(usersProvider)) u.id: u.name};
    final history = ref.watch(recommendationsProvider).where((x) => x.childId == widget.childId).toList()
      ..sort((a, b) => b.date.compareTo(a.date));
    return NakesPage(
      title: 'Rekomendasi Gizi',
      subtitle: r?.child.name ?? '',
      back: true,
      children: [
        const Label('Catatan untuk orang tua'),
        TextField(
          controller: _text,
          maxLines: 5,
          decoration: const InputDecoration(hintText: 'Tulis rekomendasi setelah peninjauan'),
        ),
        ActionButton('Simpan rekomendasi', _save),
        if (r != null) ActionButton('Bahas lewat pesan', () => openChatWithParent(context, ref, r.child), secondary: true),
        if (history.isNotEmpty) const Label('Riwayat rekomendasi'),
        for (final h in history)
          Panel(children: [Text(h.body), Label('${dateLabel(h.date)} • ${users[h.doctorId] ?? 'Tenaga kesehatan'}')]),
      ],
    );
  }
}

/// Buka percakapan dengan orang tua anak (dibuat bila belum ada).
Future<void> openChatWithParent(BuildContext context, WidgetRef ref, Child child) async {
  final me = ref.read(currentUserProvider)!;
  try {
    final t = await ref.read(consultProvider.notifier).ensureThreadAsDoctor(doctor: me, parentId: child.parentId);
    if (context.mounted) openPage(context, NakesChatPage(threadId: t.id, childId: child.id));
  } catch (e) {
    if (context.mounted) toast(context, errorText(e), error: true);
  }
}
