import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../data/content.dart';
import '../../models.dart';
import '../../state/providers.dart';
import '../../util/download.dart';
import '../common.dart';

/// Artikel edukasi v2: daftar dengan kategori + sampul ilustrasi, dan halaman
/// baca dengan subjudul, poin, kotak sorotan, serta daftar sumber.

bool _forRole(Set<Role> audience, Role role) => role == Role.parent || role == Role.teen ? audience.contains(role) : true;

/// Ikon dan warna tiap kategori (token v2).
({IconData icon, Color bg, Color fg}) categoryStyle(String category) => switch (category) {
      'Stunting' => (icon: Icons.height_rounded, bg: GwColors.brandTint, fg: GwColors.brandStrong),
      'ASI & MPASI' => (icon: Icons.restaurant_rounded, bg: GwColors.giziBg, fg: GwColors.giziFg),
      'Remaja' => (icon: Icons.school_rounded, bg: GwColors.ukurBg, fg: GwColors.ukurFg),
      'Pemantauan' => (icon: Icons.monitor_heart_outlined, bg: GwColors.infoBg, fg: GwColors.infoFg),
      'Imunisasi' => (icon: Icons.vaccines_outlined, bg: GwColors.normalBg, fg: GwColors.normalFg),
      'Kebersihan' => (icon: Icons.clean_hands_outlined, bg: GwColors.brandSoft, fg: GwColors.brand),
      'Kesehatan Ibu' => (icon: Icons.pregnant_woman_rounded, bg: GwColors.kurangBg, fg: GwColors.kurangFg),
      _ => (icon: Icons.article_outlined, bg: GwColors.brandTint, fg: GwColors.brand),
    };

/// Sampul artikel; bila belum ada ilustrasi, tampil ikon kategori.
class ArticleCover extends StatelessWidget {
  const ArticleCover({super.key, required this.article, this.iconSize = 32});
  final Article article;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    final st = categoryStyle(article.category);
    final fallback = ColoredBox(color: st.bg, child: Center(child: Icon(st.icon, color: st.fg, size: iconSize)));
    final cover = article.cover;
    if (cover == null) return fallback;
    return ColoredBox(
      color: GwColors.page,
      child: Image.asset(cover, fit: BoxFit.cover, errorBuilder: (_, _, _) => fallback, semanticLabel: article.title),
    );
  }
}

class _CategoryTag extends StatelessWidget {
  const _CategoryTag(this.category);
  final String category;
  @override
  Widget build(BuildContext context) {
    final st = categoryStyle(category);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: GwSpace.s2, vertical: 2),
      decoration: BoxDecoration(color: st.bg, borderRadius: GwRadius.pill),
      child: Text(category, style: GwText.caption.copyWith(color: st.fg, fontWeight: FontWeight.w700)),
    );
  }
}

// ---------------------------------------------------------------- Daftar
class EducationPage extends ConsumerStatefulWidget {
  const EducationPage({super.key});
  @override
  ConsumerState<EducationPage> createState() => _EducationPageState();
}

class _EducationPageState extends ConsumerState<EducationPage> {
  static const _saved = 'Tersimpan';
  String _query = '';
  String? _category;

  @override
  Widget build(BuildContext context) {
    final role = ref.watch(currentUserProvider)!.role;
    final saved = ref.watch(bookmarksProvider);
    final mine = articles.where((a) => _forRole(a.audience, role)).toList();
    final categories = <String>{for (final a in mine) a.category};
    final q = _query.toLowerCase();
    final arts = mine
        .where((a) => q.isEmpty || a.title.toLowerCase().contains(q) || a.summary.toLowerCase().contains(q))
        .where((a) => _category == null || (_category == _saved ? saved.contains(a.id) : a.category == _category))
        .toList();
    final featured = q.isEmpty && _category == null && arts.isNotEmpty ? arts.first : null;

    Widget chip(String label, String? value) => Padding(
          padding: const EdgeInsets.only(right: GwSpace.s2),
          child: ChoiceChip(
            label: Text(label),
            selected: _category == value,
            onSelected: (_) => setState(() => _category = value),
          ),
        );

    return Scaffold(
      backgroundColor: GwColors.page,
      appBar: AppBar(title: const Text('Artikel Edukasi')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(GwSpace.screen, GwSpace.s2, GwSpace.screen, GwSpace.s8),
        children: [
          TextField(
            decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Cari artikel'),
            onChanged: (v) => setState(() => _query = v.trim()),
          ),
          GwSpace.gapMd,
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(children: [
              chip('Semua', null),
              for (final c in categories) chip(c, c),
              chip(_saved, _saved),
            ]),
          ),
          GwSpace.gapLg,
          if (arts.isEmpty)
            EmptyState(
              icon: _category == _saved ? Icons.bookmark_border : Icons.search_off,
              text: _category == _saved ? 'Belum ada artikel tersimpan.' : 'Artikel tidak ditemukan. Coba kata kunci lain.',
            ),
          if (featured != null) ...[
            _FeaturedCard(article: featured),
            GwSpace.gapLg,
            const SectionHeader('Bacaan lainnya'),
            GwSpace.gapSm,
          ],
          for (final a in arts)
            if (a != featured) ArticleTile(article: a),
        ],
      ),
    );
  }
}

