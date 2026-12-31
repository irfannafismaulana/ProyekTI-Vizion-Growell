import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models.dart';
import '../../state/providers.dart';
import '../theme/theme.dart';
import '../widgets/call_launcher.dart';
import 'nakes_comm.dart';
import 'nakes_data.dart';
import 'nakes_ui.dart';

/// Daftar jadwal nakes yang sedang masuk. [controlsOnly]: hanya kontrol tatap muka;
/// selain itu hanya konsultasi video/telepon (tab "Konsultasi").
class VisitList extends ConsumerStatefulWidget {
  const VisitList({super.key, this.controlsOnly = false});
  final bool controlsOnly;
  @override
  ConsumerState<VisitList> createState() => _VisitListState();
}

class _VisitListState extends ConsumerState<VisitList> {
  String _status = 'Semua';

  Future<void> _cancel(Appointment v) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Batalkan jadwal?'),
        content: Text('${v.kind.label} pada ${dateLabel(v.date)} ${timeLabel(v.date)}'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Kembali')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Batalkan')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    try {
      ref.read(appointmentsProvider.notifier).cancel(actor: ref.read(currentUserProvider)!, id: v.id);
      toast(context, 'Jadwal dibatalkan.');
    } catch (e) {
      toast(context, errorText(e), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(currentUserProvider)!;
    final names = {for (final c in ref.watch(childrenProvider)) c.id: c.name};
    final items =
        ref
            .watch(appointmentsProvider)
            .where(
              (v) =>
                  v.doctorId == me.id &&
                  (widget.controlsOnly ? v.kind == VisitKind.kontrol : v.kind.isConsultation) &&
                  (_status == 'Semua' || v.status.label == _status),
            )
            .toList()
          ..sort((a, b) => a.date.compareTo(b.date));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: spaced([
        ActionButton(
          widget.controlsOnly ? 'Tambah jadwal' : 'Jadwalkan konsultasi',
          () => openPage(context, VisitForm(initialKind: widget.controlsOnly ? VisitKind.kontrol : VisitKind.video)),
        ),
        DropdownButtonFormField<String>(
          initialValue: _status,
          items: ['Semua', for (final s in VisitStatus.values) s.label].map((s) => DropdownMenuItem(value: s, child: Text(s))).toList(),
          onChanged: (v) => setState(() => _status = v!),
        ),
        if (items.isEmpty) const Panel(children: [Text('Belum ada jadwal pada kategori ini.')]),
        for (final v in items)
          Panel(
            children: [
              Text(names[v.childId] ?? 'Anak', style: GwText.titleS),
              Text('${dateLabel(v.date)} • ${timeLabel(v.date)} • ${v.kind.label}'),
              Label(v.location),
              StatusText(v.status.label),
              if (v.note.isNotEmpty) Text(v.note),
              if (v.status == VisitStatus.terjadwal) ...[
                if (v.kind != VisitKind.kontrol) ActionButton('Mulai ${v.kind.label.toLowerCase()}', () => startVisitCall(context, ref, v)),
                ActionButton(
                  widget.controlsOnly ? 'Ubah jadwal' : 'Selesaikan & tambah catatan',
                  () => openPage(
                    context,
                    widget.controlsOnly
                        ? VisitForm(editingId: v.id, initialKind: VisitKind.kontrol)
                        : NotesPage(childId: v.childId, visitId: v.id),
                  ),
                  secondary: true,
                ),
                if (!widget.controlsOnly)
                  ActionButton('Ubah jadwal', () => openPage(context, VisitForm(editingId: v.id, initialKind: v.kind)), secondary: true),
                ActionButton('Batalkan jadwal', () => _cancel(v), danger: true),
              ],
            ],
          ),
      ]),
    );
  }
}

class VisitForm extends ConsumerStatefulWidget {
  const VisitForm({super.key, this.childId, this.editingId, this.initialKind = VisitKind.video});
  final String? childId;
  final String? editingId;
  final VisitKind initialKind;
  @override
  ConsumerState<VisitForm> createState() => _VisitFormState();
}

