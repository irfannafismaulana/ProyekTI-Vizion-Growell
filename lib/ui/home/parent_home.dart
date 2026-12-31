import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/nutrition.dart';
import '../../core/status.dart';
import '../../core/zscore.dart';
import '../../data/foods.dart';
import '../../models.dart';
import '../../state/providers.dart';
import '../common.dart';
import '../growth_pages.dart';
import '../home_pages.dart' show notificationsProvider;

// ---------------------------------------------------------------- Beranda orang tua (v2)
/// Urutan tetap (aturan tata letak): Header → Kartu ukuran → Hari ini →
/// Jadwal → Layanan lain. Informasi terpenting selalu di layar pertama.
class ParentHome extends ConsumerWidget {
  const ParentHome({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider)!;
    final kids = ref.watch(childrenProvider).where((c) => c.parentId == user.id).toList();
    final child = ref.watch(activeChildProvider);
    if (child == null) return const SizedBox.shrink();
    final appt = ref.watch(nextAppointmentProvider(child.id));
    final measures = ref.watch(childMeasurementsProvider(child.id));
    final now = DateTime.now();
    final todayFood = ref.watch(foodLogProvider).where((e) => e.childId == child.id && sameDay(e.date, now)).toList();
    final tasks = _dailyTasks(context, child, measures, todayFood);
    final done = tasks.where((t) => t.done).length;

    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(GwSpace.screen, GwSpace.s3, GwSpace.screen, GwSpace.s8),
        children: [
          _HomeHeader(user: user, notifCount: ref.watch(notificationsProvider).length),
          const SizedBox(height: GwSpace.s4),
          _ChildSwitcher(child: child, kids: kids),
          const SizedBox(height: GwSpace.s4),
          MeasurementCard(child: child),
          const SizedBox(height: GwSpace.s6),
          SectionHeader('Hari ini untuk ${child.name}', trailing: done == tasks.length ? 'Semua selesai' : '$done dari ${tasks.length} selesai'),
          DailyTaskCard(tasks: tasks),
          if (appt != null) ...[
            const SizedBox(height: GwSpace.s6),
            const SectionHeader('Jadwal berikutnya'),
            AppointmentBanner(appointment: appt),
          ],
          RecommendationCard(childId: child.id),
          const SizedBox(height: GwSpace.s4),
          GrowthSummaryCard(child: child),
          const SizedBox(height: GwSpace.s6),
          const SectionHeader('Layanan lain'),
          LeafCard(
            padding: EdgeInsets.zero,
            clip: true,
            child: Column(children: [
              _ServiceRow(Icons.alarm_rounded, 'Pengingat jadwal', 'Posyandu, imunisasi, vitamin, kontrol dokter',
                  () => context.push('/reminders')),
              _ServiceRow(Icons.forum_rounded, 'Asisten Ahli Gizi', 'Tanya seputar gizi & MPASI, dijawab AI', () => context.push('/assistant')),
              _ServiceRow(Icons.insights_rounded, 'Laporan Gizi Harian', 'Tren kalori, protein, karbo, lemak & serat',
                  () => context.push('/child/${child.id}/nutrition')),
              _ServiceRow(Icons.restaurant_menu_rounded, 'Rekomendasi Makanan', 'Menu MPASI sesuai usia ${child.name}',
                  () => context.push('/child/${child.id}/recipes')),
              _ServiceRow(Icons.sports_esports_rounded, 'Kuis Kesehatan', 'Main bareng, kumpulkan poin', () => context.push('/quiz')),
              _ServiceRow(Icons.menu_book_rounded, 'Artikel Edukasi', 'Bacaan singkat seputar gizi & stunting', () => context.push('/articles'),
                  divider: false),
            ]),
          ),
        ],
      ),
    );
  }
}

