import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/status.dart';
import '../core/zscore.dart';
import '../data/content.dart';
import '../data/seed.dart';
import '../models.dart';
import '../state/providers.dart';
import 'admin_pages.dart';
import 'common.dart';
import 'consult_pages.dart';
import 'education_pages.dart';
import 'growth_pages.dart';
import 'home/parent_home.dart';
import 'nakes_pages.dart';
import 'quiz_pages.dart';
import 'video_pages.dart';

class _Tab {
  const _Tab(this.label, this.icon, this.activeIcon, this.page);
  final String label;
  final IconData icon;
  final IconData activeIcon;
  final Widget page;
}

/// Navigasi bawah sesuai hak akses per peran. Orang tua memakai tombol "+" di tengah (desain Figma).
class HomeShell extends ConsumerStatefulWidget {
  const HomeShell({super.key, this.initialTab = 0});
  final int initialTab;
  @override
  ConsumerState<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends ConsumerState<HomeShell> {
  late int _index = widget.initialTab;

  @override
  void didUpdateWidget(covariant HomeShell old) {
    super.didUpdateWidget(old);
    // context.go('/app?tab=n') dari halaman lain berpindah ke tab yang diminta.
    if (old.initialTab != widget.initialTab) _index = widget.initialTab;
  }

  List<_Tab> _tabs(Role role) => switch (role) {
        Role.parent => const [
            _Tab('Beranda', Icons.home_outlined, Icons.home_rounded, ParentHome()),
            _Tab('Reels', Icons.play_circle_outline, Icons.play_circle, ReelsPage()),
            _Tab('Konsultasi', Icons.medical_services_outlined, Icons.medical_services, ConsultHome()),
            _Tab('Profil', Icons.person_outline, Icons.person, ProfilePage()),
          ],
        Role.teen => const [
            _Tab('Beranda', Icons.home_outlined, Icons.home_rounded, TeenHome()),
            _Tab('Reels', Icons.play_circle_outline, Icons.play_circle, ReelsPage()),
            _Tab('Kuis', Icons.sports_esports_outlined, Icons.sports_esports, QuizHome()),
            _Tab('Profil', Icons.person_outline, Icons.person, ProfilePage()),
          ],
        Role.health => const [
            _Tab('Dashboard', Icons.dashboard_outlined, Icons.dashboard, NakesDashboard()),
            _Tab('Konsultasi', Icons.chat_bubble_outline, Icons.chat_bubble, NakesInbox()),
            _Tab('Video', Icons.video_library_outlined, Icons.video_library, NakesVideosPage()),
            _Tab('Profil', Icons.person_outline, Icons.person, ProfilePage()),
          ],
        Role.admin => const [
            _Tab('Verifikasi', Icons.verified_user_outlined, Icons.verified_user, AdminPage(embedded: true)),
            _Tab('Profil', Icons.person_outline, Icons.person, ProfilePage()),
          ],
      };

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(currentUserProvider);
    if (user == null) return const SizedBox.shrink();
    final isParent = user.role == Role.parent;
    // Orang tua tanpa data anak melihat layar "Selamat Datang" terlebih dahulu.
    if (isParent && ref.watch(activeChildProvider) == null) return const WelcomePage();

    final tabs = _tabs(user.role);
    final i = _index.clamp(0, tabs.length - 1);
    return Scaffold(
      backgroundColor: GwColors.page,
      body: IndexedStack(index: i, children: [for (final t in tabs) t.page]),
      bottomNavigationBar: _BottomNav(
        tabs: tabs,
        index: i,
        onSelect: (k) => setState(() => _index = k),
        onRecord: isParent ? () => showActionSheet(context, ref) : null,
      ),
    );
  }
}

/// Navigasi bawah v2: indikator pil di belakang ikon aktif, tombol "Catat"
/// di tengah khusus orang tua.
class _BottomNav extends StatelessWidget {
  const _BottomNav({required this.tabs, required this.index, required this.onSelect, this.onRecord});

  final List<_Tab> tabs;
  final int index;
  final ValueChanged<int> onSelect;
  final VoidCallback? onRecord;

