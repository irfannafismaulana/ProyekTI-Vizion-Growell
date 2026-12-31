import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../models.dart';
import '../../state/providers.dart';
import '../common.dart' show fmtDate, showError, showInfo;
import '../theme/theme.dart';
import '../widgets/widgets.dart';

/// Kelola pengguna, laporan komentar, video, dan posyandu (v0.9.3).
class AdminManagePage extends StatelessWidget {
  const AdminManagePage({super.key});
  @override
  Widget build(BuildContext context) => DefaultTabController(
        length: 4,
        child: Scaffold(
          appBar: AppBar(
            title: const Text('Kelola'),
            bottom: const TabBar(
              labelPadding: EdgeInsets.symmetric(horizontal: GwSpace.s1),
              tabs: [Tab(text: 'Pengguna'), Tab(text: 'Laporan'), Tab(text: 'Video'), Tab(text: 'Posyandu')],
            ),
          ),
          body: const TabBarView(children: [_Users(), _Reports(), _Videos(), _Posyandu()]),
        ),
      );
}

Object _friendly(Object e) => e is ArgumentError || e is AccessDenied ? e : ArgumentError(describeBackendError(e));

Future<bool> _confirm(BuildContext context, String title, String body, String action) async =>
    await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Batal')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(action)),
        ],
      ),
    ) ??
    false;

Widget _empty(String text) =>
    Padding(padding: const EdgeInsets.all(GwSpace.s6), child: Text(text, textAlign: TextAlign.center, style: GwText.bodyM.copyWith(color: GwColors.textMuted)));

const _pad = EdgeInsets.all(GwSpace.screen);

// ---------------------------------------------------------------- Pengguna
class _Users extends ConsumerStatefulWidget {
  const _Users();
  @override
  ConsumerState<_Users> createState() => _UsersState();
}

class _UsersState extends ConsumerState<_Users> {
  String _query = '';
  Role? _role;

