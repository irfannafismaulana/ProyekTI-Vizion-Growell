import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/status.dart';
import '../../models.dart';
import '../../state/providers.dart';
import '../common.dart' show fmtAge, fmtNum, fmtZ, fmtDmy;
import '../theme/theme.dart';
import '../widgets/avatar.dart';
import '../widgets/call_launcher.dart';
import '../widgets/link_text.dart';
import 'nakes_data.dart';
import 'nakes_ui.dart';
import 'nakes_visits.dart';

/// Tab "Pesan": percakapan dengan orang tua, bisa dicari (nama orang tua / anak).
class NakesInbox extends ConsumerStatefulWidget {
  const NakesInbox({super.key});
  @override
  ConsumerState<NakesInbox> createState() => _NakesInboxState();
}

class _NakesInboxState extends ConsumerState<NakesInbox> {
  String _query = '';
  @override
  Widget build(BuildContext context) {
    final me = ref.watch(currentUserProvider)!;
    final parentUsers = {for (final u in ref.watch(usersProvider)) u.id: u};
    final users = {for (final u in parentUsers.values) u.id: u.name};
    final kids = ref.watch(childrenProvider);
    final threads = ref.watch(consultProvider).where((t) => t.doctorId == me.id).toList()
      ..sort((a, b) => (b.messages.lastOrNull?.time ?? DateTime(2000)).compareTo(a.messages.lastOrNull?.time ?? DateTime(2000)));
    String childrenOf(String parentId) => kids.where((c) => c.parentId == parentId).map((c) => c.name).join(', ');
    final shown = threads
        .where((t) => '${users[t.parentId] ?? ''} ${childrenOf(t.parentId)}'.toLowerCase().contains(_query.toLowerCase()))
        .toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: spaced([
        TextField(
          decoration: const InputDecoration(hintText: 'Cari percakapan', prefixIcon: Icon(Icons.search)),
          onChanged: (v) => setState(() => _query = v),
        ),
        if (threads.isEmpty) const Panel(children: [Text('Belum ada percakapan. Buka detail anak lalu pilih "Buka pesan orang tua".')]),
        if (threads.isNotEmpty && shown.isEmpty) const Text('Percakapan tidak ditemukan.'),
        for (final t in shown)
          () {
            final waiting = t.messages.isNotEmpty && t.messages.last.senderId == t.parentId;
            return Panel(
              children: [
                Row(
                  children: [
                    if (parentUsers[t.parentId] case final pu?) ...[UserAvatar(user: pu, size: 40), const SizedBox(width: GwSpace.s3)],
                    Expanded(child: Text(users[t.parentId] ?? 'Orang tua', style: GwText.titleS)),
                    if (waiting)
                      Text(
                        'Perlu dijawab',
                        style: GwText.caption.copyWith(color: NakesColors.amber, fontWeight: FontWeight.w600),
                      ),
                  ],
                ),
                Label(childrenOf(t.parentId).isEmpty ? '-' : childrenOf(t.parentId)),
                Text(t.messages.isEmpty ? 'Belum ada pesan.' : t.messages.last.text, maxLines: 2, overflow: TextOverflow.ellipsis),
                ActionButton('Buka percakapan', () => openPage(context, NakesChatPage(threadId: t.id)), secondary: true),
              ],
            );
          }(),
      ]),
    );
  }
}

class NakesChatPage extends ConsumerStatefulWidget {
  const NakesChatPage({super.key, required this.threadId, this.childId});
  final String threadId;

  /// Anak yang sedang dibahas (untuk catatan/jadwal); default anak pertama orang tua.
  final String? childId;
  @override
  ConsumerState<NakesChatPage> createState() => _NakesChatPageState();
}