  Widget _item(int k) {
    final t = tabs[k];
    final sel = k == index;
    final c = sel ? GwColors.brand : GwColors.textMuted;
    return Expanded(
      child: Semantics(
        selected: sel,
        button: true,
        label: t.label,
        child: InkWell(
          onTap: () => onSelect(k),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            AnimatedContainer(
              duration: GwMotion.fast,
              width: 56,
              height: 32,
              decoration: BoxDecoration(color: sel ? GwColors.brandSoft : GwColors.surface, borderRadius: GwRadius.pill),
              child: Icon(sel ? t.activeIcon : t.icon, color: c, size: 24),
            ),
            const SizedBox(height: GwSpace.s1),
            ExcludeSemantics(
              child: Text(t.label, maxLines: 1, overflow: TextOverflow.ellipsis, style: GwText.caption.copyWith(color: c, fontWeight: sel ? FontWeight.w700 : FontWeight.w500)),
            ),
          ]),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final record = onRecord;
    final items = [for (var k = 0; k < tabs.length; k++) _item(k)];
    if (record != null) {
      items.insert(
        items.length ~/ 2,
        Expanded(
          child: Tooltip(
            message: 'Catat manual',
            child: InkWell(
              onTap: record,
              child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: const BoxDecoration(color: GwColors.brand, shape: BoxShape.circle),
                  child: const Icon(Icons.add_rounded, color: GwColors.onBrand, size: 26),
                ),
                const SizedBox(height: 2),
                Text('Catat', style: GwText.caption.copyWith(color: GwColors.brand, fontWeight: FontWeight.w700)),
              ]),
            ),
          ),
        ),
      );
    }
    return DecoratedBox(
      decoration: const BoxDecoration(color: GwColors.surface, border: Border(top: BorderSide(color: GwColors.border))),
      child: SafeArea(top: false, child: SizedBox(height: 72, child: Row(children: items))),
    );
  }
}

/// Lembar "Catat" dari tombol tengah: isi makanan anak atau hasil timbang & ukur.
void showActionSheet(BuildContext context, WidgetRef ref) {
  final child = ref.read(activeChildProvider);
  if (child == null) return;
  Widget option(BuildContext c, IconData icon, Color fg, Color bg, String title, String sub, VoidCallback onTap) => Padding(
        padding: const EdgeInsets.only(bottom: GwSpace.s3),
        child: LeafCard(
          small: true,
          padding: const EdgeInsets.symmetric(horizontal: GwSpace.s4, vertical: GwSpace.s3 + 2),
          onTap: () {
            Navigator.pop(c);
            onTap();
          },
          child: Row(children: [
            IconCircle(icon, background: bg, foreground: fg, bordered: false, size: 44),
            const SizedBox(width: GwSpace.s3),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: GwText.label.copyWith(color: GwColors.textPrimary)),
                const SizedBox(height: 2),
                Text(sub, style: GwText.caption.copyWith(color: GwColors.textMuted)),
              ]),
            ),
            const Icon(Icons.chevron_right_rounded, color: GwColors.textMuted),
          ]),
        ),
      );
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (c) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(GwSpace.screen, 0, GwSpace.screen, GwSpace.s3),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Catat untuk ${child.name}', style: GwText.titleM.copyWith(color: GwColors.textPrimary)),
          const SizedBox(height: 2),
          Text('Pilih yang ingin dicatat hari ini', style: GwText.bodyM.copyWith(color: GwColors.textMuted)),
          const SizedBox(height: GwSpace.s4),
          option(c, Icons.straighten_rounded, GwColors.ukurFg, GwColors.ukurBg, 'Tinggi & Berat Badan',
              'Hasil timbang & ukur, langsung terbaca di Pita Tumbuh', () => showMeasurementDialog(context, child)),
          option(c, Icons.restaurant_rounded, GwColors.giziFg, GwColors.giziBg, 'Makanan Anak',
              'Pilih menu & porsi yang dimakan ${child.name}', () => context.push('/child/${child.id}/food/manual')),
        ]),
      ),
    ),
  );
}

