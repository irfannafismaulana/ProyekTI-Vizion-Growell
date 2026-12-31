import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../config.dart';
import '../../core/status.dart';
import '../../core/zscore.dart';
import '../../models.dart';
import '../../state/providers.dart';
import '../common.dart';

/// Pengaturan akun (v0.8): foto & data diri, foto & data anak, kata sandi,
/// pengingat, lencana, tentang aplikasi, keluar. Dipakai sebagai tab Profil
/// ([embedded] = true) dan sebagai halaman `/settings`.
class SettingsPage extends ConsumerWidget {
  const SettingsPage({super.key, this.embedded = false});
  final bool embedded;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final u = ref.watch(currentUserProvider);
    if (u == null) return const SizedBox.shrink();
    final kids = ref.watch(childrenProvider).where((c) => c.parentId == u.id).toList();
    final badges = ref.watch(badgesProvider)[u.id] ?? const <String>{};

    final body = ListView(
      padding: EdgeInsets.fromLTRB(GwSpace.screen, embedded ? GwSpace.s3 : GwSpace.s2, GwSpace.screen, GwSpace.navClearance),
      children: [
        if (embedded) ...[
          Text('Pengaturan', style: GwText.titleL.copyWith(color: GwColors.textPrimary)),
          const SizedBox(height: GwSpace.s4),
        ],
        _ProfileCard(user: u),
        if (u.role == Role.health) ...[
          const SizedBox(height: GwSpace.s3),
          _StrCard(user: u),
        ],
        if (u.role == Role.parent) ...[
          const SizedBox(height: GwSpace.s6),
          SectionHeader('Data anak', trailing: '+ Tambah', onTrailingTap: () => context.push('/child/new')),
          if (kids.isEmpty)
            Text('Belum ada data anak.', style: GwText.bodyM.copyWith(color: GwColors.textMuted))
          else
            _Group(children: [for (final c in kids) _ChildRow(child: c)]),
        ],
        const SizedBox(height: GwSpace.s6),
        const SectionHeader('Akun'),
        _Group(children: [
          _Row(icon: Icons.person_outline_rounded, title: 'Data diri', onTap: () => _editProfile(context, ref, u)),
          _Row(icon: Icons.lock_outline_rounded, title: 'Ganti kata sandi', onTap: () => _changePassword(context, ref, u)),
        ]),
        if (u.role == Role.parent) ...[
          const SizedBox(height: GwSpace.s6),
          const SectionHeader('Notifikasi'),
          _Group(children: [
            _Row(
              icon: Icons.alarm_rounded,
              title: 'Pengingat jadwal',
              subtitle: 'Posyandu, imunisasi, vitamin, kontrol dokter',
              onTap: () => context.push('/reminders'),
            ),
          ]),
        ],
        if (badges.isNotEmpty) ...[
          const SizedBox(height: GwSpace.s6),
          const SectionHeader('Lencana'),
          Wrap(spacing: GwSpace.s2, runSpacing: GwSpace.s2, children: [
            for (final b in badges) Chip(avatar: const Icon(Icons.military_tech_rounded, size: 18, color: GwColors.brand), label: Text(b)),
          ]),
        ],
        const SizedBox(height: GwSpace.s6),
        const SectionHeader('Lainnya'),
        _Group(children: [
          _Row(
            icon: Icons.shield_outlined,
            title: 'Kebijakan Privasi',
            subtitle: u.consentAt == null ? null : 'Disetujui ${fmtDate(u.consentAt!)}',
            onTap: () => context.push('/privacy'),
          ),
          _Row(icon: Icons.description_outlined, title: 'Syarat Penggunaan', onTap: () => context.push('/terms')),
          _Row(icon: Icons.info_outline_rounded, title: 'Tentang Growell', onTap: () => _showAbout(context)),
        ]),
        const SizedBox(height: GwSpace.s6),
        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(foregroundColor: GwColors.kurangFg, side: const BorderSide(color: GwColors.border)),
          onPressed: () => _logout(context, ref),
          icon: const Icon(Icons.logout_rounded),
          label: const Text('Keluar'),
        ),
        if (u.role != Role.admin) ...[
          const SizedBox(height: GwSpace.s2),
          TextButton.icon(
            style: TextButton.styleFrom(foregroundColor: GwColors.kurangFg),
            onPressed: () => _deleteAccount(context, ref, u),
            icon: const Icon(Icons.delete_forever_outlined),
            label: const Text('Hapus akun'),
          ),
        ],
        const SizedBox(height: GwSpace.s3),
        Text('Growell versi $appVersion', textAlign: TextAlign.center, style: GwText.caption.copyWith(color: GwColors.textMuted)),
      ],
    );

    if (embedded) return SafeArea(bottom: false, child: body);
    return Scaffold(appBar: AppBar(title: const Text('Pengaturan')), body: body);
  }
}

