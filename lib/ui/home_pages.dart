import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../core/zscore.dart';
import '../data/content.dart';
import '../models.dart';
import '../state/providers.dart';
import 'admin/admin_manage.dart';
import 'admin_pages.dart';
import 'common.dart';
import 'consult_pages.dart';
import 'education_pages.dart';
import 'growth_pages.dart';
import 'home/parent_home.dart';
import 'nakes/nakes_home.dart';
import 'quiz_pages.dart';
import 'settings/settings_page.dart';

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
        // v0.7: tenaga kesehatan memakai beranda desain Tenakes (NakesHome).
        Role.health => const [],
        Role.admin => const [
            _Tab('Verifikasi', Icons.verified_user_outlined, Icons.verified_user, AdminPage(embedded: true)),
            _Tab('Kelola', Icons.tune_outlined, Icons.tune, AdminManagePage()),
            _Tab('Profil', Icons.person_outline, Icons.person, ProfilePage()),
          ],
      };

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(currentUserProvider);
    if (user == null) return const SizedBox.shrink();
    // Tenaga kesehatan: beranda desain Tenakes (Dashboard / Konsultasi / Pesan / Menu).
    if (user.role == Role.health) return NakesHome(initialTab: widget.initialTab);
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

/// Pemberitahuan nakes (v0.9.3): sesi 24 jam ke depan dan orang tua yang menunggu balasan.
List<AppNotification> _nakesNotifications(Ref ref, AppUser me) {
  final now = DateTime.now();
  final names = {for (final u in ref.watch(usersProvider)) u.id: u.name};
  final kids = {for (final c in ref.watch(childrenProvider)) c.id: c.name};
  final soon = ref
      .watch(appointmentsProvider)
      .where((a) =>
          a.doctorId == me.id &&
          a.status == VisitStatus.terjadwal &&
          a.date.isAfter(now) &&
          a.date.difference(now) <= const Duration(hours: 24))
      .toList()
    ..sort((a, b) => a.date.compareTo(b.date));
  final waiting = ref
      .watch(consultProvider)
      .where((t) => t.doctorId == me.id && t.messages.isNotEmpty && t.messages.last.senderId == t.parentId);
  return [
    for (final a in soon)
      AppNotification(Icons.event_available, '${a.kind.label} ${kids[a.childId] ?? 'anak binaan'}',
          '${fmtDmy(a.date)} pukul ${fmtTime(a.date)} · ${a.location}', '/app?tab=1'),
    for (final t in waiting)
      AppNotification(Icons.mark_chat_unread_outlined, '${names[t.parentId] ?? 'Orang tua'} menunggu balasan', t.messages.last.text, '/consult/${t.id}'),
  ];
}