// ---------------------------------------------------------------- Selamat datang (belum ada anak)
class WelcomePage extends ConsumerWidget {
  const WelcomePage({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      backgroundColor: GwColors.page,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(GwSpace.screen),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              LeafCard(
                padding: const EdgeInsets.fromLTRB(GwSpace.s6, GwSpace.s8, GwSpace.s6, GwSpace.s6),
                child: Column(children: [
                  const AppLogo(height: 150),
                  const SizedBox(height: GwSpace.s5),
                  Text('Selamat Datang!', style: GwText.display.copyWith(color: GwColors.textPrimary)),
                  const SizedBox(height: GwSpace.s3),
                  Text(
                    'Untuk mulai menggunakan aplikasi, silakan tambahkan data anak Anda terlebih dahulu.',
                    textAlign: TextAlign.center,
                    style: GwText.bodyL.copyWith(color: GwColors.textSecondary),
                  ),
                  const SizedBox(height: GwSpace.s6),
                  PrimaryButton('Tambah Data Anak', onPressed: () => context.push('/child/new')),
                ]),
              ),
              const SizedBox(height: GwSpace.s4),
              TextButton(onPressed: () => ref.read(sessionProvider.notifier).logout(), child: const Text('Keluar')),
            ]),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------- Notifikasi (pengingat)
class AppNotification {
  const AppNotification(this.icon, this.title, this.text, this.route);
  final IconData icon;
  final String title;
  final String text;
  final String? route;
}

/// Pengingat jadwal kontrol dan jadwal timbang bulanan (ER-1.4, versi dalam aplikasi).
final notificationsProvider = Provider<List<AppNotification>>((ref) {
  final user = ref.watch(currentUserProvider);
  if (user == null || user.role != Role.parent) return const [];
  final users = ref.watch(usersProvider);
  final kids = ref.watch(childrenProvider).where((c) => c.parentId == user.id);
  final now = DateTime.now();
  final list = <AppNotification>[];
  for (final c in kids) {
    final a = ref.watch(nextAppointmentProvider(c.id));
    if (a != null) {
      final doc = users.where((u) => u.id == a.doctorId).firstOrNull;
      list.add(AppNotification(Icons.event_available, 'Jadwal kontrol ${c.name}',
          '${fmtDmy(a.date)} pukul ${fmtTime(a.date)} dengan ${doc?.name ?? 'dokter'}.', '/consult/${_threadOf(ref, user.id, a.doctorId) ?? ''}'));
    }
    final last = ref.watch(childMeasurementsProvider(c.id)).lastOrNull;
    if (c.ageDays <= maxAgeDays && (last == null || now.difference(last.date).inDays >= 30)) {
      list.add(AppNotification(Icons.monitor_weight_outlined, 'Waktunya menimbang ${c.name}',
          last == null ? 'Belum ada data pertumbuhan. Timbang & ukur di posyandu.' : 'Pengukuran terakhir ${fmtDate(last.date)}. Timbang & ukur bulan ini di ${c.posyandu}.',
          '/child/${c.id}/measure'));
    }
  }
  return list;
});

String? _threadOf(Ref ref, String parentId, String doctorId) =>
    ref.watch(consultProvider).where((t) => t.parentId == parentId && t.doctorId == doctorId).firstOrNull?.id;

class NotificationsPage extends ConsumerWidget {
  const NotificationsPage({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final list = ref.watch(notificationsProvider);
    return Scaffold(
      backgroundColor: pageBg,
      appBar: AppBar(title: const Text('Notifikasi')),
      body: list.isEmpty
          ? const EmptyState(icon: Icons.notifications_none, text: 'Belum ada pengingat.')
          : ListView(padding: const EdgeInsets.all(16), children: [
              for (final n in list)
                GwCard(
                  onTap: n.route == null || n.route!.endsWith('/') ? null : () => context.push(n.route!),
                  child: Row(children: [
                    CircleAvatar(backgroundColor: const Color(0xFFDBEAFE), child: Icon(n.icon, color: brandBlue)),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(n.title, style: const TextStyle(fontWeight: FontWeight.w700, color: textDark)),
                        const SizedBox(height: 2),
                        Text(n.text, style: const TextStyle(color: textGray)),
                      ]),
                    ),
                  ]),
                ),
              const SizedBox(height: GwSpace.s2),
              OutlinedButton.icon(
                onPressed: () => context.push('/reminders'),
                icon: const Icon(Icons.alarm_add_rounded),
                label: const Text('Atur pengingat jadwal'),
              ),
            ]),
    );
  }
}

// ---------------------------------------------------------------- Beranda remaja
class TeenHome extends ConsumerWidget {
  const TeenHome({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider)!;
    final lb = ref.watch(leaderboardProvider);
    final rank = (lb.entries.toList()..sort((a, b) => b.value.compareTo(a.value))).indexWhere((e) => e.key == user.name);
    return ListView(padding: EdgeInsets.zero, children: [
      Container(
        decoration: const BoxDecoration(gradient: headerGradient, borderRadius: BorderRadius.vertical(bottom: Radius.circular(32))),
        padding: const EdgeInsets.fromLTRB(22, 26, 22, 28),
        child: Row(children: [
          const CircleAvatar(radius: 32, backgroundColor: Colors.white, child: Icon(Icons.school_rounded, color: brandBlue, size: 34)),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Halo, ${user.name.split(' ').first} 👋', style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w700)),
              const Text('Remaja • Edukasi & Kuis', style: TextStyle(color: Colors.white, fontSize: 15)),
            ]),
          ),
        ]),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const TipsBox(
            title: 'Tahukah kamu?',
            items: ['Gizi remaja putri hari ini ikut menentukan kesehatan bayinya kelak. Mencegah stunting bisa dimulai sejak remaja.'],
          ),
          const SizedBox(height: 10),
          GwCard(
            child: Row(children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(color: const Color(0xFFFEF3C7), borderRadius: BorderRadius.circular(14)),
                child: const Icon(Icons.emoji_events, color: Color(0xFFD97706), size: 28),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  const Text('Kuis kesehatan multiplayer', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                  Text(rank >= 0 ? 'Peringkat mingguanmu: #${rank + 1}' : 'Main kuis bareng teman dan kumpulkan poin',
                      style: const TextStyle(color: textGray)),
                ]),
              ),
              FilledButton(onPressed: () => context.push('/quiz/create'), child: const Text('Main')),
            ]),
          ),
          const SectionTitle('Artikel untuk remaja'),
          for (final a in articles.where((a) => a.audience.contains(Role.teen))) ArticleTile(article: a),
        ]),
      ),
    ]);
  }
}