/// Tugas harian dihitung dari data nyata, bukan daftar statis:
/// ukur bulan ini, energi MPASI hari ini, dan protein hewani hari ini.
List<DailyTask> _dailyTasks(BuildContext context, Child child, List<Measurement> measures, List<FoodEntry> todayFood) {
  final now = DateTime.now();
  final last = measures.lastOrNull;
  final daysSince = last == null ? null : now.difference(last.date).inDays;
  final measured = daysSince != null && daysSince < 30;
  final tasks = <DailyTask>[
    DailyTask(
      title: measured ? 'Sudah diukur bulan ini' : 'Ukur tinggi & berat',
      subtitle: last == null
          ? 'Belum ada data, bisa dari hasil posyandu'
          : measured
              ? 'Terakhir ${fmtDate(last.date)}'
              : 'Terakhir diukur $daysSince hari lalu',
      done: measured,
      actionLabel: 'Catat',
      onTap: () => showMeasurementDialog(context, child),
    ),
  ];
  final target = mpasiEnergyTarget(child.ageMonths);
  if (target == null) {
    tasks.add(DailyTask(
      title: 'ASI eksklusif',
      subtitle: 'Usia di bawah 6 bulan: cukup ASI, belum perlu MPASI',
      done: false,
      onTap: () => context.push('/articles'),
    ));
    return tasks;
  }
  final kcal = totalOf(todayFood).kcal;
  final fed = kcal >= target;
  tasks.add(DailyTask(
    title: fed ? 'Makan hari ini tercukupi' : 'Catat makan hari ini',
    subtitle: '${kcal.round()} dari ${target.round()} kkal dari MPASI',
    done: fed,
    actionLabel: 'Catat',
    onTap: () => context.push('/child/${child.id}/food/manual'),
  ));
  final animal = todayFood.map((e) => foodById(e.foodId)).where((f) => f.animalProtein).toList();
  final ideas = proteinRecommendations().map((f) => f.name.toLowerCase()).join(', ');
  tasks.add(DailyTask(
    title: animal.isNotEmpty ? 'Protein hewani sudah masuk' : 'Tambahkan protein hewani',
    subtitle: animal.isNotEmpty ? animal.map((f) => f.name).toSet().join(', ') : 'Ide: $ideas',
    done: animal.isNotEmpty,
    onTap: () => context.push('/child/${child.id}/recipes'),
  ));
  return tasks;
}

/// Sapaan sesuai jam (WIB perangkat).
String greeting(DateTime now) => switch (now.hour) {
      >= 4 && < 11 => 'Selamat pagi',
      >= 11 && < 15 => 'Selamat siang',
      >= 15 && < 18 => 'Selamat sore',
      _ => 'Selamat malam',
    };

/// Kepala beranda: foto orang tua (ketuk = Pengaturan), sapaan + nama, notifikasi.
class _HomeHeader extends StatelessWidget {
  const _HomeHeader({required this.user, required this.notifCount});

  final AppUser user;
  final int notifCount;

  @override
  Widget build(BuildContext context) {
    final first = user.name.trim().split(RegExp(r'\s+')).first;
    return Row(children: [
      UserAvatar(user: user, size: 48, tooltip: 'Pengaturan', onTap: () => context.push('/settings')),
      const SizedBox(width: GwSpace.s3),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(greeting(DateTime.now()), style: GwText.caption.copyWith(color: GwColors.textMuted)),
          Text(first, maxLines: 1, overflow: TextOverflow.ellipsis, style: GwText.titleL.copyWith(color: GwColors.textPrimary)),
        ]),
      ),
      Badge(
        isLabelVisible: notifCount > 0,
        label: Text('$notifCount'),
        backgroundColor: GwColors.danger,
        child: IconCircle(Icons.notifications_none_rounded, tooltip: 'Notifikasi', onTap: () => context.push('/notifications')),
      ),
    ]);
  }
}

/// Anak yang sedang dipantau: foto (ketuk = ganti foto) + nama & umur (ketuk = ganti anak).
class _ChildSwitcher extends ConsumerWidget {
  const _ChildSwitcher({required this.child, required this.kids});