/// Pengingat jadwal kontrol dan jadwal timbang bulanan (ER-1.4, versi dalam aplikasi).
final notificationsProvider = Provider<List<AppNotification>>((ref) {
  final user = ref.watch(currentUserProvider);
  if (user != null && user.isVerifiedHealth) return _nakesNotifications(ref, user);
  if (user == null || user.role != Role.parent) return const [];
  final users = ref.watch(usersProvider);
  final kids = ref.watch(childrenProvider).where((c) => c.parentId == user.id);
  final now = DateTime.now();
  final list = <AppNotification>[
    for (final t in ref.watch(consultProvider))
      if (t.parentId == user.id && t.unreadFor(user.id) > 0)
        AppNotification(Icons.mark_chat_unread_outlined, 'Pesan baru dari ${users.where((u) => u.id == t.doctorId).firstOrNull?.name ?? 'tenaga kesehatan'}',
            t.messages.last.text, '/consult/${t.id}'),
  ];
  for (final c in kids) {
    final a = ref.watch(nextAppointmentProvider(c.id));
    if (a != null) {
      final doc = users.where((u) => u.id == a.doctorId).firstOrNull;
      list.add(AppNotification(Icons.event_available, 'Jadwal ${a.kind.label.toLowerCase()} ${c.name}',
          '${fmtDmy(a.date)} pukul ${fmtTime(a.date)} dengan ${doc?.name ?? 'dokter'}.', '/consult/${_threadOf(ref, user.id, a.doctorId) ?? ''}'));
    }
    final last = ref.watch(childMeasurementsProvider(c.id)).lastOrNull;
    // Peringatan dari pengukuran terakhir (stunting, gizi lebih, obesitas) tampil paling atas.
    if (last != null && c.ageDays <= maxAgeDays) {
      final r = last.result;
      if (r.stuntingRisk) {
        list.insert(0, AppNotification(Icons.warning_amber_rounded, 'Peringatan risiko stunting: ${c.name}',
            'Panjang badan di bawah standar usia (TB/U ${fmtZ(r.zHeightForAge)}). Segera konsultasikan dengan tenaga kesehatan.', '/child/${c.id}'));
      }
      if (r.overweightRisk) {
        list.insert(0, AppNotification(Icons.warning_amber_rounded, 'Peringatan ${r.obese ? 'obesitas' : 'gizi lebih'}: ${c.name}',
            'Berat badan berlebih untuk panjang badannya (BB/TB ${fmtZ(r.zWeightForHeight!)}). Konsultasikan pola makan dengan tenaga kesehatan.',
            '/child/${c.id}'));
      }
    }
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
                    CircleAvatar(backgroundColor: const Color(0xFFD5EBE6), child: Icon(n.icon, color: brandBlue)),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(n.title, style: const TextStyle(fontWeight: FontWeight.w700, color: textDark)),
                        const SizedBox(height: 2),
                        Text(n.text, maxLines: 3, overflow: TextOverflow.ellipsis, style: const TextStyle(color: textGray)),
                      ]),
                    ),
                  ]),
                ),
              const SizedBox(height: GwSpace.s2),
              if (ref.watch(currentUserProvider)?.role == Role.parent) OutlinedButton.icon(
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
  const AddChildPage({super.key, this.childId});

  /// Diisi = mengubah data anak yang sudah ada.
  final String? childId;
  @override
  ConsumerState<AddChildPage> createState() => _AddChildPageState();
}