class _NakesChatPageState extends ConsumerState<NakesChatPage> {
  final _input = TextEditingController();
  final _scroll = ScrollController();
  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _toBottom() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (_scroll.hasClients) {
      _scroll.animateTo(_scroll.position.maxScrollExtent, duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
    }
  });

  void _send() {
    final text = _input.text.trim();
    if (text.isEmpty) return;
    try {
      ref.read(consultProvider.notifier).send(sender: ref.read(currentUserProvider)!, threadId: widget.threadId, text: text);
      _input.clear();
      _toBottom();
    } catch (e) {
      toast(context, errorText(e), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(currentUserProvider)!;
    final t = ref.watch(consultProvider).where((x) => x.id == widget.threadId).firstOrNull;
    if (t == null) return const NakesPage(title: 'Pesan', back: true, children: [Text('Percakapan tidak ditemukan.')]);
    final parent = ref.watch(usersProvider).where((u) => u.id == t.parentId).firstOrNull;
    final kids = ref.watch(childrenProvider).where((c) => c.parentId == t.parentId).toList();
    final child = kids.where((c) => c.id == widget.childId).firstOrNull ?? kids.firstOrNull;
    ref.listen(consultProvider, (_, _) => _toBottom());
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: Row(
          children: [
            if (parent != null) ...[UserAvatar(user: parent, size: 40), const SizedBox(width: GwSpace.s3)],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(parent?.name ?? 'Orang tua', style: GwText.titleM),
                  Text(kids.map((c) => c.name).join(', '), style: GwText.caption.copyWith(color: NakesColors.muted)),
                ],
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Panggilan suara',
            onPressed: () => startConsultCall(context, ref, me: me, threadId: t.id, video: false),
            icon: const Icon(Icons.call_outlined),
          ),
          IconButton(
            tooltip: 'Video call',
            onPressed: () => startConsultCall(context, ref, me: me, threadId: t.id, video: true),
            icon: const Icon(Icons.videocam_outlined),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            if (child != null)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: [
                    Expanded(
                      child: TextButton(
                        onPressed: () => openPage(context, NotesPage(childId: child.id)),
                        child: const Text('Catatan konsultasi'),
                      ),
                    ),
                    Expanded(
                      child: TextButton(
                        onPressed: () => openPage(context, VisitForm(childId: child.id, initialKind: VisitKind.kontrol)),
                        child: const Text('Jadwal kontrol'),
                      ),
                    ),
                  ],
                ),
              ),
            Expanded(
              child: ListView(
                controller: _scroll,
                padding: const EdgeInsets.all(16),
                children: [
                  if (t.messages.isEmpty)
                    const Padding(
                      padding: EdgeInsets.all(24),
                      child: Text(
                        'Belum ada pesan. Mulai percakapan dengan orang tua.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: NakesColors.muted),
                      ),
                    ),
                  for (final m in t.messages)
                    Align(
                      alignment: m.senderId == me.id ? Alignment.centerRight : Alignment.centerLeft,
                      child: Container(
                        constraints: const BoxConstraints(maxWidth: 300),
                        padding: const EdgeInsets.all(14),
                        margin: const EdgeInsets.only(bottom: 12),
                        decoration: BoxDecoration(
                          color: m.senderId == me.id ? GwColors.brandSoft : GwColors.surface,
                          borderRadius: GwRadius.rLg,
                          border: Border.all(color: NakesColors.border),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            LinkText(m.text, style: GwText.bodyM.copyWith(color: GwColors.textPrimary), linkColor: GwColors.brand),
                            const SizedBox(height: 6),
                            Text('${dateLabel(m.time)} ${timeLabel(m.time)}', style: GwText.caption.copyWith(color: NakesColors.muted)),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: TextField(
                      controller: _input,
                      minLines: 1,
                      maxLines: 4,
                      onSubmitted: (_) => _send(),
                      decoration: const InputDecoration(hintText: 'Tulis pesan…'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(onPressed: _send, tooltip: 'Kirim pesan', icon: const Icon(Icons.send_outlined)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Catatan konsultasi untuk satu anak. Bila [visitId] diisi, menyimpan catatan
/// sekaligus menyelesaikan sesi konsultasi tersebut (desain Tenakes "Selesaikan & tambah catatan").
class NotesPage extends ConsumerStatefulWidget {
  const NotesPage({super.key, required this.childId, this.visitId});
  final String childId;
  final String? visitId;
  @override
  ConsumerState<NotesPage> createState() => _NotesPageState();
}

class _NotesPageState extends ConsumerState<NotesPage> {
  final _form = GlobalKey<FormState>();
  final _topic = TextEditingController();
  final _detail = TextEditingController();
  final _plan = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _topic.dispose();
    _detail.dispose();
    _plan.dispose();
    super.dispose();
  }

  String _summary(Child c) {
    final last = ref.read(childMeasurementsProvider(c.id)).lastOrNull;
    if (last == null) return '${c.name} (${fmtAge(c.ageDays)}). Belum ada data pengukuran.';
    return '${c.name} (${fmtAge(last.result.ageDays)} saat diukur ${fmtDmy(last.date)}). '
        'Panjang badan ${fmtNum(last.heightCm)} cm, berat badan ${fmtNum(last.weightKg)} kg. '
        'TB/U ${fmtZ(last.result.zHeightForAge)} SD, BB/U ${fmtZ(last.result.zWeightForAge)} SD. '
        'Status aplikasi: ${statusOf(last.result).status.label}.';
  }

  Future<void> _save() async {
    if (_busy || !_form.currentState!.validate()) return;
    final me = ref.read(currentUserProvider)!;
    final child = ref.read(childrenProvider).firstWhere((c) => c.id == widget.childId);
    setState(() => _busy = true);
    try {
      final t = await ref.read(consultProvider.notifier).ensureThreadAsDoctor(doctor: me, parentId: child.parentId);
      ref
          .read(consultNotesProvider.notifier)
          .add(
            actor: me,
            threadId: t.id,
            childId: child.id,
            title: _topic.text,
            keterangan: _summary(child),
            diagnosis: _detail.text,
            anjuran: _plan.text,
            catatan: '',
          );
      if (widget.visitId != null) {
        ref.read(appointmentsProvider.notifier).complete(actor: me, id: widget.visitId!, note: _plan.text);
      }
      _topic.clear();
      _detail.clear();
      _plan.clear();
      if (!mounted) return;
      toast(context, widget.visitId == null ? 'Catatan konsultasi tersimpan.' : 'Catatan tersimpan dan sesi selesai.');
      if (widget.visitId != null) Navigator.pop(context);
    } catch (e) {
      if (mounted) toast(context, errorText(e), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final r = rowOf(ref, widget.childId);
    final notes = ref.watch(consultNotesProvider).where((n) => n.childId == widget.childId).toList()
      ..sort((a, b) => b.date.compareTo(a.date));
    return NakesPage(
      title: 'Catatan konsultasi',
      subtitle: r?.child.name ?? '',
      back: true,
      children: [
        Form(
          key: _form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: spaced([
              const Label('Keluhan / topik'),
              TextFormField(
                controller: _topic,
                validator: requiredValue,
                decoration: const InputDecoration(hintText: 'Topik konsultasi'),
              ),
              const Label('Catatan tenaga kesehatan'),
              TextFormField(
                controller: _detail,
                validator: requiredValue,
                maxLines: 4,
                decoration: const InputDecoration(hintText: 'Hasil peninjauan'),
              ),
              const Label('Rencana tindak lanjut'),
              TextFormField(
                controller: _plan,
                validator: requiredValue,
                maxLines: 3,
                decoration: const InputDecoration(hintText: 'Rencana kontrol'),
              ),
              ActionButton(
                _busy ? 'Menyimpan…' : (widget.visitId == null ? 'Simpan catatan' : 'Simpan & selesaikan sesi'),
                _busy ? null : _save,
              ),
            ]),
          ),
        ),
        for (final n in notes)
          Panel(
            children: [
              Text(n.title, style: const TextStyle(fontWeight: FontWeight.bold)),
              Text(n.diagnosis),
              if (n.anjuran.isNotEmpty) Text(n.anjuran),
              Label(dateLabel(n.date)),
            ],
          ),
      ],
    );
  }
}