  final Child child;
  final List<Child> kids;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return LeafCard(
      small: true,
      padding: const EdgeInsets.symmetric(horizontal: GwSpace.s3, vertical: GwSpace.s3),
      child: Row(children: [
        ChildAvatar(
          child: child,
          size: 52,
          editBadge: true,
          tooltip: 'Ganti foto ${child.name}',
          onTap: () => changeChildPhoto(context, ref, child),
        ),
        const SizedBox(width: GwSpace.s3),
        Expanded(
          child: Semantics(
            button: true,
            label: 'Ganti anak',
            child: InkWell(
              borderRadius: GwRadius.rMd,
              onTap: () => _showChildPicker(context, ref, kids, child),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: GwSpace.s1),
                child: Row(children: [
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(child.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: GwText.titleM.copyWith(color: GwColors.textPrimary)),
                      Text('${fmtAge(child.ageDays)} · ${child.posyandu}',
                          maxLines: 1, overflow: TextOverflow.ellipsis, style: GwText.caption.copyWith(color: GwColors.textMuted)),
                    ]),
                  ),
                  if (kids.length > 1) Text('Ganti', style: GwText.label.copyWith(color: GwColors.brand)),
                  const Icon(Icons.expand_more_rounded, color: GwColors.brand),
                ]),
              ),
            ),
          ),
        ),
      ]),
    );
  }
}

void _showChildPicker(BuildContext context, WidgetRef ref, List<Child> kids, Child current) {
  showModalBottomSheet<void>(
    context: context,
    builder: (c) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(GwSpace.s3, 0, GwSpace.s3, GwSpace.s3),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(GwSpace.s2, 0, GwSpace.s2, GwSpace.s2),
            child: Text('Pilih anak', style: GwText.titleM.copyWith(color: GwColors.textPrimary)),
          ),
          for (final k in kids)
            ListTile(
              shape: const RoundedRectangleBorder(borderRadius: GwRadius.rMd),
              leading: ChildAvatar(child: k, size: 36),
              title: Text(k.name, style: GwText.label),
              subtitle: Text(fmtAge(k.ageDays), style: GwText.caption.copyWith(color: GwColors.textMuted)),
              trailing: k.id == current.id ? const Icon(Icons.check_rounded, color: GwColors.brand) : null,
              onTap: () {
                ref.read(selectedChildProvider.notifier).select(k.id);
                Navigator.pop(c);
              },
            ),
          ListTile(
            shape: const RoundedRectangleBorder(borderRadius: GwRadius.rMd),
            leading: const IconCircle(Icons.add_rounded, size: 36, background: GwColors.brandSoft, foreground: GwColors.brand, bordered: false),
            title: Text('Tambah anak', style: GwText.label.copyWith(color: GwColors.brand)),
            onTap: () {
              Navigator.pop(c);
              context.push('/child/new');
            },
          ),
        ]),
      ),
    ),
  );
}

/// Jadwal kontrol sebagai "tiket" (ER-1.4 pengingat).
class AppointmentBanner extends ConsumerWidget {
  const AppointmentBanner({super.key, required this.appointment});
  final Appointment appointment;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now = DateTime.now();
    final days = DateTime(appointment.date.year, appointment.date.month, appointment.date.day)
        .difference(DateTime(now.year, now.month, now.day))
        .inDays;
    final when = days == 0 ? 'Hari ini' : days == 1 ? 'Besok' : 'Dalam $days hari';
    final doctor = ref.watch(usersProvider).where((u) => u.id == appointment.doctorId).firstOrNull;
    final title = switch (appointment.kind) {
      VisitKind.kontrol => 'Kontrol ke dokter',
      VisitKind.video => 'Konsultasi video',
      VisitKind.telepon => 'Konsultasi telepon',
    };
    final place = appointment.location.trim();
    return Semantics(
      label: '$title pada ${fmtDmy(appointment.date)} pukul ${fmtTime(appointment.date)}',
      child: ScheduleTicket(
        date: appointment.date,
        title: title,
        subtitle: '${doctor?.name ?? 'Tenaga kesehatan'} · ${fmtTime(appointment.date)} WIB',
        note: appointment.kind != VisitKind.kontrol
            ? '$when · ketuk untuk bergabung'
            : (place.isEmpty ? when : '$when · $place'),
        onTap: appointment.kind != VisitKind.kontrol ? () => joinScheduledCall(appointment) : () => context.go('/app?tab=2'),
      ),
    );
  }
}

