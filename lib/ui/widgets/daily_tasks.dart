import 'package:flutter/material.dart';

import '../theme/theme.dart';
import 'surfaces.dart';

/// Satu tugas harian di Beranda ("Hari ini untuk …").
class DailyTask {
  const DailyTask({required this.title, required this.subtitle, required this.done, this.actionLabel, this.onTap});

  final String title;
  final String subtitle;
  final bool done;

  /// Label tombol kecil di kanan (mis. "Catat"). Null → ikon panah.
  final String? actionLabel;
  final VoidCallback? onTap;
}

/// Kartu daftar tugas dengan bilah kemajuan bersegmen.
class DailyTaskCard extends StatelessWidget {
  const DailyTaskCard({super.key, required this.tasks});

  final List<DailyTask> tasks;

  @override
  Widget build(BuildContext context) {
    final done = tasks.where((t) => t.done).length;
    return LeafCard(
      padding: const EdgeInsets.fromLTRB(GwSpace.s4, GwSpace.s3 + 2, GwSpace.s4, GwSpace.s1),
      child: Column(children: [
        Semantics(
          label: '$done dari ${tasks.length} tugas selesai',
          child: Row(children: [
            for (var i = 0; i < tasks.length; i++) ...[
              if (i > 0) const SizedBox(width: GwSpace.s1),
              Expanded(
                child: AnimatedContainer(
                  duration: GwMotion.normal,
                  height: 4,
                  decoration: BoxDecoration(color: i < done ? GwColors.brand : GwColors.border, borderRadius: GwRadius.pill),
                ),
              ),
            ],
          ]),
        ),
        const SizedBox(height: GwSpace.s1 + 2),
        for (var i = 0; i < tasks.length; i++) _TaskRow(task: tasks[i], divider: i < tasks.length - 1),
      ]),
    );
  }
}

class _TaskRow extends StatelessWidget {
  const _TaskRow({required this.task, required this.divider});

  final DailyTask task;
  final bool divider;

  @override
  Widget build(BuildContext context) {
    final t = task;
    return InkWell(
      onTap: t.onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: GwSpace.s3),
        decoration: divider ? const BoxDecoration(border: Border(bottom: BorderSide(color: GwColors.border))) : null,
        child: Row(children: [
          AnimatedSwitcher(
            duration: GwMotion.normal,
            child: t.done
                ? const Icon(Icons.check_circle_outline_rounded, key: ValueKey(true), color: GwColors.brand, size: 24)
                : Container(
                    key: const ValueKey(false),
                    width: 22,
                    height: 22,
                    margin: const EdgeInsets.all(1),
                    decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: GwColors.borderStrong, width: 2)),
                  ),
          ),
          const SizedBox(width: GwSpace.s3),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(
                t.title,
                style: GwText.label.copyWith(
                  color: t.done ? GwColors.textMuted : GwColors.textPrimary,
                  decoration: t.done ? TextDecoration.lineThrough : null,
                  decorationColor: GwColors.textMuted,
                ),
              ),
              const SizedBox(height: 2),
              Text(t.subtitle, style: GwText.caption.copyWith(color: GwColors.textMuted)),
            ]),
          ),
          if (!t.done && t.onTap != null) ...[
            const SizedBox(width: GwSpace.s2),
            if (t.actionLabel != null)
              FilledButton.tonal(
                style: FilledButton.styleFrom(
                  backgroundColor: GwColors.brandSoft,
                  foregroundColor: GwColors.brand,
                  minimumSize: const Size(0, 40),
                  padding: const EdgeInsets.symmetric(horizontal: GwSpace.s4),
                ),
                onPressed: t.onTap,
                child: Text(t.actionLabel!),
              )
            else
              const Icon(Icons.chevron_right_rounded, color: GwColors.textMuted),
          ],
        ]),
      ),
    );
  }
}
