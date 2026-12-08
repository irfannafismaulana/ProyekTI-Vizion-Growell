import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/nutrition.dart';
import '../../core/status.dart';
import '../../data/foods.dart';
import '../../data/recipes.dart';
import '../../models.dart';
import '../../state/providers.dart';
import '../common.dart';
import '../nutrition_pages.dart' show ExclusiveBreastfeedingNotice, fmtG, mealForNow;

// ================================================================ Rekomendasi Makanan
IconData recipeIcon(String id) => switch (id) {
      'bubur_hati' || 'bubur_ayam_kacang_hijau' => Icons.rice_bowl,
      'puree_labu_ikan' || 'nasi_tim_salmon' => Icons.set_meal,
      'bubur_telur_bayam' || 'telur_dadar_sayur' => Icons.egg_alt,
      'puree_pisang_alpukat' => Icons.spa,
      'sup_telur_bayam' => Icons.soup_kitchen,
      'nasi_tim_hati_tempe' => Icons.ramen_dining,
      _ => Icons.icecream,
    };

List<Color> recipeColors(String id) {
  const palettes = [
    [Color(0xFFFFE0C2), Color(0xFFF8B07A)],
    [Color(0xFFD9F2E1), Color(0xFF7CCB97)],
    [Color(0xFFDCE8FF), Color(0xFF86AEFA)],
    [Color(0xFFFCE1EC), Color(0xFFF29BBE)],
    [Color(0xFFFFF2C2), Color(0xFFF2CB54)],
  ];
  return palettes[id.codeUnits.fold(0, (a, b) => a + b) % palettes.length];
}

class RecipeImage extends StatelessWidget {
  const RecipeImage({super.key, required this.recipe, this.size, this.radius = 16, this.iconSize = 44});
  final Recipe recipe;
  final double? size;
  final double radius;
  final double iconSize;
  @override
  Widget build(BuildContext context) {
    final c = recipeColors(recipe.id);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: c),
      ),
      child: Icon(recipeIcon(recipe.id), color: Colors.white, size: iconSize, shadows: const [Shadow(color: Color(0x33000000), blurRadius: 6)]),
    );
  }
}

class RecipesPage extends ConsumerWidget {
  const RecipesPage({super.key, required this.childId});
  final String childId;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final child = ref.watch(childrenProvider).firstWhere((c) => c.id == childId);
    final last = ref.watch(childMeasurementsProvider(childId)).lastOrNull;
    final status = last == null ? null : statusOf(last.result).status;
    final color = status == null ? brandBlue : statusColor(status);
    final m = child.ageMonths;
    final list = recipesForAge(m);
    final (freq, portion) = m < 9
        ? ('2–3 kali makan utama + 1–2 kali selingan', 'mulai 2–3 sendok makan, bertahap hingga ½ mangkuk 250 ml')
        : m < 12
            ? ('3–4 kali makan utama + 1–2 kali selingan', '½–¾ mangkuk 250 ml')
            : ('3–4 kali makan utama + 1–2 kali selingan', '¾–1 mangkuk 250 ml');
    return Scaffold(
      backgroundColor: pageBg,
      appBar: AppBar(title: const Text('Rekomendasi Makanan')),
      body: ListView(padding: EdgeInsets.zero, children: [
        Container(
          color: color,
          padding: const EdgeInsets.fromLTRB(16, 22, 20, 24),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            CircleAvatar(
              radius: 28,
              backgroundColor: Colors.white,
              child: Icon(status == GrowthStatus.normal ? Icons.check_circle_outline : Icons.warning_amber_rounded,
                  color: color == brandYellow ? const Color(0xFFD97706) : color, size: 32),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(status == null ? 'Menu untuk ${child.name}' : 'Status: ${status.label}',
                    style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w800)),
                const SizedBox(height: 6),
                Text(
                  switch (status) {
                    GrowthStatus.kurang => 'Rekomendasi makanan tinggi kalori dan protein untuk pemulihan gizi',
                    GrowthStatus.waspada => 'Perbanyak protein hewani dan makanan padat energi',
                    GrowthStatus.lebih => 'Menu seimbang; batasi makanan manis dan gorengan',
                    GrowthStatus.normal => 'Menu bergizi seimbang untuk menjaga pertumbuhan optimal',
                    null => 'Menu sesuai usia ${fmtAge(child.ageDays)}',
                  },
                  style: const TextStyle(color: Colors.white, fontSize: 15.5, height: 1.35),
                ),
              ]),
            ),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 32),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (needsExclusiveBreastfeeding(m))
              ExclusiveBreastfeedingNotice(child: child)
            else ...[
              TipsBox(
                title: 'Tips Nutrisi',
                bg: const Color(0xFFFEF9C3),
                fg: const Color(0xFF1F2937),
                border: const Color(0xFFFDE047),
                items: [
                  'Berikan makanan dengan protein hewani minimal 2x sehari',
                  'Sertakan sayuran hijau dalam setiap menu',
                  'Usia ${child.ageMonths.floor()} bulan: $freq, porsi $portion',
                  if (m < 12) 'Tanpa gula dan garam tambahan sebelum usia 1 tahun',
                  'Variasikan menu untuk menghindari kebosanan',
                ],
              ),
              const SectionTitle('Menu Rekomendasi'),
              for (final r in list) _RecipeCard(recipe: r, childId: childId),
              const SizedBox(height: 10),
              const Align(alignment: Alignment.centerLeft, child: DraftBadge(text: 'Draf resep — perlu ditinjau ahli gizi')),
            ],
          ]),
        ),
      ]),
    );
  }
}