class _FeaturedCard extends StatelessWidget {
  const _FeaturedCard({required this.article});
  final Article article;
  @override
  Widget build(BuildContext context) => Material(
        color: GwColors.surface,
        borderRadius: GwRadius.leaf,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => context.push('/article/${article.id}'),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            AspectRatio(aspectRatio: 3 / 2, child: ArticleCover(article: article, iconSize: 56)),
            Padding(
              padding: const EdgeInsets.all(GwSpace.s4),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  _CategoryTag(article.category),
                  GwSpace.gapSm,
                  Text('${article.minutes} menit baca', style: GwText.caption.copyWith(color: GwColors.textMuted)),
                ]),
                GwSpace.gapSm,
                Text(article.title, style: GwText.titleL.copyWith(color: GwColors.textPrimary)),
                GwSpace.gapXs,
                Text(article.summary, style: GwText.bodyM.copyWith(color: GwColors.textSecondary)),
              ]),
            ),
          ]),
        ),
      );
}

class ArticleTile extends ConsumerWidget {
  const ArticleTile({super.key, required this.article});
  final Article article;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final saved = ref.watch(bookmarksProvider).contains(article.id);
    return Padding(
      padding: const EdgeInsets.only(bottom: GwSpace.s3),
      child: Material(
        color: GwColors.surface,
        borderRadius: GwRadius.leafSm,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => context.push('/article/${article.id}'),
          child: Padding(
            padding: const EdgeInsets.all(GwSpace.s3),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              ClipRRect(
                borderRadius: GwRadius.rLg,
                child: SizedBox(width: 84, height: 84, child: ArticleCover(article: article, iconSize: 30)),
              ),
              GwSpace.gapMd,
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  _CategoryTag(article.category),
                  GwSpace.gapXs,
                  Text(article.title, style: GwText.titleS.copyWith(color: GwColors.textPrimary)),
                  GwSpace.gapXs,
                  Text('${article.minutes} menit baca', style: GwText.caption.copyWith(color: GwColors.textMuted)),
                ]),
              ),
              Icon(saved ? Icons.bookmark : Icons.bookmark_border, color: saved ? GwColors.brand : GwColors.textMuted),
            ]),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------- Baca
