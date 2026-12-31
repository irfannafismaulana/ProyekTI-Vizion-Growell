import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../state/providers.dart';
import '../home_pages.dart' show notificationsProvider;
import '../settings/settings_page.dart';
import '../theme/theme.dart';
import '../video_pages.dart' show NakesVideosPage;
import '../widgets/widgets.dart' show IconCircle;
import 'nakes_children.dart';
import 'nakes_comm.dart';
import 'nakes_data.dart';
import 'nakes_export.dart';
import 'nakes_ui.dart';
import 'nakes_visits.dart';

/// Beranda tenaga kesehatan (desain Tenakes): Dashboard / Konsultasi / Pesan / Menu.
class NakesHome extends ConsumerStatefulWidget {
  const NakesHome({super.key, this.initialTab = 0});
  final int initialTab;
  @override
  ConsumerState<NakesHome> createState() => _NakesHomeState();
}

class _NakesHomeState extends ConsumerState<NakesHome> {
  late int _tab = widget.initialTab.clamp(0, 3);
  static const _titles = ['Pemantauan Stunting', 'Konsultasi Online', 'Pesan', 'Menu Dokter'];
  static const _labels = ['Dashboard', 'Konsultasi', 'Pesan', 'Menu'];
  static const _icons = [Icons.dashboard_outlined, Icons.video_call_outlined, Icons.chat_bubble_outline, Icons.menu];

  @override
  void didUpdateWidget(covariant NakesHome old) {
    super.didUpdateWidget(old);
    if (old.initialTab != widget.initialTab) _tab = widget.initialTab.clamp(0, 3);
  }

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(currentUserProvider)!;
    final waiting = ref
        .watch(consultProvider)
        .where((t) => t.doctorId == me.id && t.messages.isNotEmpty && t.messages.last.senderId == t.parentId)
        .length;
    final notifications = ref.watch(notificationsProvider).length;
    return NakesPage(
      title: _titles[_tab],
      onProfileTap: () => context.push('/settings'),
      action: Badge(
        isLabelVisible: notifications > 0,
        label: Text('$notifications'),
        backgroundColor: GwColors.danger,
        child: IconCircle(Icons.notifications_none_rounded, tooltip: 'Notifikasi', onTap: () => context.push('/notifications')),
      ),
      bottom: SafeArea(
        top: false,
        child: Container(
          decoration: const BoxDecoration(
            color: GwColors.surface,
            border: Border(top: BorderSide(color: NakesColors.border)),
          ),
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              for (var i = 0; i < 4; i++)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 2),
                    child: TextButton(
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        backgroundColor: _tab == i ? NakesColors.brandSoft : GwColors.surface,
                        foregroundColor: _tab == i ? NakesColors.brand : NakesColors.muted,
                        shape: RoundedRectangleBorder(borderRadius: GwRadius.rMd),
                      ),
                      onPressed: () => setState(() => _tab = i),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Badge(isLabelVisible: i == 2 && waiting > 0, label: Text('$waiting'), child: Icon(_icons[i], size: 20)),
                          const SizedBox(height: 2),
                          Text(
                            _labels[i],
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GwText.caption.copyWith(fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
      children: switch (_tab) {
        0 => [const _Dashboard()],
        1 => [const VisitList()],
        2 => [const NakesInbox()],
        _ => [const _Menu()],
      },
    );
  }
}

class _Dashboard extends ConsumerWidget {
  const _Dashboard();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rows = ref.watch(nakesRowsProvider);
    final p = ref.watch(nakesPosyanduProvider);
    int count(String s) => rows.where((r) => r.status == s).length;
    final stats = [
      ('Total anak', rows.length, NakesColors.brand),
      ('Indikasi stunting', count('Indikasi stunting'), nakesStatusColor('Indikasi stunting')),
      ('Indikasi gizi lebih', count('Indikasi gizi lebih'), nakesStatusColor('Indikasi gizi lebih')),
      ('Perlu perhatian', count('Perlu perhatian'), nakesStatusColor('Perlu perhatian')),
      ('Sesuai acuan', count('Sesuai acuan'), nakesStatusColor('Sesuai acuan')),
      ('Belum diukur', count('Belum diukur'), nakesStatusColor('Belum diukur')),
    ];
    Widget stat((String, int, Color) s) => Expanded(
      child: Panel(
        children: [
          Label(s.$1),
          Text('${s.$2}', style: GwText.titleL.copyWith(color: s.$3)),
        ],
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: spaced([
        const Label('Rekap pertumbuhan baduta • STR terverifikasi'),
        for (var row = 0; row < 3; row++)
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [stat(stats[row * 2]), const SizedBox(width: 10), stat(stats[row * 2 + 1])],
            ),
          ),
        ActionButton('Wilayah / ${p ?? 'Semua posyandu'}', () => openPage(context, const FilterPage()), secondary: true),
        ActionButton('Cari nama anak atau orang tua', () => openPage(context, const ChildrenPage()), secondary: true),
        if (rows.isNotEmpty) ...[const Label('Prioritas pemantauan'), ChildTile(row: rows.first)],
        ActionButton('Lihat semua anak binaan', () => openPage(context, const ChildrenPage())),
        ActionButton('Ekspor rekap CSV / PDF', () => openPage(context, const ExportPage()), secondary: true),
        Text(
          'Status dihitung dari z-score WHO (Permenkes 2/2020) • indikator perlu ditinjau tenaga kesehatan.',
          style: GwText.caption.copyWith(color: NakesColors.muted),
        ),
      ]),
    );
  }
}

