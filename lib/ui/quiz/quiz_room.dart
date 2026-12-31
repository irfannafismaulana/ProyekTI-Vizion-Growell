part of '../quiz_pages.dart';

// ---------------------------------------------------------------- Gabung ruang
class JoinRoomPage extends ConsumerStatefulWidget {
  const JoinRoomPage({super.key});
  @override
  ConsumerState<JoinRoomPage> createState() => _JoinRoomPageState();
}

class _JoinRoomPageState extends ConsumerState<JoinRoomPage> {
  final _code = TextEditingController();
  bool _busy = false;

  Future<void> _join() async {
    if (_busy) return;
    setState(() => _busy = true);
    final err = await ref.read(quizProvider.notifier).joinRoom(me: ref.read(currentUserProvider)!, code: _code.text);
    if (!mounted) return;
    setState(() => _busy = false);
    if (err != null) return showError(context, ArgumentError(err));
    context.pushReplacement('/quiz/room');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: GwColors.page,
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          _QuizHeader(title: 'Gabung Ruang', subtitle: 'Masukkan kode dari host ruang', onBack: () => popOrGo(context, '/quiz')),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _Card(
                  padding: const EdgeInsets.fromLTRB(18, 18, 18, 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'KODE RUANG',
                        style: TextStyle(color: GwColors.textMuted, fontSize: 12, fontWeight: FontWeight.w800, letterSpacing: 0.5),
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        controller: _code,
                        textCapitalization: TextCapitalization.characters,
                        maxLength: 6,
                        onSubmitted: (_) => _join(),
                        style: const TextStyle(fontSize: 28, letterSpacing: 6, fontWeight: FontWeight.w900, color: GwColors.brand),
                        decoration: InputDecoration(
                          hintText: 'ABC123',
                          hintStyle: const TextStyle(color: GwColors.brandTint, letterSpacing: 6),
                          filled: true,
                          fillColor: GwColors.page,
                          border: OutlineInputBorder(borderRadius: GwRadius.rLg, borderSide: BorderSide.none),
                        ),
                      ),
                      Text(
                        ref.watch(backendProvider) == null
                            ? 'Mode lokal: gunakan kode demo $demoRoomCode'
                            : 'Minta kode 6 karakter dari host. Ruang harus belum dimulai dan belum penuh.',
                        style: const TextStyle(color: GwColors.textMuted, fontSize: 12.5),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                _GradientButton(_busy ? 'Menggabungkan…' : 'Gabung Ruang', onPressed: _busy ? null : _join),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------- Ruang kuis
class QuizRoomPage extends ConsumerWidget {
  const QuizRoomPage({super.key});

  Future<void> _confirmExit(BuildContext context, WidgetRef ref) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Keluar dari kuis?'),
        content: const Text('Skor permainan ini tidak akan tersimpan.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Lanjut main')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Keluar')),
        ],
      ),
    );
    if (ok == true && context.mounted) _exit(context, ref);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(quizProvider);
    if (s == null) {
      return Scaffold(
        backgroundColor: GwColors.page,
        body: EmptyState(
          icon: Icons.sports_esports,
          text: 'Tidak ada ruang aktif.',
          action: FilledButton(onPressed: () => context.go('/app'), child: const Text('Kembali')),
        ),
      );
    }
    final playing = s.phase == QuizPhase.question || s.phase == QuizPhase.reveal;
    return PopScope(
      canPop: !playing,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) {
          _leaveAfterFrame(ref);
        } else {
          _confirmExit(context, ref);
        }
      },
      child: Scaffold(
        backgroundColor: GwColors.page,
        body: switch (s.phase) {
          QuizPhase.lobby => _Lobby(s: s),
          QuizPhase.question || QuizPhase.reveal => _Gameplay(s: s, onBack: () => _confirmExit(context, ref)),
          QuizPhase.finished => _Result(s: s),
        },
      ),
    );
  }
}

/// Tutup halaman ruang lalu bersihkan state kuis setelah frame.
void _exit(BuildContext context, WidgetRef ref) {
  _leaveAfterFrame(ref);
  if (context.canPop()) {
    Navigator.of(context).pop();
  } else {
    context.go('/app');
  }
}

// ---------------------------------------------------------------- 02/03 Lobi
class _Lobby extends ConsumerWidget {
  const _Lobby({required this.s});
  final QuizSession s;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final st = s.settings;
    void copy() {
      Clipboard.setData(ClipboardData(text: s.code));
      showInfo(context, 'Kode ruang ${s.code} disalin.');
    }