class ArticlePage extends ConsumerWidget {
  const ArticlePage({super.key, required this.articleId});
  final String articleId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final a = articles.firstWhere((x) => x.id == articleId);
    final saved = ref.watch(bookmarksProvider).contains(a.id);
    final role = ref.watch(currentUserProvider)?.role;
    final related = articles
        .where((x) => x.id != a.id && x.category == a.category && (role == null || _forRole(x.audience, role)))
        .take(2)
        .toList();
    final share = '${a.title} — ${a.summary} (Growell)';
    return Scaffold(
      backgroundColor: GwColors.page,
      appBar: AppBar(
        title: const Text('Artikel'),
        actions: [
          IconButton(
            tooltip: saved ? 'Hapus dari simpanan' : 'Simpan',
            icon: Icon(saved ? Icons.bookmark : Icons.bookmark_border),
            onPressed: () => ref.read(bookmarksProvider.notifier).toggle(a.id),
          ),
          IconButton(
            tooltip: 'Bagikan',
            icon: const Icon(Icons.share_outlined),
            onPressed: () async {
              final ok = await shareText(a.title, share);
              if (!ok) await Clipboard.setData(ClipboardData(text: share));
              if (context.mounted) showInfo(context, 'Ringkasan artikel siap dibagikan ke WhatsApp/Instagram.');
            },
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(GwSpace.screen, GwSpace.s2, GwSpace.screen, GwSpace.s10),
        children: [
          ClipRRect(
            borderRadius: GwRadius.leaf,
            child: AspectRatio(aspectRatio: 3 / 2, child: ArticleCover(article: a, iconSize: 64)),
          ),
          GwSpace.gapLg,
          Row(children: [
            _CategoryTag(a.category),
            GwSpace.gapSm,
            const Icon(Icons.schedule_rounded, size: 16, color: GwColors.textMuted),
            GwSpace.gapXs,
            Text('${a.minutes} menit baca', style: GwText.caption.copyWith(color: GwColors.textMuted)),
          ]),
          GwSpace.gapMd,
          Text(a.title, style: GwText.display.copyWith(color: GwColors.textPrimary)),
          GwSpace.gapMd,
          Text(a.summary, style: GwText.bodyL.copyWith(color: GwColors.textSecondary, fontWeight: FontWeight.w500)),
          const Padding(padding: EdgeInsets.symmetric(vertical: GwSpace.s4), child: Divider(height: 1)),
          ...ArticleBody.parse(a.body),
          if (a.sources.isNotEmpty) ...[
            GwSpace.gapLg,
            _Sources(a.sources),
          ],
          GwSpace.gapLg,
          const _ReviewNote(),
          if (related.isNotEmpty) ...[
            GwSpace.gapXl,
            const SectionHeader('Baca juga'),
            GwSpace.gapSm,
            for (final r in related) ArticleTile(article: r),
          ],
        ],
      ),
    );
  }
}

/// Mengubah teks artikel menjadi widget: `## subjudul`, `• poin`, `> sorotan`, paragraf.
abstract final class ArticleBody {
  static List<Widget> parse(String body) {
    final out = <Widget>[];
    for (final raw in body.split('\n\n')) {
      final block = raw.trim();
      if (block.isEmpty) continue;
      if (block.startsWith('## ')) {
        out.add(Padding(
          padding: const EdgeInsets.only(top: GwSpace.s3, bottom: GwSpace.s2),
          child: Text(block.substring(3), style: GwText.titleM.copyWith(color: GwColors.textPrimary)),
        ));
      } else if (block.startsWith('> ')) {
        out.add(_Highlight(block.substring(2)));
      } else if (block.split('\n').every((l) => l.startsWith('• '))) {
        out.add(Padding(
          padding: const EdgeInsets.only(bottom: GwSpace.s3),
          child: Column(children: [for (final l in block.split('\n')) _Bullet(l.substring(2))]),
        ));
      } else {
        out.add(Padding(
          padding: const EdgeInsets.only(bottom: GwSpace.s3),
          child: Text(block, style: GwText.bodyL.copyWith(color: GwColors.textPrimary)),
        ));
      }
    }
    return out;
  }
}

class _Bullet extends StatelessWidget {
  const _Bullet(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: GwSpace.s2),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            margin: const EdgeInsets.only(top: 9, right: GwSpace.s3),
            width: 7,
            height: 7,
            decoration: const BoxDecoration(color: GwColors.brand, shape: BoxShape.circle),
          ),
          Expanded(child: Text(text, style: GwText.bodyL.copyWith(color: GwColors.textPrimary))),
        ]),
      );
}

class _Highlight extends StatelessWidget {
  const _Highlight(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.symmetric(vertical: GwSpace.s2),
        padding: const EdgeInsets.all(GwSpace.s4),
        decoration: const BoxDecoration(color: GwColors.brandSoft, borderRadius: GwRadius.leafSm),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Icon(Icons.lightbulb_outline_rounded, color: GwColors.brand),
          GwSpace.gapMd,
          Expanded(child: Text(text, style: GwText.bodyM.copyWith(color: GwColors.textPrimary, fontWeight: FontWeight.w600))),
        ]),
      );
}

class _Sources extends StatelessWidget {
  const _Sources(this.sources);
  final List<ArticleSource> sources;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(GwSpace.s4),
        decoration: BoxDecoration(color: GwColors.surface, borderRadius: GwRadius.rLg, border: Border.all(color: GwColors.border)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Icon(Icons.menu_book_outlined, size: 18, color: GwColors.textSecondary),
            GwSpace.gapSm,
            Text('Sumber', style: GwText.label.copyWith(color: GwColors.textSecondary)),
          ]),
          GwSpace.gapSm,
          for (final s in sources)
            InkWell(
              borderRadius: GwRadius.rSm,
              onTap: () => launchUrl(Uri.parse(s.url), mode: LaunchMode.externalApplication),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: GwSpace.s1),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Expanded(
                    child: Text(
                      s.title,
                      style: GwText.bodyM.copyWith(color: GwColors.brand, decoration: TextDecoration.underline),
                    ),
                  ),
                  GwSpace.gapSm,
                  const Icon(Icons.open_in_new_rounded, size: 16, color: GwColors.brand),
                ]),
              ),
            ),
        ]),
      );
}

class _ReviewNote extends StatelessWidget {
  const _ReviewNote();
  @override
  Widget build(BuildContext context) => Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Icon(Icons.info_outline_rounded, size: 18, color: GwColors.textMuted),
        GwSpace.gapSm,
        Expanded(
          child: Text(
            'Artikel ini adalah informasi edukasi umum, bukan pengganti pemeriksaan. Untuk kondisi anak Anda, '
            'konsultasikan dengan bidan, dokter, atau tenaga kesehatan di posyandu dan puskesmas.',
            style: GwText.caption.copyWith(color: GwColors.textMuted),
          ),
        ),
      ]);
}