class _Menu extends ConsumerWidget {
  const _Menu();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    Future<void> logout() async {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Keluar dari akun?'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Batal')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Keluar')),
          ],
        ),
      );
      if (ok == true) await ref.read(sessionProvider.notifier).logout();
    }

    final items = <(String, IconData, Widget)>[
      ('Data Baduta', Icons.child_care, const ChildrenPage()),
      ('Rekomendasi Gizi', Icons.restaurant_menu, const RecommendationIndexPage()),
      ('Jadwal Kontrol', Icons.event_available, const ControlPage()),
      ('Video Edukasi', Icons.video_library_outlined, const _VideoPage()),
      ('Antrian Panggilan', Icons.call_outlined, const QueuePage()),
      ('Ekspor Rekap', Icons.download_outlined, const ExportPage()),
      ('Pengaturan', Icons.settings_outlined, const SettingsPage()),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: spaced([
        for (final (label, icon, page) in items)
          FilledButton.tonalIcon(
            style: FilledButton.styleFrom(
              backgroundColor: NakesColors.brandSoft,
              foregroundColor: NakesColors.brand,
              minimumSize: const Size(double.infinity, 52),
              alignment: Alignment.centerLeft,
              padding: const EdgeInsets.symmetric(horizontal: 18),
              shape: RoundedRectangleBorder(borderRadius: GwRadius.rMd),
            ),
            onPressed: () => openPage(context, page),
            icon: Icon(icon),
            label: Text(label),
          ),
        ActionButton('Keluar', logout, danger: true),
      ]),
    );
  }
}

/// Video edukasi nakes (unggah ke Reels orang tua/remaja) dalam bingkai halaman.
class _VideoPage extends StatelessWidget {
  const _VideoPage();
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Video Edukasi')),
    body: const NakesVideosPage(),
  );
}

class FilterPage extends ConsumerStatefulWidget {
  const FilterPage({super.key});
  @override
  ConsumerState<FilterPage> createState() => _FilterPageState();
}

class _FilterPageState extends ConsumerState<FilterPage> {
  late String _selected = ref.read(nakesPosyanduProvider) ?? 'Semua';
  @override
  Widget build(BuildContext context) {
    final children = ref.watch(childrenProvider);
    final regions = ref.watch(posyanduProvider);
    final options = {...regions.keys, for (final c in children) c.posyandu}.toList()..sort();
    return NakesPage(
      title: 'Filter pemantauan',
      subtitle: 'Ringkasan',
      back: true,
      children: [
        const Label('Posyandu'),
        DropdownButtonFormField<String>(
          initialValue: _selected,
          isExpanded: true,
          items: [
            const DropdownMenuItem(value: 'Semua', child: Text('Semua posyandu')),
            for (final p in options)
              DropdownMenuItem(value: p, child: Text('$p${regions[p] == null ? '' : ' (${regions[p]})'}')),
          ],
          onChanged: (v) => setState(() => _selected = v!),
        ),
        ActionButton('Terapkan filter', () {
          ref.read(nakesPosyanduProvider.notifier).set(_selected == 'Semua' ? null : _selected);
          Navigator.pop(context);
        }),
        ActionButton('Batal', () => Navigator.pop(context), secondary: true),
      ],
    );
  }
}
