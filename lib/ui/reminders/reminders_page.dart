import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart' show PendingNotificationRequest;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../state/providers.dart';
import '../../state/reminders.dart';
import '../common.dart';

const _types = ['Posyandu', 'Imunisasi', 'Vitamin', 'Kontrol dokter'];

/// Atur pengingat jadwal (TC-13). Urutan: jenis → waktu → simpan → daftar aktif.
class RemindersPage extends ConsumerStatefulWidget {
  const RemindersPage({super.key});
  @override
  ConsumerState<RemindersPage> createState() => _RemindersPageState();
}

class _RemindersPageState extends ConsumerState<RemindersPage> {
  String _type = _types.first;
  DateTime? _when;
  List<PendingNotificationRequest> _pending = const [];
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    if (!ReminderService.supported) return;
    try {
      final list = await ReminderService.instance.pending();
      if (mounted) setState(() => _pending = list);
    } catch (_) {
      // Daftar hanya pelengkap; gagal membaca tidak menghalangi membuat pengingat.
    }
  }

  void _quick(Duration d) => setState(() => _when = DateTime.now().add(d));

  void _tomorrowMorning() {
    final n = DateTime.now().add(const Duration(days: 1));
    setState(() => _when = DateTime(n.year, n.month, n.day, 8));
  }

  Future<void> _pick() async {
    final now = DateTime.now();
    final d = await showDatePicker(context: context, firstDate: now, lastDate: now.add(const Duration(days: 365)), initialDate: _when ?? now);
    if (d == null || !mounted) return;
    final t = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(_when ?? now.add(const Duration(minutes: 5))));
    if (t == null) return;
    setState(() => _when = DateTime(d.year, d.month, d.day, t.hour, t.minute));
  }

  Future<void> _save() async {
    final when = _when;
    if (when == null) return;
    if (!when.isAfter(DateTime.now())) {
      showError(context, ArgumentError('Waktu pengingat sudah lewat. Pilih waktu yang akan datang.'));
      return;
    }
    final child = ref.read(activeChildProvider);
    final who = child == null ? '' : ' untuk ${child.name}';
    setState(() => _saving = true);
    try {
      final exact = await ReminderService.instance.schedule(
        id: DateTime.now().millisecondsSinceEpoch % 0x7FFFFFFF,
        title: 'Pengingat $_type',
        body: '$_type$who pukul ${fmtTime(when)}. Jangan lupa bawa buku KIA.',
        when: when,
      );
      if (!mounted) return;
      showInfo(
        context,
        exact
            ? 'Pengingat dijadwalkan ${fmtDate(when)} ${fmtTime(when)}.'
            : 'Pengingat dijadwalkan, tetapi izin "Alarm & pengingat" belum aktif sehingga bisa terlambat beberapa menit.',
      );
      setState(() => _when = null);
      await _reload();
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _delete(PendingNotificationRequest r) async {
    await ReminderService.instance.cancel(r.id);
    await _reload();
  }

  @override
  Widget build(BuildContext context) {
    final when = _when;
    return Scaffold(
      appBar: AppBar(title: const Text('Pengingat jadwal')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(GwSpace.screen, GwSpace.s1, GwSpace.screen, GwSpace.s8),
        children: [
          if (!ReminderService.supported) ...[
            const NoticeCard(
              icon: Icons.info_outline,
              title: 'Hanya di aplikasi Android',
              text: 'Pengingat terjadwal memakai notifikasi HP sehingga tetap muncul walau aplikasi ditutup. '
                  'Pasang APK Growell di Android untuk memakainya.',
            ),
            const SizedBox(height: GwSpace.s4),
          ],
          const SectionHeader('Jenis pengingat'),
          Wrap(spacing: GwSpace.s2, runSpacing: GwSpace.s2, children: [
            for (final t in _types)
              ChoiceChip(label: Text(t), selected: _type == t, showCheckmark: false, onSelected: (_) => setState(() => _type = t)),
          ]),
          const SizedBox(height: GwSpace.s6),
          const SectionHeader('Waktu'),
          Wrap(spacing: GwSpace.s2, runSpacing: GwSpace.s2, children: [
            ActionChip(label: const Text('5 menit lagi'), onPressed: () => _quick(const Duration(minutes: 5))),
            ActionChip(label: const Text('1 jam lagi'), onPressed: () => _quick(const Duration(hours: 1))),
            ActionChip(label: const Text('Besok 08.00'), onPressed: _tomorrowMorning),
            ActionChip(avatar: const Icon(Icons.event_rounded, size: 18), label: const Text('Pilih tanggal & jam'), onPressed: _pick),
          ]),
          const SizedBox(height: GwSpace.s3),
          LeafCard(
            small: true,
            child: Row(children: [
              const IconCircle(Icons.alarm_rounded, background: GwColors.brandSoft, foreground: GwColors.brand, bordered: false),
              const SizedBox(width: GwSpace.s3),
              Expanded(
                child: Text(
                  when == null ? 'Belum memilih waktu' : '$_type · ${fmtDate(when)} pukul ${fmtTime(when)}',
                  style: GwText.label.copyWith(color: when == null ? GwColors.textMuted : GwColors.textPrimary),
                ),
              ),
            ]),
          ),
          const SizedBox(height: GwSpace.s4),
          PrimaryButton(
            _saving ? 'Menyimpan…' : 'Simpan pengingat',
            icon: Icons.notifications_active_outlined,
            onPressed: when == null || _saving || !ReminderService.supported ? null : _save,
          ),
          const SizedBox(height: GwSpace.s6),
          SectionHeader('Pengingat aktif', trailing: '${_pending.length}'),
          if (_pending.isEmpty)
            Text('Belum ada pengingat terjadwal.', style: GwText.bodyM.copyWith(color: GwColors.textMuted))
          else
            LeafCard(
              padding: EdgeInsets.zero,
              clip: true,
              child: Column(children: [
                for (final r in _pending)
                  ListTile(
                    leading: const Icon(Icons.alarm_rounded, color: GwColors.brand),
                    title: Text(r.title ?? 'Pengingat', style: GwText.label),
                    subtitle: Text(r.body ?? '', style: GwText.caption.copyWith(color: GwColors.textMuted)),
                    trailing: IconButton(
                      tooltip: 'Hapus pengingat',
                      icon: const Icon(Icons.delete_outline_rounded),
                      onPressed: () => _delete(r),
                    ),
                  ),
              ]),
            ),
        ],
      ),
    );
  }
}