class _AddChildPageState extends ConsumerState<AddChildPage> {
  final _name = TextEditingController();
  Sex? _sex;
  DateTime? _birth;
  late String _posyandu = ref.read(posyanduProvider).keys.first;
  Child? _old;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _old = ref.read(childrenProvider).where((c) => c.id == widget.childId).firstOrNull;
    if (_old case final c?) {
      _name.text = c.name;
      _sex = c.sex;
      _birth = c.birthDate;
      _posyandu = c.posyandu;
    }
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  /// Jalankan perubahan yang menunggu server; tombol nonaktif selama berjalan.
  Future<bool> _run(Future<void> Function() action) async {
    setState(() => _busy = true);
    try {
      await action();
      return true;
    } catch (e) {
      if (mounted) showError(context, e is ArgumentError || e is AccessDenied ? e : ArgumentError(describeBackendError(e)));
      return false;
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _update(Child old) async {
    final messenger = ScaffoldMessenger.of(context);
    final me = ref.read(currentUserProvider)!;
    final ok = await _run(() => ref
        .read(childrenProvider.notifier)
        .edit(me: me, childId: old.id, name: _name.text, sex: _sex!, birthDate: _birth!, posyandu: _posyandu));
    if (!ok || !mounted) return;
    messenger.showSnackBar(const SnackBar(content: Text('Data anak diperbarui.')));
    popOrGo(context);
  }

  Future<void> _delete(Child old) async {
    final messenger = ScaffoldMessenger.of(context);
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text('Hapus data ${old.name}?'),
        content: const Text('Riwayat pertumbuhan, catatan makan, jadwal, rekomendasi, dan catatan konsultasi anak ini ikut terhapus permanen.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Batal')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Hapus permanen')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final me = ref.read(currentUserProvider)!;
    final done = await _run(() => ref.read(childrenProvider.notifier).remove(me: me, childId: old.id));
    if (!done || !mounted) return;
    messenger.showSnackBar(SnackBar(content: Text('Data ${old.name} dihapus.')));
    context.go('/app');
  }

  void _save() {
    final user = ref.read(currentUserProvider)!;
    if (_name.text.trim().isEmpty) return showError(context, ArgumentError('Nama anak wajib diisi.'));
    if (_birth == null) return showError(context, ArgumentError('Pilih tanggal lahir anak.'));
    if (_sex == null) return showError(context, ArgumentError('Pilih jenis kelamin anak.'));
    final days = ageInDays(_birth!, DateTime.now());
    if (days > maxAgeDays && _birth != _old?.birthDate) {
      return showError(context, ArgumentError('Growell memantau baduta 0–24 bulan. Anak ini berusia ${fmtAge(days)}.'));
    }
    if (_old case final old?) {
      _update(old);
      return;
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
        hintStyle: const TextStyle(color: Color(0xFF8E9C96)),
        filled: true,
        fillColor: Colors.white,
        suffixIcon: suffix,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: Color(0xFFCDD3CC))),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: brandBlue, width: 2)),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
      );

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    Widget label(String t) =>
        Padding(padding: const EdgeInsets.only(top: 22, bottom: 10), child: Text(t, style: const TextStyle(color: Color(0xFF4A5A54), fontSize: 15)));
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
                side: BorderSide(color: sel ? brandBlue : const Color(0xFFCDD3CC)),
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
      appBar: AppBar(title: Text(_old == null ? 'Tambah Data Anak' : 'Ubah Data Anak')),
      body: ListView(padding: const EdgeInsets.fromLTRB(22, 4, 22, 32), children: [
        label('Nama Anak'),
        TextField(controller: _name, decoration: _dec('Isi nama anak')),
        label('Tanggal Lahir Anak'),
        TextField(
          readOnly: true,
          controller: TextEditingController(text: _birth == null ? '' : fmtDmy(_birth!)),
          decoration: _dec('dd/mm/yyyy', suffix: const Icon(Icons.calendar_today_outlined)),
          onTap: () async {
            final d = await showDatePicker(
              context: context,
              firstDate: DateTime(math.min(now.year - 3, _birth?.year ?? now.year)),
              lastDate: now,
              initialDate: _birth ?? now,
            );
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
          items: [
            for (final p in {...ref.watch(posyanduProvider).keys, _posyandu})
              DropdownMenuItem(value: p, child: Text('$p (${ref.watch(posyanduProvider)[p] ?? '-'})')),
          ],
          onChanged: (v) => setState(() => _posyandu = v!),
        ),
        const SizedBox(height: 8),
        const Text('Cakupan pemantauan: baduta usia 0–24 bulan.', style: TextStyle(fontSize: 12.5, color: textGray)),
        const SizedBox(height: 28),
        if (_old != null) ...[
          Text('Mengubah tanggal lahir atau jenis kelamin menghitung ulang status semua pengukuran.',
              style: GwText.caption.copyWith(color: GwColors.textMuted)),
          const SizedBox(height: GwSpace.s3),
        ],
        PrimaryButton(_old == null ? 'Simpan Anak' : 'Simpan Perubahan', onPressed: _busy ? null : _save),
        if (_old case final old?) ...[
          const SizedBox(height: GwSpace.s3),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: GwColors.kurangFg),
            onPressed: _busy ? null : () => _delete(old),
            child: const Text('Hapus data anak'),
          ),
        ],
      ]),
    );
  }
}

// ---------------------------------------------------------------- Profil
/// Tab Profil = halaman Pengaturan (v0.8).
class ProfilePage extends StatelessWidget {
  const ProfilePage({super.key});
  @override
  Widget build(BuildContext context) => const SettingsPage(embedded: true);
}