// ---------------------------------------------------------------- Tambah data anak
class AddChildPage extends ConsumerStatefulWidget {
  const AddChildPage({super.key});
  @override
  ConsumerState<AddChildPage> createState() => _AddChildPageState();
}

class _AddChildPageState extends ConsumerState<AddChildPage> {
  final _name = TextEditingController();
  Sex? _sex;
  DateTime? _birth;
  String _posyandu = posyanduList.first;

  void _save() {
    final user = ref.read(currentUserProvider)!;
    if (_name.text.trim().isEmpty) return showError(context, ArgumentError('Nama anak wajib diisi.'));
    if (_birth == null) return showError(context, ArgumentError('Pilih tanggal lahir anak.'));
    if (_sex == null) return showError(context, ArgumentError('Pilih jenis kelamin anak.'));
    final days = ageInDays(_birth!, DateTime.now());
    if (days > maxAgeDays) {
      return showError(context, ArgumentError('GroWell memantau baduta 0–24 bulan. Anak ini berusia ${fmtAge(days)}.'));
    }
    final c = ref.read(childrenProvider.notifier).add(parentId: user.id, name: _name.text, sex: _sex!, birthDate: _birth!, posyandu: _posyandu);
    ref.read(selectedChildProvider.notifier).select(c.id);
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/app');
    }
  }

  InputDecoration _dec(String hint, {Widget? suffix}) => InputDecoration(
        hintText: hint,
        hintStyle: const TextStyle(color: Color(0xFF9CA3AF)),
        filled: true,
        fillColor: Colors.white,
        suffixIcon: suffix,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: Color(0xFFD1D5DB))),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: brandBlue, width: 2)),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
      );

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    Widget label(String t) =>
        Padding(padding: const EdgeInsets.only(top: 22, bottom: 10), child: Text(t, style: const TextStyle(color: Color(0xFF374151), fontSize: 15)));
    Widget sexBtn(Sex s, String t) {
      final sel = _sex == s;
      return Expanded(
        child: SizedBox(
          height: 52,
          child: TextButton(
            style: TextButton.styleFrom(
              backgroundColor: sel ? brandBlue : Colors.white,
              foregroundColor: sel ? Colors.white : textDark,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: BorderSide(color: sel ? brandBlue : const Color(0xFFD1D5DB)),
              ),
              textStyle: const TextStyle(fontSize: 16),
            ),
            onPressed: () => setState(() => _sex = s),
            child: Text(t),
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: pageBg,
      appBar: AppBar(title: const Text('Tambah Data Anak')),
      body: ListView(padding: const EdgeInsets.fromLTRB(22, 4, 22, 32), children: [
        label('Nama Anak'),
        TextField(controller: _name, decoration: _dec('Isi nama anak')),
        label('Tanggal Lahir Anak'),
        TextField(
          readOnly: true,
          controller: TextEditingController(text: _birth == null ? '' : fmtDmy(_birth!)),
          decoration: _dec('dd/mm/yyyy', suffix: const Icon(Icons.calendar_today_outlined)),
          onTap: () async {
            final d = await showDatePicker(context: context, firstDate: DateTime(now.year - 3), lastDate: now, initialDate: _birth ?? now);
            if (d != null) setState(() => _birth = d);
          },
        ),
        label('Jenis Kelamin'),
        Row(children: [sexBtn(Sex.female, 'Perempuan'), const SizedBox(width: 12), sexBtn(Sex.male, 'Laki-laki')]),
        label('Posyandu'),
        DropdownButtonFormField<String>(
          isExpanded: true,
          initialValue: _posyandu,
          decoration: _dec(''),
          items: [for (final p in posyanduList) DropdownMenuItem(value: p, child: Text('$p (${regionOfPosyandu[p]})'))],
          onChanged: (v) => setState(() => _posyandu = v!),
        ),
        const SizedBox(height: 8),
        const Text('Cakupan pemantauan: baduta usia 0–24 bulan.', style: TextStyle(fontSize: 12.5, color: textGray)),
        const SizedBox(height: 28),
        PrimaryButton('Simpan Anak', onPressed: _save),
      ]),
    );
  }
}