/// Rekomendasi gizi terbaru dari tenaga kesehatan (v0.7).
class RecommendationCard extends ConsumerWidget {
  const RecommendationCard({super.key, required this.childId});
  final String childId;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final r = ref.watch(latestRecommendationProvider(childId));
    if (r == null) return const SizedBox.shrink();
    final doc = ref.watch(usersProvider).where((u) => u.id == r.doctorId).firstOrNull;
    return Padding(
      padding: const EdgeInsets.only(top: GwSpace.s6),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SectionHeader('Rekomendasi gizi', trailing: fmtDate(r.date)),
        LeafCard(
          padding: const EdgeInsets.all(GwSpace.s4),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (doc != null)
              UserAvatar(user: doc, size: 40)
            else
              const IconCircle(Icons.restaurant_menu_rounded, background: GwColors.giziBg, foreground: GwColors.giziFg, bordered: false),
            const SizedBox(width: GwSpace.s3),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Dari ${doc?.name ?? 'tenaga kesehatan'}', style: GwText.label.copyWith(color: GwColors.textPrimary)),
                const SizedBox(height: GwSpace.s1),
                Text(r.body, style: GwText.bodyM.copyWith(color: GwColors.textSecondary)),
              ]),
            ),
          ]),
        ),
      ]),
    );
  }
}

