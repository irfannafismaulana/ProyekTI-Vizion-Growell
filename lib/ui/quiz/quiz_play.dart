part of '../quiz_pages.dart';

// ---------------------------------------------------------------- 04/05 Gameplay (+ hasil per soal)
class _Gameplay extends ConsumerWidget {
  const _Gameplay({required this.s, required this.onBack});
  final QuizSession s;
  final VoidCallback onBack;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final q = s.current!;
    final reveal = s.phase == QuizPhase.reveal;
    final mine = s.me.answer;
    final total = s.questions.length;
    final answered = s.players.where((p) => p.answer != null).length;
    final left = s.secondsLeft.ceil();
    final urgent = !reveal && s.secondsLeft <= 5;
    final ok = mine == q.answer;
    return ListView(
      padding: EdgeInsets.zero,
      children: [
        _QuizHeader(
          title: 'Quiz berlangsung',
          subtitle: '${_modeLabel(s.capacity)} • ${q.category.label}',
          progress: (s.index + (reveal ? 1 : 0)) / total,
          onBack: onBack,
        ),
        Transform.translate(
          offset: const Offset(0, -18),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _Card(
                  padding: const EdgeInsets.fromLTRB(18, 12, 14, 12),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'PERTANYAAN',
                              style: TextStyle(color: GwColors.textMuted, fontSize: 11.5, fontWeight: FontWeight.w800, letterSpacing: 0.5),
                            ),
                            const SizedBox(height: 2),
                            Row(
                              children: [
                                Text(
                                  '${(s.index + 1).toString().padLeft(2, '0')} / ${total.toString().padLeft(2, '0')}',
                                  style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: GwColors.textPrimary),
                                ),
                                const SizedBox(width: 10),
                                Flexible(
                                  child: s.streak >= 2
                                      ? _Tag('🔥 ${s.streak}x BERUNTUN', fg: GwColors.waspadaFg, bg: GwColors.waspadaBg)
                                      : const _Tag('BONUS CEPAT', icon: Icons.star_rounded, fg: GwColors.waspadaFg, bg: GwColors.waspadaBg),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 250),
                        width: 54,
                        height: 54,
                        decoration: BoxDecoration(color: urgent ? GwColors.kurangBg : GwColors.waspadaBg, shape: BoxShape.circle),
                        alignment: Alignment.center,
                        child: Text(
                          reveal ? '✓' : '${left}s',
                          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: urgent ? GwColors.danger : GwColors.waspadaFg),
                        ),
                      ),
                    ],
                  ),
                ),
                GridView.count(
                  crossAxisCount: 2,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  mainAxisSpacing: 10,
                  crossAxisSpacing: 10,
                  childAspectRatio: 2.9,
                  padding: const EdgeInsets.only(bottom: 12),
                  children: [for (final p in s.players) _ScoreCard(s: s, p: p, reveal: reveal)],
                ),
                if (reveal) _RevealBanner(ok: ok, timeout: mine == null, points: s.me.lastPoints, streak: s.streak) else const SizedBox.shrink(),
                _Card(
                  padding: const EdgeInsets.fromLTRB(18, 16, 14, 16),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _Tag('${q.category.label.toUpperCase()} • ${_diff(q.difficulty).toUpperCase()}'),
                            const SizedBox(height: 10),
                            Text(
                              q.text,
                              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: GwColors.textPrimary, height: 1.35),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              reveal ? q.explanation : 'Pilih satu jawaban yang paling tepat.',
                              style: TextStyle(color: reveal ? GwColors.textSecondary : GwColors.textMuted, fontSize: 13, height: 1.4),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      const CircleAvatar(
                        radius: 20,
                        backgroundColor: GwColors.brandSoft,
                        child: Text('🥗', style: TextStyle(fontSize: 20)),
                      ),
                    ],
                  ),
                ),
                for (var i = 0; i < q.options.length; i++)
                  _Option(
                    index: i,
                    text: q.options[i],
                    state: reveal
                        ? (i == q.answer ? _OptState.correct : (i == mine ? _OptState.wrong : _OptState.dimmed))
                        : (mine == null ? _OptState.idle : (i == mine ? _OptState.selected : _OptState.dimmed)),
                    onTap: !reveal && mine == null ? () => ref.read(quizProvider.notifier).answer(i) : null,
                  ),
                const SizedBox(height: 4),
                Text(
                  reveal
                      ? (s.index + 1 >= total ? 'Hasil pertandingan segera tampil…' : 'Pertanyaan berikutnya segera dimulai…')
                      : (mine == null ? 'Jawab sebelum waktu habis!' : 'Jawaban terkunci • $answered/${s.players.length} pemain sudah menjawab'),
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: GwColors.textMuted, fontSize: 12.5),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _ScoreCard extends StatelessWidget {
  const _ScoreCard({required this.s, required this.p, required this.reveal});
  final QuizSession s;
  final Player p;
  final bool reveal;
  @override
  Widget build(BuildContext context) {
    final (fg, bg) = _colorOf(s, p);
    final done = p.answer != null;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: GwColors.surface,
        borderRadius: GwRadius.rLg,
        border: Border.all(color: p.id == s.meId ? GwColors.brand : GwColors.border, width: p.id == s.meId ? 1.6 : 1),
      ),
      child: Row(
        children: [
          _Letter(_shown(p).characters.first.toUpperCase(), fg: fg, bg: bg, size: 34),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  p.id == s.meId ? 'Kamu' : _shown(p),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13.5, color: GwColors.textPrimary),
                ),
                Text(
                  reveal && p.lastPoints > 0 ? '${p.score} poin (+${p.lastPoints})' : '${p.score} poin',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: GwColors.textMuted, fontSize: 12),
                ),
              ],
            ),
          ),
          Icon(done ? Icons.star_rounded : Icons.star_outline_rounded, color: done ? GwColors.warning : GwColors.borderStrong, size: 20),
        ],
      ),
    );
  }
}