class _ProfileCard extends ConsumerWidget {
  const _ProfileCard({required this.user});
  final AppUser user;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return LeafCard(
      padding: const EdgeInsets.all(GwSpace.s4),
      child: Row(children: [
        UserAvatar(user: user, size: 72, editBadge: true, tooltip: 'Ganti foto profil', onTap: () => changeMyPhoto(context, ref)),
        const SizedBox(width: GwSpace.s4),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(user.name, style: GwText.titleM.copyWith(color: GwColors.textPrimary)),
            Text(user.email, maxLines: 1, overflow: TextOverflow.ellipsis, style: GwText.caption.copyWith(color: GwColors.textMuted)),
            if (user.role == Role.health && user.workplace != null)
              Text(user.workplace!, maxLines: 1, overflow: TextOverflow.ellipsis, style: GwText.caption.copyWith(color: GwColors.textMuted)),
            const SizedBox(height: GwSpace.s2),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: GwSpace.s2, vertical: 2),
              decoration: const BoxDecoration(color: GwColors.brandSoft, borderRadius: GwRadius.pill),
              child: Text(user.role.label, maxLines: 1, overflow: TextOverflow.ellipsis, style: GwText.caption.copyWith(color: GwColors.brandStrong)),
            ),
          ]),
        ),
        TextButton(onPressed: () => _editProfile(context, ref, user), child: const Text('Ubah')),
      ]),
    );
  }
}

class _StrCard extends StatelessWidget {
  const _StrCard({required this.user});
  final AppUser user;
  @override
  Widget build(BuildContext context) => LeafCard(
        small: true,
        padding: const EdgeInsets.all(GwSpace.s4),
        child: Row(children: [
          Icon(user.verified ? Icons.verified_rounded : Icons.hourglass_top_rounded,
              color: user.verified ? GwColors.brand : GwColors.waspadaFg),
          const SizedBox(width: GwSpace.s3),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(user.title ?? user.specialty ?? 'Tenaga kesehatan', style: GwText.label.copyWith(color: GwColors.textPrimary)),
              Text('STR ${user.strNumber ?? '-'} · ${user.verified ? 'terverifikasi' : 'menunggu verifikasi'}',
                  style: GwText.caption.copyWith(color: GwColors.textMuted)),
            ]),
          ),
        ]),
      );
}

class _ChildRow extends ConsumerWidget {
  const _ChildRow({required this.child});
  final Child child;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final last = ref.watch(childMeasurementsProvider(child.id)).lastOrNull;
    return InkWell(
      onTap: () => context.push('/child/${child.id}'),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: GwSpace.s4, vertical: GwSpace.s3),
        child: Row(children: [
          ChildAvatar(
            child: child,
            size: 48,
            editBadge: true,
            tooltip: 'Ganti foto ${child.name}',
            onTap: () => changeChildPhoto(context, ref, child),
          ),
          const SizedBox(width: GwSpace.s3),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(child.name, style: GwText.label.copyWith(color: GwColors.textPrimary)),
              Text('${child.sex == Sex.female ? 'Perempuan' : 'Laki-laki'} · ${fmtAge(child.ageDays)} · ${child.posyandu}',
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: GwText.caption.copyWith(color: GwColors.textMuted)),
            ]),
          ),
          if (last != null && child.ageDays <= maxAgeDays) StatusPill(statusOf(last.result).status),
          const Icon(Icons.chevron_right_rounded, color: GwColors.textMuted),
        ]),
      ),
    );
  }
}

