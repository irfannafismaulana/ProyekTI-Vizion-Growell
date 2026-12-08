import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../models.dart';
import '../../state/providers.dart';
import '../common.dart';
import '../consult_pages.dart' show ConsultNoteTile;

/// Inisial nama untuk avatar ("dr. Sarah Wijaya, Sp.A" → "SW").
String initialsOf(String name) {
  final parts = name.replaceAll(',', ' ').split(' ').where((p) => p.isNotEmpty && !p.endsWith('.')).toList();
  return parts.take(2).map((p) => p[0].toUpperCase()).join();
}

String _ago(DateTime t) {
  final d = DateTime.now().difference(t);
  if (d.inMinutes < 1) return 'baru saja';
  if (d.inMinutes < 60) return '${d.inMinutes} mnt';
  if (d.inHours < 24) return '${d.inHours} jam';
  return '${d.inDays} hari';
}

/// Kelompok filter tenaga kesehatan.
enum _NakesFilter { semua, dokterAnak, ahliGizi, lainnya }

extension on _NakesFilter {
  String get label => switch (this) {
        _NakesFilter.semua => 'Semua',
        _NakesFilter.dokterAnak => 'Dokter anak',
        _NakesFilter.ahliGizi => 'Ahli gizi',
        _NakesFilter.lainnya => 'Lainnya',
      };

  bool matches(AppUser u) {
    final s = (u.specialty ?? '').toLowerCase();
    return switch (this) {
      _NakesFilter.semua => true,
      _NakesFilter.dokterAnak => s.contains('anak'),
      _NakesFilter.ahliGizi => s.contains('gizi'),
      _NakesFilter.lainnya => !s.contains('anak') && !s.contains('gizi'),
    };
  }
}

// ================================================================ Orang tua: Konsultasi (v2)
/// Urutan tetap: percakapan aktif (balas langsung) → jadwal → tanya nakes
/// (filter + daftar) → riwayat catatan konsultasi.
class ConsultHome extends ConsumerStatefulWidget {
  const ConsultHome({super.key});
  @override
  ConsumerState<ConsultHome> createState() => _ConsultHomeState();
}

class _ConsultHomeState extends ConsumerState<ConsultHome> {
  _NakesFilter _filter = _NakesFilter.semua;

  void _open(AppUser me, AppUser doctor) {
    final t = ref.read(consultProvider.notifier).openThread(parent: me, doctorId: doctor.id);
    context.push('/consult/${t.id}');
  }

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(currentUserProvider)!;
    final users = ref.watch(usersProvider);
    // Hanya tenaga kesehatan dengan STR terverifikasi yang tampil (ER-4.2).
    final docs = users.where((u) => u.isVerifiedHealth).toList();
    final shown = docs.where(_filter.matches).toList();
    final notes = ref.watch(consultNotesProvider).where((n) => n.parentId == me.id).toList()..sort((a, b) => b.date.compareTo(a.date));
    final threads = ref.watch(consultProvider).where((t) => t.parentId == me.id && t.messages.isNotEmpty).toList()
      ..sort((a, b) => b.messages.last.time.compareTo(a.messages.last.time));
    final active = threads.firstOrNull;
    final child = ref.watch(activeChildProvider);
    final appt = child == null ? null : ref.watch(nextAppointmentProvider(child.id));

    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(GwSpace.screen, GwSpace.s3, GwSpace.screen, GwSpace.s8),
        children: [
          Text('Konsultasi', style: GwText.titleL.copyWith(color: GwColors.textPrimary)),
          const SizedBox(height: GwSpace.s5),
          if (active != null) ...[
            SectionHeader('Percakapan aktif', trailing: '${threads.length} percakapan'),
            _ActiveThreadCard(thread: active, me: me, doctor: users.firstWhere((u) => u.id == active.doctorId)),
            const SizedBox(height: GwSpace.s6),
          ],
          if (appt != null) ...[
            const SectionHeader('Jadwal'),
            ScheduleTicket(
              date: appt.date,
              title: 'Kontrol ${child!.name}',
              subtitle: users.where((u) => u.id == appt.doctorId).firstOrNull?.name ?? 'Tenaga kesehatan',
              note: notes.isNotEmpty ? 'Catatan konsultasi sebelumnya tersedia' : null,
            ),
            const SizedBox(height: GwSpace.s6),
          ],
          const SectionHeader('Tanya tenaga kesehatan'),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(children: [
              for (final f in _NakesFilter.values) ...[
                ChoiceChip(
                  label: Text(f.label),
                  selected: _filter == f,
                  showCheckmark: false,
                  onSelected: (_) => setState(() => _filter = f),
                ),
                const SizedBox(width: GwSpace.s2),
              ],
            ]),
          ),
          const SizedBox(height: GwSpace.s3),
          if (shown.isEmpty)
            Text('Belum ada tenaga kesehatan di kategori ini.', style: GwText.bodyM.copyWith(color: GwColors.textMuted))
          else
            LeafCard(
              padding: EdgeInsets.zero,
              clip: true,
              child: Column(children: [
                for (var i = 0; i < shown.length; i++)
                  _DoctorRow(doctor: shown[i], divider: i < shown.length - 1, onChat: () => _open(me, shown[i])),
              ]),
            ),
          const SizedBox(height: GwSpace.s2),
          Text('Akun dokter adalah contoh fiktif. Hanya tenaga kesehatan dengan STR terverifikasi yang ditampilkan.',
              style: GwText.caption.copyWith(color: GwColors.textMuted)),
          if (notes.isNotEmpty) ...[
            const SizedBox(height: GwSpace.s6),
            const SectionHeader('Riwayat konsultasi'),
            for (final n in notes) ConsultNoteTile(note: n),
          ],
        ],
      ),
    );
  }
}

