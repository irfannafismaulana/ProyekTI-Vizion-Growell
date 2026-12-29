part of '../quiz_pages.dart';

// ---------------------------------------------------------------- 01 Pilih mode (beranda kuis)
/// Lencana yang bisa diraih (aturan di BadgesNotifier.recordGame).
const _badgeInfo = <String, (IconData, String)>{
  'Jagoan Gizi': (Icons.restaurant_rounded, '≥ 80% jawaban benar'),
  'Sahabat Posyandu': (Icons.favorite_rounded, 'Main kuis 3 kali'),
  'Kilat': (Icons.bolt_rounded, 'Rata-rata ≤ 5 detik'),
};

class QuizHome extends ConsumerStatefulWidget {
  const QuizHome({super.key});
  @override
  ConsumerState<QuizHome> createState() => _QuizHomeState();
}

class _QuizHomeState extends ConsumerState<QuizHome> {
  int _capacity = 2;
  Difficulty _difficulty = Difficulty.sedang;
  QuizCategory _category = QuizCategory.campuran;
  double _count = 10;
  double _seconds = 15;

  bool _busy = false;

  Future<void> _create({bool practice = false}) async {
    if (_busy) return;
    setState(() => _busy = true);
    final err = await ref
        .read(quizProvider.notifier)
        .createRoom(
          me: ref.read(currentUserProvider)!,
          settings: QuizSettings(difficulty: _difficulty, category: _category, questionCount: _count.round(), secondsPerQuestion: _seconds.round()),
          capacity: _capacity,
          practice: practice,
        );
    if (!mounted) return;
    setState(() => _busy = false);
    if (err != null) return showError(context, ArgumentError(err));
    context.push('/quiz/room');
  }