/// Kartu berisi baris-baris bergaris pemisah.
class _Group extends StatelessWidget {
  const _Group({required this.children});
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => LeafCard(
        padding: EdgeInsets.zero,
        clip: true,
        child: Column(children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) const Divider(height: 1, indent: GwSpace.s4, endIndent: GwSpace.s4),
            children[i],
          ],
        ]),
      );
}

class _Row extends StatelessWidget {
  const _Row({required this.icon, required this.title, required this.onTap, this.subtitle});
  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: GwSpace.s4, vertical: GwSpace.s3),
          child: Row(children: [
            IconCircle(icon, size: 40, background: GwColors.brandSoft, foreground: GwColors.brand, bordered: false),
            const SizedBox(width: GwSpace.s3),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: GwText.label.copyWith(color: GwColors.textPrimary)),
                if (subtitle != null) Text(subtitle!, style: GwText.caption.copyWith(color: GwColors.textMuted)),
              ]),
            ),
            const Icon(Icons.chevron_right_rounded, color: GwColors.textMuted),
          ]),
        ),
      );
}

String _message(Object e) => switch (e) {
      ArgumentError(:final message) => '$message',
      AccessDenied(:final message) => message,
      _ => describeBackendError(e),
    };

Future<void> _editProfile(BuildContext context, WidgetRef ref, AppUser u) async {
  // Diambil sebelum dialog: halaman bisa dibangun ulang saat data profil berubah.
  final messenger = ScaffoldMessenger.of(context);
  final name = TextEditingController(text: u.name);
  final work = TextEditingController(text: u.workplace ?? '');
  final saved = await showDialog<bool>(
    context: context,
    builder: (c) {
      String? error;
      var busy = false;
      return StatefulBuilder(
        builder: (c, setState) => AlertDialog(
          title: const Text('Data diri'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(controller: name, decoration: const InputDecoration(labelText: 'Nama lengkap'), textCapitalization: TextCapitalization.words),
            if (u.role == Role.health) ...[
              const SizedBox(height: GwSpace.s3),
              TextField(controller: work, decoration: const InputDecoration(labelText: 'Tempat praktik')),
            ],
            const SizedBox(height: GwSpace.s3),
            TextField(
              enabled: false,
              controller: TextEditingController(text: u.email),
              decoration: const InputDecoration(labelText: 'Email', helperText: 'Email dipakai untuk masuk dan tidak dapat diubah.'),
            ),
            if (error != null) ...[
              const SizedBox(height: GwSpace.s2),
              Text(error!, style: GwText.caption.copyWith(color: GwColors.kurangFg)),
            ],
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Batal')),
            FilledButton(
              onPressed: busy
                  ? null
                  : () async {
                      setState(() => busy = true);
                      try {
                        await ref.read(usersProvider.notifier).updateProfile(me: u, name: name.text, workplace: work.text);
                        if (c.mounted) Navigator.pop(c, true);
                      } catch (e) {
                        setState(() {
                          busy = false;
                          error = _message(e);
                        });
                      }
                    },
              child: const Text('Simpan'),
            ),
          ],
        ),
      );
    },
  );
  if (saved == true) messenger.showSnackBar(const SnackBar(content: Text('Data diri diperbarui.')));
}

Future<void> _changePassword(BuildContext context, WidgetRef ref, AppUser u) async {
  final messenger = ScaffoldMessenger.of(context);
  final current = TextEditingController();
  final next = TextEditingController();
  final confirm = TextEditingController();
  final saved = await showDialog<bool>(
    context: context,
    builder: (c) {
      String? error;
      var busy = false;
      return StatefulBuilder(
        builder: (c, setState) => AlertDialog(
          title: const Text('Ganti kata sandi'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(controller: current, obscureText: true, decoration: const InputDecoration(labelText: 'Kata sandi lama')),
            const SizedBox(height: GwSpace.s3),
            TextField(controller: next, obscureText: true, decoration: const InputDecoration(labelText: 'Kata sandi baru', helperText: 'Minimal 8 karakter')),
            const SizedBox(height: GwSpace.s3),
            TextField(controller: confirm, obscureText: true, decoration: const InputDecoration(labelText: 'Ulangi kata sandi baru')),
            if (error != null) ...[
              const SizedBox(height: GwSpace.s2),
              Text(error!, style: GwText.caption.copyWith(color: GwColors.kurangFg)),
            ],
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Batal')),
            FilledButton(
              onPressed: busy
                  ? null
                  : () async {
                      if (next.text != confirm.text) {
                        setState(() => error = 'Ulangi kata sandi baru dengan tepat.');
                        return;
                      }
                      setState(() => busy = true);
                      try {
                        await ref.read(usersProvider.notifier).changePassword(me: u, current: current.text, next: next.text);
                        if (c.mounted) Navigator.pop(c, true);
                      } catch (e) {
                        setState(() {
                          busy = false;
                          error = _message(e);
                        });
                      }
                    },
              child: const Text('Simpan'),
            ),
          ],
        ),
      );
    },
  );
  if (saved == true) messenger.showSnackBar(const SnackBar(content: Text('Kata sandi berhasil diganti.')));
}