class _VisitFormState extends ConsumerState<VisitForm> {
  final _form = GlobalKey<FormState>();
  late final Appointment? _editing = widget.editingId == null
      ? null
      : ref.read(appointmentsProvider).where((a) => a.id == widget.editingId).firstOrNull;
  late String? _childId = _editing?.childId ?? widget.childId ?? ref.read(nakesAllRowsProvider).firstOrNull?.child.id;
  late VisitKind _kind = _editing?.kind ?? widget.initialKind;
  late DateTime _date =
      _editing?.date ??
      () {
        final t = DateTime.now().add(const Duration(days: 1));
        return DateTime(t.year, t.month, t.day, 9);
      }();
  late final _location = TextEditingController(
    text: _editing?.location ?? (widget.initialKind == VisitKind.kontrol ? _defaultPlace() : 'Konsultasi daring'),
  );
  late final _note = TextEditingController(text: _editing?.note ?? '');

  String _defaultPlace() {
    final c = ref.read(childrenProvider).where((c) => c.id == (widget.childId)).firstOrNull;
    return c?.posyandu ?? 'Posyandu';
  }

  @override
  void dispose() {
    _location.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _chooseDate() async {
    final now = DateTime.now();
    final first = DateTime(now.year, now.month, now.day);
    final d = await showDatePicker(
      context: context,
      initialDate: _date.isBefore(first) ? first : _date,
      firstDate: first,
      lastDate: DateTime(now.year + 2, 12, 31),
    );
    if (d != null) setState(() => _date = DateTime(d.year, d.month, d.day, _date.hour, _date.minute));
  }

  Future<void> _chooseTime() async {
    final t = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(_date));
    if (t != null) setState(() => _date = DateTime(_date.year, _date.month, _date.day, t.hour, t.minute));
  }