class _Avatar extends StatelessWidget {
  const _Avatar(this.name);
  final String name;
  @override
  Widget build(BuildContext context) => Container(
        width: 40,
        height: 40,
        alignment: Alignment.center,
        decoration: const BoxDecoration(color: GwColors.brandSoft, shape: BoxShape.circle),
        child: Text(initialsOf(name), style: GwText.label.copyWith(color: GwColors.brand)),
      );
}

/// Pesan terakhir + kolom balas langsung, tanpa membuka ruang chat.
class _ActiveThreadCard extends ConsumerStatefulWidget {
  const _ActiveThreadCard({required this.thread, required this.me, required this.doctor});
  final ConsultThread thread;
  final AppUser me;
  final AppUser doctor;
  @override
  ConsumerState<_ActiveThreadCard> createState() => _ActiveThreadCardState();
}

class _ActiveThreadCardState extends ConsumerState<_ActiveThreadCard> {
  final _reply = TextEditingController();

  @override
  void dispose() {
    _reply.dispose();
    super.dispose();
  }

  void _send() {
    if (_reply.text.trim().isEmpty) return;
    try {
      ref.read(consultProvider.notifier).send(sender: widget.me, threadId: widget.thread.id, text: _reply.text);
      _reply.clear();
      showInfo(context, 'Balasan terkirim');
    } catch (e) {
      showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.thread;
    final last = t.messages.last;
    final fromDoctor = last.senderId == widget.doctor.id;
    return LeafCard(
      onTap: () => context.push('/consult/${t.id}'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          _Avatar(widget.doctor.name),
          const SizedBox(width: GwSpace.s3),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(widget.doctor.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: GwText.label.copyWith(color: GwColors.textPrimary)),
              Row(children: [
                const Icon(Icons.verified_outlined, size: 14, color: GwColors.brand),
                const SizedBox(width: GwSpace.s1),
                Text('STR terverifikasi', style: GwText.caption.copyWith(color: GwColors.textMuted)),
              ]),
            ]),
          ),
          Text(_ago(last.time), style: GwText.caption.copyWith(color: GwColors.textMuted)),
        ]),
        const SizedBox(height: GwSpace.s3),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(GwSpace.s3),
          decoration: const BoxDecoration(color: GwColors.subtle, borderRadius: GwRadius.rMd),
          child: Text(
            fromDoctor ? last.text : 'Anda: ${last.text}',
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: GwText.bodyM.copyWith(color: GwColors.textPrimary),
          ),
        ),
        const SizedBox(height: GwSpace.s3),
        Row(children: [
          Expanded(
            child: TextField(
              controller: _reply,
              minLines: 1,
              maxLines: 3,
              textInputAction: TextInputAction.send,
              onSubmitted: (_) => _send(),
              decoration: const InputDecoration(hintText: 'Tulis balasan…'),
            ),
          ),
          const SizedBox(width: GwSpace.s2),
          Tooltip(message: 'Kirim balasan', child: FilledButton(onPressed: _send, child: const Text('Kirim'))),
        ]),
      ]),
    );
  }
}

class _DoctorRow extends StatelessWidget {
  const _DoctorRow({required this.doctor, required this.divider, required this.onChat});
  final AppUser doctor;
  final bool divider;
  final VoidCallback onChat;
  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onChat,
        child: Container(
          padding: const EdgeInsets.fromLTRB(GwSpace.s4, GwSpace.s3, GwSpace.s2, GwSpace.s3),
          decoration: divider ? const BoxDecoration(border: Border(bottom: BorderSide(color: GwColors.border))) : null,
          child: Row(children: [
            _Avatar(doctor.name),
            const SizedBox(width: GwSpace.s3),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(doctor.name, style: GwText.label.copyWith(color: GwColors.textPrimary)),
                Text(
                  [doctor.specialty, doctor.workplace].whereType<String>().join(' · '),
                  style: GwText.caption.copyWith(color: GwColors.textMuted),
                ),
              ]),
            ),
            TextButton(onPressed: onChat, child: const Text('Chat')),
          ]),
        ),
      );
}
