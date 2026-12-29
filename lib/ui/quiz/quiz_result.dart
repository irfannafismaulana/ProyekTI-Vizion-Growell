part of '../quiz_pages.dart';

// ---------------------------------------------------------------- 06 Hasil pertandingan
class _Result extends ConsumerWidget {
  const _Result({required this.s});
  final QuizSession s;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ranking = s.ranking;
    final winner = ranking.first;
    final myRank = ranking.indexWhere((p) => p.id == s.meId) + 1;
    final badges = ref.watch(badgesProvider)[s.meId] ?? const <String>{};
    final n = s.questions.length;
    return ListView(
      padding: EdgeInsets.zero,
      children: [
        const _QuizHeader(title: 'Hasil Pertandingan', subtitle: 'Satu langkah kecil untuk tumbuh sehat!', progress: 1),
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 18, 18, 28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0, end: 1),
                  duration: const Duration(milliseconds: 650),
                  curve: Curves.elasticOut,
                  builder: (_, t, child) => Transform.scale(scale: t, child: child),
                  child: Container(
                    width: 100,
                    height: 100,
                    decoration: const BoxDecoration(color: GwColors.waspadaBg, shape: BoxShape.circle),
                    alignment: Alignment.center,
                    child: const Text('🏆', style: TextStyle(fontSize: 52)),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                'Permainan selesai!',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900, color: GwColors.textPrimary),
              ),
              const SizedBox(height: 4),
              Text(
                myRank == 1 ? 'Hebat, kamu juara! Terus belajar tentang hidup sehat.' : 'Peringkatmu #$myRank. Terus belajar tentang hidup sehat.',
                textAlign: TextAlign.center,
                style: const TextStyle(color: GwColors.textMuted),
              ),
              const SizedBox(height: 18),
              _Card(
                color: GwColors.waspadaBg,
                padding: const EdgeInsets.fromLTRB(18, 14, 18, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        Expanded(
                          child: Text(
                            'PEMENANG',
                            style: TextStyle(color: GwColors.textMuted, fontSize: 11.5, fontWeight: FontWeight.w800, letterSpacing: 0.5),
                          ),
                        ),
                        _Tag('TOP PLAYER', fg: GwColors.waspadaFg, bg: GwColors.waspadaBg),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        _Letter(_shown(winner).characters.first.toUpperCase(), fg: GwColors.brand, bg: GwColors.brandSoft, size: 50),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                winner.id == s.meId ? '${_shown(winner)} (kamu)' : _shown(winner),
                                style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800, color: GwColors.textPrimary),
                              ),
                              Text('${winner.correct} jawaban benar', style: const TextStyle(color: GwColors.textMuted)),
                            ],
                          ),
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              '${winner.score}',
                              style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900, color: GwColors.brand),
                            ),
                            const Text('poin', style: TextStyle(color: GwColors.textMuted, fontSize: 12)),
                          ],
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const Padding(
                padding: EdgeInsets.only(top: 6, bottom: 10),
                child: Text(
                  'Peringkat pemain',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: GwColors.textPrimary),
                ),
              ),
              for (final (i, p) in ranking.indexed)
                _Card(
                  border: p.id == s.meId ? GwColors.brand : null,
                  padding: const EdgeInsets.fromLTRB(14, 12, 16, 12),
                  child: Row(
                    children: [
                      _Letter('${i + 1}', fg: _playerColors[i.clamp(0, 3)].$1, bg: _playerColors[i.clamp(0, 3)].$2, size: 30),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          p.id == s.meId ? '${_shown(p)} (kamu)' : _shown(p),
                          style: const TextStyle(fontWeight: FontWeight.w700, color: GwColors.textPrimary),
                        ),
                      ),
                      Text('${p.correct}/$n benar  ', style: const TextStyle(color: GwColors.textMuted, fontSize: 12.5)),
                      Text(
                        '${p.score} poin',
                        style: TextStyle(fontWeight: FontWeight.w800, color: _playerColors[i.clamp(0, 3)].$1),
                      ),
                    ],
                  ),
                ),
              if (badges.isNotEmpty) ...[
                const SizedBox(height: 4),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final b in badges)
                      _Tag(b.toUpperCase(), icon: _badgeInfo[b]?.$1 ?? Icons.military_tech, fg: GwColors.waspadaFg, bg: GwColors.waspadaBg),
                  ],
                ),
                const SizedBox(height: 12),
              ],
              _Card(
                padding: EdgeInsets.zero,
                child: Theme(
                  data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
                  child: ExpansionTile(
                    tilePadding: const EdgeInsets.symmetric(horizontal: 16),
                    leading: const Icon(Icons.menu_book_rounded, color: GwColors.brand),
                    title: const Text(
                      'Pembahasan soal',
                      style: TextStyle(fontWeight: FontWeight.w800, color: GwColors.textPrimary),
                    ),
                    subtitle: Text('${s.me.correct} dari $n jawabanmu benar', style: const TextStyle(fontSize: 12.5, color: GwColors.textMuted)),
                    childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                    expandedCrossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final (i, q) in s.questions.indexed)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(
                                i < s.myHistory.length && s.myHistory[i] ? Icons.check_circle_rounded : Icons.cancel_rounded,
                                size: 20,
                                color: i < s.myHistory.length && s.myHistory[i] ? GwColors.normalFg : GwColors.danger,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text('${i + 1}. ${q.text}', style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5)),
                                    Text(
                                      'Jawaban: ${q.options[q.answer]}',
                                      style: const TextStyle(color: GwColors.normalFg, fontWeight: FontWeight.w700, fontSize: 13),
                                    ),
                                    Text(q.explanation, style: const TextStyle(color: GwColors.textSecondary, fontSize: 12.5, height: 1.35)),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: _GradientButton(
                      'Main Lagi',
                      onPressed: () {
                        _leaveAfterFrame(ref);
                        context.pushReplacement('/quiz/create');
                      },
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: SizedBox(
                      height: 56,
                      child: OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          side: const BorderSide(color: GwColors.brand, width: 1.6),
                          shape: RoundedRectangleBorder(borderRadius: GwRadius.rLg),
                          backgroundColor: GwColors.surface,
                        ),
                        onPressed: () => _exit(context, ref),
                        child: const Text('Kembali', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              TextButton(onPressed: () => context.pushReplacement('/quiz/leaderboard'), child: const Text('Lihat leaderboard mingguan')),
              const Text(
                'Jawaban benar menambah poin. Semangat belajar!',
                textAlign: TextAlign.center,
                style: TextStyle(color: GwColors.textMuted, fontSize: 12),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// ---------------------------------------------------------------- Leaderboard
class LeaderboardPage extends ConsumerWidget {
  const LeaderboardPage({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(currentUserProvider)!;
    final lb = ref.watch(leaderboardProvider).entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    return Scaffold(
      backgroundColor: GwColors.page,
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          _QuizHeader(
            title: 'Leaderboard Mingguan',
            subtitle: 'Poin dari semua permainan minggu ini',
            onBack: context.canPop() ? () => context.pop() : () => context.go('/app'),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (lb.isEmpty) const EmptyState(icon: Icons.emoji_events_outlined, text: 'Belum ada skor minggu ini. Jadilah yang pertama!'),
                for (final (i, e) in lb.indexed)
                  _Card(
                    border: e.key == me.name ? GwColors.brand : null,
                    color: i == 0 ? GwColors.waspadaBg : GwColors.surface,
                    padding: const EdgeInsets.fromLTRB(14, 12, 16, 12),
                    child: Row(
                      children: [
                        _Letter('${i + 1}', fg: _playerColors[i.clamp(0, 3)].$1, bg: _playerColors[i.clamp(0, 3)].$2, size: 32),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            e.key + (e.key == me.name ? ' (kamu)' : ''),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.w700, color: GwColors.textPrimary),
                          ),
                        ),
                        if (i == 0) const Padding(padding: EdgeInsets.only(right: 6), child: Text('🏆')),
                        Text(
                          '${e.value} poin',
                          style: TextStyle(fontWeight: FontWeight.w800, color: _playerColors[i.clamp(0, 3)].$1),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