/// Kartu ukuran terakhir: angka besar + perubahan, Pita Tumbuh TB/U, saran,
/// dan dua aksi. Menggantikan kartu status berwarna penuh versi lama.
class MeasurementCard extends ConsumerWidget {
  const MeasurementCard({super.key, required this.child});
  final Child child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ms = ref.watch(childMeasurementsProvider(child.id));
    if (child.ageDays > maxAgeDays) {
      return const NoticeCard(
        icon: Icons.info_outline,
        title: 'Di luar cakupan pemantauan',
        text: 'Usia anak di atas 24 bulan. Growell memantau baduta usia 0–24 bulan.',
      );
    }
    final last = ms.lastOrNull;
    if (last == null) {
      return LeafCard(
        padding: const EdgeInsets.all(GwSpace.s5),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('Belum ada data pertumbuhan', style: GwText.titleM.copyWith(color: GwColors.textPrimary)),
          const SizedBox(height: GwSpace.s2),
          Text('Catat berat dan panjang badan ${child.name} untuk melihat posisinya pada standar WHO.',
              style: GwText.bodyM.copyWith(color: GwColors.textSecondary)),
          const SizedBox(height: GwSpace.s4),
          FilledButton.icon(
            onPressed: () => showMeasurementDialog(context, child),
            icon: const Icon(Icons.straighten_rounded, size: 20),
            label: const Text('Catat Pertumbuhan'),
          ),
        ]),
      );
    }
    final prev = ms.length > 1 ? ms[ms.length - 2] : null;
    // Stunting → TB/U; gizi lebih/obesitas → BB/TB (lihat headlineIndicator).
    final ind = headlineIndicator(last.result);
    final byWeight = ind == Indicator.weightForHeight;
    final zH = byWeight ? last.result.zWeightForHeight! : last.result.zHeightForAge;
    final cls = classify(ind, zH);
    final info = statusOf(last.result);
    final advice = switch (info.status) {
      GrowthStatus.kurang => '${_cap(info.reasons.first)}. Segera periksakan ke Puskesmas dan tambah protein hewani setiap makan.',
      GrowthStatus.lebih => '${_cap(info.reasons.first)}. Konsultasikan pola makan dengan tenaga kesehatan.',
      GrowthStatus.waspada => '${_cap(info.reasons.first)}. Perbaiki asupan dan ukur ulang bulan depan.',
      GrowthStatus.normal => 'Sesuai standar WHO. Pertahankan pola makan dan timbang rutin setiap bulan.',
    };
    String? delta(double now, double? before, String unit) {
      if (before == null || prev == null) return null;
      final d = now - before;
      return '${d >= 0 ? '+' : '−'}${fmtNum(d.abs())} $unit sejak ${monthsShort[prev.date.month - 1]}';
    }

    return LeafCard(
      padding: const EdgeInsets.all(GwSpace.s5),
      onTap: () => context.push('/child/${child.id}'),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text('Ukuran terakhir · ${fmtDate(last.date)}', style: GwText.caption.copyWith(color: GwColors.textMuted))),
          StatusBadge(cls.label.split(' (').first, GwToneColors.fromLevel(cls.level)),
        ]),
        const SizedBox(height: GwSpace.s3),
        IntrinsicHeight(
          child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Expanded(child: _BigMetric(value: fmtNum(last.heightCm), unit: 'cm', delta: delta(last.heightCm, prev?.heightCm, 'cm'))),
            const VerticalDivider(width: GwSpace.s6),
            Expanded(child: _BigMetric(value: fmtNum(last.weightKg), unit: 'kg', delta: delta(last.weightKg, prev?.weightKg, 'kg'))),
          ]),
        ),
        const SizedBox(height: GwSpace.s4),
        Text(byWeight ? 'Berat menurut panjang badan (z-score WHO)' : 'Panjang menurut umur (z-score WHO)',
            style: GwText.caption.copyWith(color: GwColors.textMuted)),
        const SizedBox(height: GwSpace.s2),
        GrowthRuler(z: zH, valueLabel: fmtZ(zH), semanticsLabel: 'Z-score ${byWeight ? 'berat menurut panjang badan' : 'panjang menurut umur'} ${fmtZ(zH)}, ${cls.label}'),
        const SizedBox(height: GwSpace.s3),
        Text(advice, style: GwText.bodyM.copyWith(color: GwColors.textSecondary)),
        const SizedBox(height: GwSpace.s4),
        Row(children: [
          Expanded(child: FilledButton(onPressed: () => context.go('/app?tab=2'), child: const Text('Tanya dokter'))),
          const SizedBox(width: GwSpace.s2),
          Expanded(child: TextButton(onPressed: () => context.push('/child/${child.id}'), child: const Text('Lihat grafik'))),
        ]),
      ]),
    );
  }
}

String _cap(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

class _BigMetric extends StatelessWidget {
  const _BigMetric({required this.value, required this.unit, this.delta});

  final String value;
  final String unit;
  final String? delta;

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text.rich(TextSpan(children: [
          TextSpan(text: value, style: GwText.number.copyWith(color: GwColors.textPrimary)),
          TextSpan(text: ' $unit', style: GwText.bodyM.copyWith(color: GwColors.textMuted)),
        ])),
        if (delta != null)
          Text(delta!, style: GwText.caption.copyWith(color: delta!.startsWith('+') ? GwColors.normalFg : GwColors.textMuted)),
      ]);
}

class _ServiceRow extends StatelessWidget {
  const _ServiceRow(this.icon, this.title, this.subtitle, this.onTap, {this.divider = true});
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final bool divider;
  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: GwSpace.s4, vertical: GwSpace.s3),
          decoration: divider ? const BoxDecoration(border: Border(bottom: BorderSide(color: GwColors.border))) : null,
          child: Row(children: [
            IconCircle(icon, background: GwColors.brandSoft, foreground: GwColors.brand, bordered: false),
            const SizedBox(width: GwSpace.s3),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(title, style: GwText.label.copyWith(color: GwColors.textPrimary)),
                Text(subtitle, style: GwText.caption.copyWith(color: GwColors.textMuted)),
              ]),
            ),
            const Icon(Icons.chevron_right_rounded, color: GwColors.textMuted),
          ]),
        ),
      );
}