class _RecipeCard extends StatelessWidget {
  const _RecipeCard({required this.recipe, required this.childId});
  final Recipe recipe;
  final String childId;
  @override
  Widget build(BuildContext context) {
    final n = recipeNutrients(recipe);
    return GwCard(
      margin: const EdgeInsets.only(bottom: 14),
      onTap: () => context.push('/recipe/${recipe.id}?child=$childId'),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        RecipeImage(recipe: recipe, size: 96),
        const SizedBox(width: 14),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: Text(recipe.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16.5, color: textDark))),
              const Icon(Icons.chevron_right, color: textGray),
            ]),
            const SizedBox(height: 4),
            Text(recipe.description, style: const TextStyle(color: Color(0xFF4B5563), fontSize: 14)),
            const SizedBox(height: 8),
            Wrap(spacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
              const Icon(Icons.schedule, size: 16, color: textGray),
              Text('${recipe.minutes} menit', style: const TextStyle(color: textGray, fontSize: 13)),
              const Text('•', style: TextStyle(color: textGray)),
              Text('${n.kcal.round()} kkal', style: const TextStyle(color: textGray, fontSize: 13)),
              const Text('•', style: TextStyle(color: textGray)),
              Text('${fmtG(n.protein)}g protein', style: const TextStyle(color: textGray, fontSize: 13)),
            ]),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
              decoration: BoxDecoration(color: const Color(0xFFDCFCE7), borderRadius: BorderRadius.circular(6)),
              child: Text(recipe.difficulty, style: const TextStyle(color: Color(0xFF15803D), fontSize: 13)),
            ),
          ]),
        ),
      ]),
    );
  }
}