  Widget _modeCard(int capacity, String title, String sub, String tag, Color tagFg, Color tagBg, Widget art) {
    final sel = _capacity == capacity;
    return Expanded(
      child: _Card(
        margin: EdgeInsets.zero,
        border: sel ? GwColors.brand : null,
        padding: const EdgeInsets.fromLTRB(10, 18, 10, 12),
        onTap: () => setState(() => _capacity = capacity),
        child: Column(
          children: [
            art,
            const SizedBox(height: 12),
            Text(
              title,
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: GwColors.textPrimary),
            ),
            const SizedBox(height: 4),
            Text(sub, style: const TextStyle(color: GwColors.textMuted, fontSize: 13)),
            const SizedBox(height: 10),
            _Tag(tag, fg: tagFg, bg: tagBg),
          ],
        ),
      ),
    );
  }

  Widget _dot(Color c) => Container(
    width: 15,
    height: 15,
    decoration: BoxDecoration(color: c, shape: BoxShape.circle),
  );

  @override
  Widget build(BuildContext context) {
    final me = ref.watch(currentUserProvider)!;
    final lb = ref.watch(leaderboardProvider).entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    final rank = lb.indexWhere((e) => e.key == me.name);
    final badges = ref.watch(badgesProvider)[me.id] ?? const <String>{};
    final live = ref.watch(backendProvider) != null;
    return Scaffold(
      backgroundColor: GwColors.page,
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          _QuizHeader(title: 'Quiz Growell', subtitle: 'Belajar sehat, main bareng teman!', onBack: context.canPop() ? () => context.pop() : null),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 84,
                    height: 84,
                    decoration: const BoxDecoration(
                      color: GwColors.surface,
                      shape: BoxShape.circle,
                      boxShadow: GwShadow.soft,
                    ),
                    alignment: Alignment.center,
                    child: const Text('🥗', style: TextStyle(fontSize: 40)),
                  ),
                ),
                const SizedBox(height: 14),
                const Text(
                  'Ayo tantang temanmu!',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 26, fontWeight: FontWeight.w900, color: GwColors.textPrimary),
                ),
                const SizedBox(height: 6),
                const Text(
                  'Jawab kuis seputar gizi dan tumbuh kembang',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: GwColors.textMuted),
                ),
                const SizedBox(height: 22),
                const Text(
                  'Pilih jumlah pemain',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: GwColors.textPrimary),
                ),
                const SizedBox(height: 10),
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _modeCard(
                        2,
                        '2 Pemain',
                        'Duel 1 lawan 1',
                        'DUEL CEPAT',
                        GwColors.brand,
                        GwColors.brandSoft,
                        const CircleAvatar(
                          radius: 30,
                          backgroundColor: GwColors.brandSoft,
                          child: Icon(Icons.people_alt_rounded, color: GwColors.brand, size: 32),
                        ),
                      ),
                      const SizedBox(width: 12),
                      _modeCard(
                        4,
                        '4 Pemain',
                        'Battle 4 orang',
                        'PALING RAMAI',
                        GwColors.normalFg,
                        GwColors.normalBg,
                        CircleAvatar(
                          radius: 30,
                          backgroundColor: GwColors.brandSoft,
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Row(mainAxisSize: MainAxisSize.min, children: [_dot(GwColors.brand), const SizedBox(width: 7), _dot(GwColors.brandTint)]),
                              const SizedBox(height: 7),
                              Row(mainAxisSize: MainAxisSize.min, children: [_dot(GwColors.ukurFg), const SizedBox(width: 7), _dot(GwColors.normalFg)]),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                _Card(
                  padding: const EdgeInsets.fromLTRB(18, 16, 18, 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Cara bermain',
                        style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15.5, color: GwColors.textPrimary),
                      ),
                      const SizedBox(height: 10),
                      for (final (i, t) in [
                        'Pilih mode dan buat atau gabung ruang',
                        'Jawab ${_count.round()} pertanyaan sebelum waktu habis',
                        'Jawaban benar & cepat = poin lebih banyak',
                      ].indexed)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Row(
                            children: [
                              _Letter('${i + 1}', fg: GwColors.brand, bg: GwColors.brandSoft, size: 24),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(t, style: const TextStyle(color: GwColors.textSecondary, fontSize: 13.5)),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
                _Card(
                  padding: EdgeInsets.zero,
                  child: Theme(
                    data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
                    child: ExpansionTile(
                      tilePadding: const EdgeInsets.symmetric(horizontal: 18),
                      childrenPadding: const EdgeInsets.fromLTRB(18, 0, 18, 14),
                      leading: const Icon(Icons.tune_rounded, color: GwColors.brand),
                      title: const Text(
                        'Pengaturan ruang',
                        style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: GwColors.textPrimary),
                      ),
                      subtitle: Text(
                        '${_diff(_difficulty)} • ${_category.label} • ${_count.round()} soal • ${_seconds.round()} detik',
                        style: const TextStyle(fontSize: 12.5, color: GwColors.textMuted),
                      ),
                      expandedCrossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          children: [
                            for (final d in Difficulty.values)
                              ChoiceChip(label: Text(_diff(d)), selected: _difficulty == d, onSelected: (_) => setState(() => _difficulty = d)),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          children: [
                            for (final c in QuizCategory.values)
                              ChoiceChip(label: Text(c.label), selected: _category == c, onSelected: (_) => setState(() => _category = c)),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text('Jumlah soal: ${_count.round()}', style: const TextStyle(fontWeight: FontWeight.w600)),
                        Slider(value: _count, min: 5, max: 20, divisions: 15, onChanged: (v) => setState(() => _count = v)),
                        Text('Waktu per soal: ${_seconds.round()} detik', style: const TextStyle(fontWeight: FontWeight.w600)),
                        Slider(value: _seconds, min: 10, max: 30, divisions: 20, onChanged: (v) => setState(() => _seconds = v)),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                _GradientButton(_busy ? 'Membuat ruang…' : 'Buat Ruang', onPressed: _busy ? null : () => _create()),
                const SizedBox(height: 6),
                TextButton(
                  onPressed: () => context.push('/quiz/join'),
                  child: const Text('Sudah punya kode ruang? Gabung ruang', style: TextStyle(fontWeight: FontWeight.w700)),
                ),
                if (live)
                  TextButton.icon(
                    onPressed: _busy ? null : () => _create(practice: true),
                    icon: const Icon(Icons.smart_toy_outlined, size: 18),
                    label: const Text('Latihan dengan bot (tidak masuk papan skor)'),
                  )
                else
                  const Text(
                    'Mode lokal: lawan adalah bot.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: GwColors.textMuted, fontSize: 12.5),
                  ),
                const SizedBox(height: 8),
                _Card(
                  onTap: () => context.push('/quiz/leaderboard'),
                  padding: const EdgeInsets.fromLTRB(16, 14, 10, 14),
                  child: Row(
                    children: [
                      const CircleAvatar(
                        radius: 20,
                        backgroundColor: GwColors.waspadaBg,
                        child: Icon(Icons.emoji_events_rounded, color: GwColors.warning),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Leaderboard mingguan',
                              style: TextStyle(fontWeight: FontWeight.w800, color: GwColors.textPrimary),
                            ),
                            Text(
                              rank >= 0 ? 'Peringkatmu #${rank + 1} • ${lb[rank].value} poin' : 'Main untuk masuk peringkat minggu ini',
                              style: const TextStyle(color: GwColors.textMuted, fontSize: 13),
                            ),
                          ],
                        ),
                      ),
                      const Icon(Icons.chevron_right, color: GwColors.textMuted),
                    ],
                  ),
                ),
                Row(
                  children: [
                    for (final e in _badgeInfo.entries) ...[
                      Expanded(
                        child: Tooltip(
                          message: e.value.$2,
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
                            decoration: BoxDecoration(
                              color: badges.contains(e.key) ? GwColors.waspadaBg : GwColors.surface,
                              borderRadius: GwRadius.rLg,
                              border: Border.all(color: badges.contains(e.key) ? GwColors.star : GwColors.border),
                            ),
                            child: Column(
                              children: [
                                Icon(
                                  badges.contains(e.key) ? e.value.$1 : Icons.lock_outline,
                                  color: badges.contains(e.key) ? GwColors.warning : GwColors.textMuted,
                                  size: 22,
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  e.key,
                                  textAlign: TextAlign.center,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: badges.contains(e.key) ? GwColors.textPrimary : GwColors.textMuted),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      if (e.key != _badgeInfo.keys.last) const SizedBox(width: 8),
                    ],
                  ],
                ),
                const SizedBox(height: 16),
                const _FooterNote('Kuis edukatif • Tidak menggantikan saran tenaga kesehatan'),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Rute lama `/quiz/create` (tombol "Main" di beranda remaja) memakai layar pilih mode yang sama.
class CreateRoomPage extends StatelessWidget {
  const CreateRoomPage({super.key});
  @override
  Widget build(BuildContext context) => const QuizHome();
}