  Future<void> _revoke(AppUser u) async {
    final note = TextEditingController(text: 'Masa berlaku STR perlu diperbarui. Unggah dokumen STR terbaru.');
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text('Cabut verifikasi ${u.name}?'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          const Text('Akun ini tidak dapat membuka data anak dan konsultasi sampai diverifikasi lagi.'),
          const SizedBox(height: GwSpace.s3),
          TextField(controller: note, maxLines: 3, maxLength: 500, decoration: const InputDecoration(labelText: 'Alasan')),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Batal')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Cabut verifikasi')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    try {
      await ref.read(usersProvider.notifier).revokeVerification(actor: ref.read(currentUserProvider)!, userId: u.id, note: note.text);
      if (mounted) showInfo(context, 'Verifikasi ${u.name} dicabut.');
    } catch (e) {
      if (mounted) showError(context, _friendly(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final q = _query.trim().toLowerCase();
    final all = ref.watch(usersProvider);
    final shown = all.where((u) => (_role == null || u.role == _role) && '${u.name} ${u.email}'.toLowerCase().contains(q)).toList()
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return ListView(padding: _pad, children: [
      TextField(
        decoration: const InputDecoration(hintText: 'Cari nama atau email', prefixIcon: Icon(Icons.search)),
        onChanged: (v) => setState(() => _query = v),
      ),
      const SizedBox(height: GwSpace.s3),
      Wrap(spacing: GwSpace.s2, runSpacing: GwSpace.s1, children: [
        for (final r in [null, ...Role.values])
          ChoiceChip(
            label: Text('${r?.label ?? 'Semua'} (${r == null ? all.length : all.where((u) => u.role == r).length})'),
            selected: _role == r,
            onSelected: (_) => setState(() => _role = r),
          ),
      ]),
      const SizedBox(height: GwSpace.s3),
      if (shown.isEmpty) _empty('Pengguna tidak ditemukan.'),
      for (final u in shown)
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: UserAvatar(user: u, size: 40),
          title: Text(u.name, style: GwText.label.copyWith(color: GwColors.textPrimary)),
          subtitle: Text('${u.role.label}${u.role == Role.health ? (u.verified ? ' · terverifikasi' : ' · belum terverifikasi') : ''}\n${u.email}'),
          isThreeLine: true,
          trailing: u.isVerifiedHealth ? TextButton(onPressed: () => _revoke(u), child: const Text('Cabut')) : null,
        ),
    ]);
  }
}

// ---------------------------------------------------------------- Laporan komentar
class _Reports extends ConsumerWidget {
  const _Reports();

  Future<void> _act(BuildContext context, WidgetRef ref, ReportedComment r, {required bool delete}) async {
    if (delete && !await _confirm(context, 'Hapus komentar?', '"${r.comment.body}"', 'Hapus')) return;
    try {
      await ref.read(reportedCommentsProvider.notifier).resolve(me: ref.read(currentUserProvider)!, report: r, deleteComment: delete);
      if (context.mounted) showInfo(context, delete ? 'Komentar dihapus.' : 'Laporan ditutup, komentar tetap tampil.');
    } catch (e) {
      if (context.mounted) showError(context, _friendly(e));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) => switch (ref.watch(reportedCommentsProvider)) {
        AsyncData(:final value) => RefreshIndicator(
            onRefresh: () async => ref.invalidate(reportedCommentsProvider),
            child: ListView(padding: _pad, children: [
              if (value.isEmpty) _empty('Tidak ada komentar yang dilaporkan.'),
              for (final r in value)
                Padding(
                  padding: const EdgeInsets.only(bottom: GwSpace.s3),
                  child: LeafCard(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('${r.comment.authorName} · ${fmtDate(r.comment.createdAt)}', style: GwText.label.copyWith(color: GwColors.textPrimary)),
                      const SizedBox(height: GwSpace.s1),
                      Text(r.comment.body, style: GwText.bodyM.copyWith(color: GwColors.textSecondary)),
                      const SizedBox(height: GwSpace.s2),
                      Text('${r.reasons.length} laporan: ${r.reasons.toSet().map((x) => x.label).join(', ')}',
                          style: GwText.caption.copyWith(color: GwColors.kurangFg)),
                      const SizedBox(height: GwSpace.s2),
                      Row(children: [
                        Expanded(child: OutlinedButton(onPressed: () => _act(context, ref, r, delete: false), child: const Text('Biarkan'))),
                        const SizedBox(width: GwSpace.s2),
                        Expanded(child: FilledButton(onPressed: () => _act(context, ref, r, delete: true), child: const Text('Hapus'))),
                      ]),
                    ]),
                  ),
                ),
            ]),
          ),
        AsyncError(:final error) => _empty(describeBackendError(error)),
        _ => const Center(child: CircularProgressIndicator()),
      };
}

// ---------------------------------------------------------------- Video nakes
class _Videos extends ConsumerWidget {
  const _Videos();
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final videos = ref.watch(eduVideosProvider);
    return ListView(padding: _pad, children: [
      if (videos.isEmpty) _empty('Belum ada video dari tenaga kesehatan.'),
      for (final v in videos)
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(v.title, style: GwText.label.copyWith(color: GwColors.textPrimary)),
          subtitle: Text('${v.author}${v.createdAt == null ? '' : ' · ${fmtDate(v.createdAt!)}'}'),
          onTap: () => context.push('/video/${v.id}'),
          trailing: IconButton(
            tooltip: 'Hapus video ${v.title}',
            icon: const Icon(Icons.delete_outline_rounded, color: GwColors.kurangFg),
            onPressed: () async {
              if (!await _confirm(context, 'Hapus video?', '"${v.title}" tidak akan tampil lagi di Reels.', 'Hapus')) return;
              ref.read(eduVideosProvider.notifier).remove(actor: ref.read(currentUserProvider)!, id: v.id);
            },
          ),
        ),
    ]);
  }
}

// ---------------------------------------------------------------- Posyandu
class _Posyandu extends ConsumerWidget {
  const _Posyandu();

  Future<void> _edit(BuildContext context, WidgetRef ref, [MapEntry<String, String>? old]) async {
    final name = TextEditingController(text: old?.key), region = TextEditingController(text: old?.value);
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text(old == null ? 'Tambah posyandu' : 'Ubah wilayah ${old.key}'),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          if (old == null) TextField(controller: name, decoration: const InputDecoration(labelText: 'Nama posyandu')),
          TextField(controller: region, decoration: const InputDecoration(labelText: 'Wilayah, mis. Kel. Kalideres')),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Batal')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Simpan')),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    try {
      if (old == null && ref.read(posyanduProvider).containsKey(name.text.trim())) throw ArgumentError('Posyandu itu sudah ada.');
      await ref.read(posyanduProvider.notifier).save(actor: ref.read(currentUserProvider)!, name: name.text, region: region.text);
      if (context.mounted) showInfo(context, 'Data posyandu disimpan.');
    } catch (e) {
      if (context.mounted) showError(context, _friendly(e));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final kids = ref.watch(childrenProvider);
    return ListView(padding: _pad, children: [
      for (final p in ref.watch(posyanduProvider).entries)
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(p.key, style: GwText.label.copyWith(color: GwColors.textPrimary)),
          subtitle: Text('${p.value} · ${kids.where((c) => c.posyandu == p.key).length} anak'),
          trailing: IconButton(tooltip: 'Ubah wilayah ${p.key}', icon: const Icon(Icons.edit_outlined), onPressed: () => _edit(context, ref, p)),
        ),
      const SizedBox(height: GwSpace.s3),
      OutlinedButton.icon(onPressed: () => _edit(context, ref), icon: const Icon(Icons.add_rounded), label: const Text('Tambah posyandu')),
    ]);
  }
}