  void _save() {
    if (!_form.currentState!.validate()) return;
    if (_childId == null) return toast(context, 'Pilih anak terlebih dahulu.', error: true);
    final me = ref.read(currentUserProvider)!;
    final n = ref.read(appointmentsProvider.notifier);
    try {
      if (_editing != null) {
        n.reschedule(actor: me, id: _editing.id, date: _date, location: _location.text, note: _note.text);
      } else {
        n.schedule(actor: me, childId: _childId!, date: _date, kind: _kind, location: _location.text, note: _note.text);
      }
      toast(context, 'Jadwal berhasil disimpan.');
      Navigator.pop(context);
    } catch (e) {
      toast(context, errorText(e), error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final rows = ref.watch(nakesAllRowsProvider);
    return NakesPage(
      title: _kind == VisitKind.kontrol ? 'Jadwal kontrol' : 'Jadwalkan Konsultasi',
      subtitle: 'Pendampingan berkelanjutan',
      back: true,
      children: [
        Form(
          key: _form,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: spaced([
              const Label('Baduta'),
              DropdownButtonFormField<String>(
                initialValue: _childId,
                isExpanded: true,
                items: [
                  for (final r in rows)
                    DropdownMenuItem(
                      value: r.child.id,
                      child: Text('${r.child.name} • ${r.parentName}', overflow: TextOverflow.ellipsis),
                    ),
                ],
                onChanged: _editing != null ? null : (v) => setState(() => _childId = v),
              ),
              if (_kind != VisitKind.kontrol) ...[
                const Label('Jenis konsultasi'),
                DropdownButtonFormField<VisitKind>(
                  initialValue: _kind,
                  items: [
                    for (final k in [VisitKind.video, VisitKind.telepon]) DropdownMenuItem(value: k, child: Text(k.label)),
                  ],
                  onChanged: _editing != null ? null : (v) => setState(() => _kind = v!),
                ),
              ],
              const Label('Tanggal dan waktu'),
              ActionButton(dateLabel(_date), _chooseDate, secondary: true),
              ActionButton(timeLabel(_date), _chooseTime, secondary: true),
              const Label('Lokasi'),
              TextFormField(controller: _location, validator: requiredValue),
              const Label('Catatan'),
              TextFormField(controller: _note, maxLines: 3),
              ActionButton('Simpan jadwal', _save),
            ]),
          ),
        ),
        Text(
          'Jadwal tidak boleh di waktu yang sudah lewat dan perlu jeda minimal 30 menit dari sesi lain.',
          style: GwText.caption.copyWith(color: NakesColors.muted),
        ),
      ],
    );
  }
}

class ControlPage extends StatelessWidget {
  const ControlPage({super.key});
  @override
  Widget build(BuildContext context) => const NakesPage(
    title: 'Jadwal Kontrol',
    subtitle: 'Pemeriksaan dan tindak lanjut',
    back: true,
    children: [VisitList(controlsOnly: true)],
  );
}

/// Antrean panggilan: konsultasi video/telepon terjadwal terdekat, dan pesan orang tua yang menunggu jawaban.
class QueuePage extends ConsumerWidget {
  const QueuePage({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(currentUserProvider)!;
    final users = {for (final u in ref.watch(usersProvider)) u.id: u.name};
    final kids = ref.watch(childrenProvider);
    final names = {for (final c in kids) c.id: c.name};
    final now = DateTime.now();
    final calls =
        ref
            .watch(appointmentsProvider)
            .where(
              (a) =>
                  a.doctorId == me.id &&
                  a.kind.isConsultation &&
                  a.status == VisitStatus.terjadwal &&
                  a.date.isAfter(now.subtract(const Duration(hours: 1))),
            )
            .toList()
          ..sort((a, b) => a.date.compareTo(b.date));
    final waiting = ref
        .watch(consultProvider)
        .where((t) => t.doctorId == me.id && t.messages.isNotEmpty && t.messages.last.senderId == t.parentId)
        .toList();
    return NakesPage(
      title: 'Antrian Panggilan',
      subtitle: 'Permintaan konsultasi',
      back: true,
      children: [
        const Label('Panggilan terjadwal'),
        if (calls.isEmpty) const Panel(children: [Text('Belum ada panggilan terjadwal.')]),
        for (final a in calls)
          Panel(
            children: [
              Text(names[a.childId] ?? 'Anak', style: GwText.titleS),
              Text('${a.kind.label} • ${dateLabel(a.date)} • ${timeLabel(a.date)}'),
              if (a.note.isNotEmpty) Text(a.note, style: const TextStyle(color: NakesColors.muted)),
              if (a.kind != VisitKind.kontrol) ActionButton('Mulai ${a.kind.label.toLowerCase()}', () => startVisitCall(context, ref, a)),
              ActionButton(
                'Selesaikan & tambah catatan',
                () => openPage(context, NotesPage(childId: a.childId, visitId: a.id)),
                secondary: true,
              ),
            ],
          ),
        const Label('Pesan menunggu jawaban'),
        if (waiting.isEmpty) const Panel(children: [Text('Tidak ada pesan yang menunggu.')]),
        for (final t in waiting)
          () {
            final child = kids.where((c) => c.parentId == t.parentId).firstOrNull;
            return Panel(
              children: [
                Text(users[t.parentId] ?? 'Orang tua', style: GwText.titleS),
                Text(t.messages.last.text, maxLines: 2, overflow: TextOverflow.ellipsis),
                ActionButton('Balas pesan', () => openPage(context, NakesChatPage(threadId: t.id, childId: child?.id)), secondary: true),
                if (child != null) ActionButton('Atur jadwal panggilan', () => openPage(context, VisitForm(childId: child.id))),
              ],
            );
          }(),
      ],
    );
  }
}

/// Nakes memulai panggilan terjadwal: undangan dikirim ke chat orang tua dan ruang
/// Jitsi untuk jadwal ini dibuka (orang tua bergabung ke ruang yang sama).
Future<void> startVisitCall(BuildContext context, WidgetRef ref, Appointment a) async {
  final me = ref.read(currentUserProvider);
  final child = ref.read(childrenProvider).where((c) => c.id == a.childId).firstOrNull;
  if (me == null || child == null) return;
  try {
    final t = await ref.read(consultProvider.notifier).ensureThreadAsDoctor(doctor: me, parentId: child.parentId);
    if (!context.mounted) return;
    await startConsultCall(
      context,
      ref,
      me: me,
      threadId: t.id,
      video: a.kind == VisitKind.video,
      roomKey: a.id,
      label: '${a.kind.label} untuk ${child.name} dimulai',
    );
  } catch (e) {
    if (context.mounted) toast(context, errorText(e), error: true);
  }
}