class _RevealBanner extends StatelessWidget {
  const _RevealBanner({required this.ok, required this.timeout, required this.points, required this.streak});
  final bool ok;
  final bool timeout;
  final int points;
  final int streak;
  @override
  Widget build(BuildContext context) {
    final (fg, bg, icon, title) = ok
        ? (GwColors.normalFg, GwColors.normalBg, Icons.check_circle_rounded, 'Benar! +$points poin')
        : timeout
        ? (GwColors.textMuted, GwColors.subtle, Icons.timer_off_rounded, 'Waktu habis')
        : (GwColors.danger, GwColors.kurangBg, Icons.cancel_rounded, 'Belum tepat');
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.85, end: 1),
      duration: const Duration(milliseconds: 350),
      curve: Curves.easeOutBack,
      builder: (_, t, child) => Transform.scale(scale: t, child: child),
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(color: bg, borderRadius: GwRadius.rLg),
        child: Row(
          children: [
            Icon(icon, color: fg, size: 28),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                title,
                style: TextStyle(color: fg, fontWeight: FontWeight.w900, fontSize: 17),
              ),
            ),
            if (ok && streak >= 2)
              Text(
                '🔥 $streak beruntun',
                style: TextStyle(color: fg, fontWeight: FontWeight.w700),
              ),
          ],
        ),
      ),
    );
  }
}

enum _OptState { idle, selected, dimmed, correct, wrong }

class _Option extends StatelessWidget {
  const _Option({required this.index, required this.text, required this.state, this.onTap});
  final int index;
  final String text;
  final _OptState state;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) {
    final (border, fill, letterBg, letterFg, trailing) = switch (state) {
      _OptState.selected => (GwColors.brand, GwColors.surface, GwColors.brand, GwColors.surface, Icons.check_rounded),
      _OptState.correct => (GwColors.normalFg, GwColors.normalBg, GwColors.normalFg, GwColors.surface, Icons.check_circle_rounded),
      _OptState.wrong => (GwColors.danger, GwColors.kurangBg, GwColors.danger, GwColors.surface, Icons.cancel_rounded),
      _ => (GwColors.border, GwColors.surface, GwColors.brandSoft, GwColors.brand, null),
    };
    return AnimatedOpacity(
      duration: const Duration(milliseconds: 200),
      opacity: state == _OptState.dimmed ? 0.5 : 1,
      child: _Card(
        color: fill,
        border: state == _OptState.idle || state == _OptState.dimmed ? null : border,
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
        onTap: onTap,
        child: Row(
          children: [
            _Letter(String.fromCharCode(65 + index), fg: letterFg, bg: letterBg, size: 34),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                text,
                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15.5, color: GwColors.textPrimary),
              ),
            ),
            if (trailing != null)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(color: border.withValues(alpha: 0.12), borderRadius: GwRadius.rMd),
                child: Icon(trailing, color: border, size: 20),
              ),
          ],
        ),
      ),
    );
  }
}