    return ListView(
      padding: EdgeInsets.zero,
      children: [
        _QuizHeader(
          title: 'Ruang Permainan',
          subtitle: '${_modeLabel(s.capacity)} • ${s.capacity == 2 ? 'Duel 1 lawan 1' : 'Battle bersama'}',
          progress: s.players.length / s.capacity,
          onBack: () => _exit(context, ref),
        ),
        Transform.translate(
          offset: const Offset(0, -18),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _Card(
                  padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'KODE RUANG',
                              style: TextStyle(color: GwColors.textMuted, fontSize: 11.5, fontWeight: FontWeight.w800, letterSpacing: 0.5),
                            ),
                            const SizedBox(height: 4),
                            // Label semantics: kode terbaca utuh oleh pembaca layar.
                            Semantics(
                              container: true,
                              label: 'Kode ruang ${s.code}',
                              child: ExcludeSemantics(
                                child: SelectableText(
                                  s.code,
                                  style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900, color: GwColors.brand, letterSpacing: 2),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          const _Tag('● RUANG AKTIF', fg: GwColors.normalFg, bg: GwColors.normalBg),
                          const SizedBox(height: 8),
                          TextButton(
                            style: TextButton.styleFrom(backgroundColor: GwColors.brandSoft, visualDensity: VisualDensity.compact),
                            onPressed: copy,
                            child: const Text('Salin', style: TextStyle(fontWeight: FontWeight.w700)),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Pemain bergabung',
                        style: TextStyle(fontWeight: FontWeight.w800, fontSize: 15.5, color: GwColors.textPrimary),
                      ),
                    ),
                    Text(
                      '${s.players.length} / ${s.capacity}',
                      style: const TextStyle(color: GwColors.textMuted, fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                for (var i = 0; i < s.capacity; i++)
                  if (i < s.players.length) _PlayerSlot(s: s, p: s.players[i], index: i) else const _EmptySlot(),
                if (!s.isFull)
                  Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(color: GwColors.brandSoft, borderRadius: GwRadius.rLg),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Ajak temanmu',
                          style: TextStyle(color: GwColors.brand, fontWeight: FontWeight.w800),
                        ),
                        const SizedBox(height: 2),
                        const Text('Bagikan kode ruang agar teman bisa bergabung.', style: TextStyle(color: GwColors.textSecondary, fontSize: 13)),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                              decoration: BoxDecoration(color: GwColors.surface, borderRadius: GwRadius.rMd),
                              child: Text(
                                s.code,
                                style: const TextStyle(color: GwColors.brand, fontWeight: FontWeight.w800),
                              ),
                            ),
                            const SizedBox(width: 8),
                            TextButton(
                              onPressed: copy,
                              child: const Text('Bagikan kode', style: TextStyle(fontWeight: FontWeight.w700)),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                const SizedBox(height: 4),
                if (s.iAmHost) ...[
                  _GradientButton(
                    'Mulai Quiz',
                    onPressed: s.isFull
                        ? () async {
                            final err = await ref.read(quizProvider.notifier).start();
                            if (err != null && context.mounted) showError(context, ArgumentError(err));
                          }
                        : null,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    s.isFull ? 'Semua pemain sudah siap' : 'Menunggu pemain lain bergabung…',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: GwColors.textMuted, fontSize: 12.5),
                  ),
                ] else
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2.5)),
                      const SizedBox(width: 10),
                      Text(
                        s.message ?? 'Menunggu host memulai…',
                        style: const TextStyle(color: GwColors.textMuted, fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                const SizedBox(height: 16),
                _FooterNote('${st.questionCount} soal • ${st.secondsPerQuestion} detik per pertanyaan • ${_diff(st.difficulty)} • Poin untuk jawaban benar'),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _PlayerSlot extends StatelessWidget {
  const _PlayerSlot({required this.s, required this.p, required this.index});
  final QuizSession s;
  final Player p;
  final int index;
  @override
  Widget build(BuildContext context) {
    final (fg, bg) = _colorOf(s, p);
    final role = p.id == s.hostId ? 'Host ruang' : 'Pemain ${index + 1}${p.isBot ? ' • bot' : ''}';
    return TweenAnimationBuilder<double>(
      key: ValueKey(p.id),
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 350),
      curve: Curves.easeOutBack,
      builder: (_, t, child) => Transform.scale(
        scale: 0.9 + 0.1 * t,
        child: Opacity(opacity: t.clamp(0.0, 1.0), child: child),
      ),
      child: _Card(
        border: p.id == s.meId ? GwColors.brand : null,
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
        child: Row(
          children: [
            _Letter(_shown(p).characters.first.toUpperCase(), fg: fg, bg: bg),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    p.id == s.meId ? '${_shown(p)} (kamu)' : _shown(p),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w800, color: GwColors.textPrimary),
                  ),
                  Text(role, style: const TextStyle(color: GwColors.textMuted, fontSize: 12.5)),
                ],
              ),
            ),
            const _Tag('Siap ✓', fg: GwColors.normalFg, bg: GwColors.normalBg),
          ],
        ),
      ),
    );
  }
}

class _EmptySlot extends StatelessWidget {
  const _EmptySlot();
  @override
  Widget build(BuildContext context) => Container(
    margin: const EdgeInsets.only(bottom: 12),
    padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
    decoration: BoxDecoration(
      borderRadius: GwRadius.rLg,
      border: Border.all(color: GwColors.borderStrong, width: 1.5),
      color: GwColors.surface.withValues(alpha: 0.5),
    ),
    child: const Row(
      children: [
        CircleAvatar(
          radius: 20,
          backgroundColor: GwColors.subtle,
          child: Icon(Icons.person_add_alt_1_rounded, color: GwColors.borderStrong, size: 20),
        ),
        SizedBox(width: 12),
        Text(
          'Menunggu pemain…',
          style: TextStyle(color: GwColors.textMuted, fontWeight: FontWeight.w600),
        ),
      ],
    ),
  );
}