// ================================================================ Detail Makanan
class RecipeDetailPage extends ConsumerWidget {
  const RecipeDetailPage({super.key, required this.recipeId, this.childId});
  final String recipeId;
  final String? childId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final r = recipeById(recipeId);
    final n = recipeNutrients(r);
    Widget tag(String t) => Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
          decoration: BoxDecoration(color: const Color(0xFFDCFCE7), borderRadius: BorderRadius.circular(20)),
          child: Text(t, style: const TextStyle(color: Color(0xFF15803D), fontSize: 14)),
        );
    Widget heading(String t, {IconData? icon}) => Padding(
          padding: const EdgeInsets.only(top: 26, bottom: 10),
          child: Row(children: [
            if (icon != null) ...[Icon(icon, color: brandBlue), const SizedBox(width: 10)],
            Text(t, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: textDark)),
          ]),
        );
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(title: const Text('Detail Makanan')),
      body: ListView(padding: EdgeInsets.zero, children: [
        SizedBox(height: 240, width: double.infinity, child: RecipeImage(recipe: r, radius: 0, iconSize: 110)),
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 18, 18, 36),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(r.name, style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800, color: Color(0xFF111827))),
            const SizedBox(height: 12),
            Wrap(spacing: 16, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
              Row(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.schedule, color: Color(0xFF4B5563)),
                const SizedBox(width: 6),
                Text('${r.minutes} menit', style: const TextStyle(fontSize: 15.5, color: Color(0xFF4B5563))),
              ]),
              Row(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.people_outline, color: Color(0xFF4B5563)),
                const SizedBox(width: 6),
                Text('${r.servings} porsi', style: const TextStyle(fontSize: 15.5, color: Color(0xFF4B5563))),
              ]),
              Row(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.restaurant, color: brandBlue),
                const SizedBox(width: 6),
                Text('${n.kcal.round()} kcal/porsi', style: const TextStyle(fontSize: 15.5, color: brandBlue, fontWeight: FontWeight.w700)),
              ]),
            ]),
            const SizedBox(height: 12),
            Wrap(spacing: 10, runSpacing: 8, children: [
              if (n.protein >= 8) tag('Bergizi Tinggi'),
              tag(r.difficulty),
              tag('Untuk Anak ${r.minMonths}–${r.maxMonths} bln'),
            ]),
            heading('Deskripsi', icon: Icons.restaurant_menu),
            Text(r.description, style: const TextStyle(fontSize: 15.5, color: Color(0xFF374151))),
            const SizedBox(height: 6),
            Text('Tekstur: ${r.texture}', style: const TextStyle(color: textGray)),
            heading('Informasi Gizi (per porsi)'),
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: 2.4,
              children: [
                MacroTile(label: 'Protein', value: '${fmtG(n.protein)}g', color: const Color(0xFF1D5BF6), bg: const Color(0xFFEEF4FF)),
                MacroTile(label: 'Karbohidrat', value: '${fmtG(n.carb)}g', color: const Color(0xFF16A34A), bg: const Color(0xFFEFFBF2)),
                MacroTile(label: 'Lemak', value: '${fmtG(n.fat)}g', color: const Color(0xFFCA8A04), bg: const Color(0xFFFEFCE8)),
                MacroTile(label: 'Serat', value: '${fmtG(n.fiber)}g', color: const Color(0xFF9333EA), bg: const Color(0xFFFAF5FF)),
              ],
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: MacroTile(label: 'Vitamin & mineral utama', value: r.vitamins, color: const Color(0xFFEA580C), bg: const Color(0xFFFFF5EC)),
            ),
            heading('Bahan-Bahan'),
            for (final (id, g) in r.ingredients) _Bullet('${foodById(id).name.split(' (').first} — ${fmtShort(g * r.servings)} g'),
            for (final s in r.seasonings) _Bullet(s),
            heading('Cara Membuat'),
            for (var i = 0; i < r.steps.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  CircleAvatar(radius: 13, backgroundColor: brandBlue, child: Text('${i + 1}', style: const TextStyle(color: Colors.white, fontSize: 13))),
                  const SizedBox(width: 12),
                  Expanded(child: Text(r.steps[i], style: const TextStyle(fontSize: 15, height: 1.4))),
                ]),
              ),
            const SizedBox(height: 8),
            Text('Nilai gizi dihitung dari bahan per porsi (tabel pangan perkiraan). Bahan untuk ${r.servings} porsi.',
                style: const TextStyle(color: textGray, fontSize: 12.5)),
            const SizedBox(height: 8),
            const DraftBadge(text: 'Draf resep — perlu ditinjau ahli gizi'),
            if (childId != null) ...[
              const SizedBox(height: 22),
              PrimaryButton('Catat sebagai Makanan Hari Ini', icon: Icons.playlist_add, onPressed: () {
                final now = DateTime.now();
                final day = DateTime(now.year, now.month, now.day);
                ref.read(foodLogProvider.notifier).addAll([
                  for (final (id, g) in r.ingredients)
                    FoodEntry(id: newId('f'), childId: childId!, date: day, meal: mealForNow(now), foodId: id, grams: g),
                ]);
                showInfo(context, '1 porsi ${r.name} dicatat (${mealForNow(now).label}).');
              }),
            ],
          ]),
        ),
      ]),
    );
  }
}

class _Bullet extends StatelessWidget {
  const _Bullet(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Row(children: [
          const CircleAvatar(radius: 6, backgroundColor: brandBlue),
          const SizedBox(width: 16),
          Expanded(child: Text(text, style: const TextStyle(fontSize: 15.5, color: Color(0xFF374151)))),
        ]),
      );
}