// ---------------------------------------------------------------- Profil
class ProfilePage extends ConsumerWidget {
  const ProfilePage({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final u = ref.watch(currentUserProvider)!;
    final badges = ref.watch(badgesProvider)[u.id] ?? const <String>{};
    final kids = ref.watch(childrenProvider).where((c) => c.parentId == u.id).toList();
    return ListView(padding: EdgeInsets.zero, children: [
      Container(
        decoration: const BoxDecoration(gradient: headerGradient, borderRadius: BorderRadius.vertical(bottom: Radius.circular(32))),
        padding: const EdgeInsets.fromLTRB(20, 30, 20, 30),
        child: Column(children: [
          CircleAvatar(
            radius: 40,
            backgroundColor: Colors.white,
            child: Text(u.name.characters.first, style: const TextStyle(fontSize: 34, color: brandBlue, fontWeight: FontWeight.w700)),
          ),
          const SizedBox(height: 12),
          Text(u.name, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 21, fontWeight: FontWeight.w700)),
          Text('${u.role.label} • ${u.email}', style: const TextStyle(color: Colors.white70)),
        ]),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (u.role == Role.health)
            GwCard(
              child: ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(u.verified ? Icons.verified : Icons.hourglass_top, color: u.verified ? brandBlue : Colors.orange),
                title: Text(u.title ?? 'Tenaga kesehatan'),
                subtitle: Text('STR ${u.strNumber ?? '-'} • ${u.verified ? 'terverifikasi' : 'menunggu verifikasi'}'),
              ),
            ),
          if (u.role == Role.parent) ...[
            SectionTitle('Data Anak',
                trailing: TextButton.icon(onPressed: () => context.push('/child/new'), icon: const Icon(Icons.add), label: const Text('Tambah'))),
            for (final c in kids) _KidTile(child: c),
          ],
          if (badges.isNotEmpty) ...[
            const SectionTitle('Lencana'),
            Wrap(spacing: 8, children: [for (final b in badges) Chip(avatar: const Icon(Icons.military_tech, size: 18), label: Text(b))]),
          ],
          const SectionTitle('Tentang prototype'),
          const GwCard(
            child: Text(
              'GroWell v0.4 – tampilan mengikuti desain Figma. Data tersimpan di Supabase bila tersambung; tanpa Supabase '
              'data contoh disimpan di memori dan kembali semula saat halaman dimuat ulang. Z-score memakai tabel resmi WHO Child Growth Standards (dasar Permenkes 2/2020). '
              'Fitur foto AI, panggilan suara/video, dan asisten gizi masih simulasi. $draftNotice Nama pengguna dan anak fiktif.',
              style: TextStyle(height: 1.4),
            ),
          ),
          const SizedBox(height: 16),
          SecondaryButton('Keluar', icon: Icons.logout, outlined: true, onPressed: () async {
            final ok = await showDialog<bool>(
              context: context,
              builder: (c) => AlertDialog(
                title: const Text('Anda yakin ingin keluar?'),
                actions: [
                  TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Tidak')),
                  FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Ya')),
                ],
              ),
            );
            if (ok == true) ref.read(sessionProvider.notifier).logout();
          }),
        ]),
      ),
    ]);
  }
}

class _KidTile extends ConsumerWidget {
  const _KidTile({required this.child});
  final Child child;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final last = ref.watch(childMeasurementsProvider(child.id)).lastOrNull;
    return GwCard(
      onTap: () => context.push('/child/${child.id}'),
      child: Row(children: [
        CircleAvatar(
          backgroundColor: const Color(0xFFDBEAFE),
          child: Icon(child.sex == Sex.female ? Icons.face_3 : Icons.face, color: brandBlue),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(child.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
            Text('${fmtAge(child.ageDays)} • ${child.posyandu}', style: const TextStyle(color: textGray, fontSize: 13)),
          ]),
        ),
        if (last != null && child.ageDays <= maxAgeDays) StatusPill(statusOf(last.result).status),
      ]),
    );
  }
}