/// Hapus akun permanen: wajib mengetik HAPUS. Data anak, konsultasi, foto ikut terhapus.
Future<void> _deleteAccount(BuildContext context, WidgetRef ref, AppUser u) async {
  final messenger = ScaffoldMessenger.of(context);
  final confirm = TextEditingController();
  final ok = await showDialog<bool>(
    context: context,
    builder: (c) {
      String? error;
      var busy = false;
      return StatefulBuilder(
        builder: (c, setState) => AlertDialog(
          title: const Text('Hapus akun?'),
          content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(
              u.role == Role.parent
                  ? 'Akun, data anak, riwayat pertumbuhan, catatan makan, konsultasi, dan foto akan dihapus permanen. Tindakan ini tidak dapat dibatalkan.'
                  : 'Akun beserta konsultasi, catatan, dan berkas Anda akan dihapus permanen. Tindakan ini tidak dapat dibatalkan.',
              style: GwText.bodyM.copyWith(color: GwColors.textSecondary),
            ),
            const SizedBox(height: GwSpace.s3),
            TextField(controller: confirm, decoration: const InputDecoration(labelText: 'Ketik HAPUS untuk mengonfirmasi')),
            if (error != null) ...[
              const SizedBox(height: GwSpace.s2),
              Text(error!, style: GwText.caption.copyWith(color: GwColors.kurangFg)),
            ],
          ]),
          actions: [
            TextButton(onPressed: busy ? null : () => Navigator.pop(c, false), child: const Text('Batal')),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: GwColors.kurangFg),
              onPressed: busy
                  ? null
                  : () async {
                      if (confirm.text.trim() != 'HAPUS') {
                        setState(() => error = 'Ketik HAPUS dengan huruf kapital.');
                        return;
                      }
                      setState(() => busy = true);
                      try {
                        await ref.read(usersProvider.notifier).deleteAccount(u);
                        if (c.mounted) Navigator.pop(c, true);
                      } catch (e) {
                        setState(() {
                          busy = false;
                          error = _message(e);
                        });
                      }
                    },
              child: Text(busy ? 'Menghapus...' : 'Hapus permanen'),
            ),
          ],
        ),
      );
    },
  );
  if (ok == true) messenger.showSnackBar(const SnackBar(content: Text('Akun dan seluruh data telah dihapus.')));
}

void _showAbout(BuildContext context) => showDialog<void>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Tentang Growell'),
        content: Text(
          'Growell membantu orang tua memantau tumbuh kembang baduta (0–24 bulan) dan terhubung dengan tenaga kesehatan. '
          'Status pertumbuhan dihitung dari z-score WHO Child Growth Standards (Permenkes No. 2 Tahun 2020). '
          'Hasilnya bukan diagnosis; konsultasikan dengan tenaga kesehatan.\n\nVersi $appVersion',
          style: GwText.bodyM.copyWith(color: GwColors.textSecondary),
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('Tutup'))],
      ),
    );

Future<void> _logout(BuildContext context, WidgetRef ref) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (c) => AlertDialog(
      title: const Text('Keluar dari akun?'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Batal')),
        FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Keluar')),
      ],
    ),
  );
  if (ok == true) await ref.read(sessionProvider.notifier).logout();
}
