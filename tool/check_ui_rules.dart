// Pemeriksa aturan UI Growell. Jalankan dari akar proyek:
//
//   dart tool/check_ui_rules.dart                    # periksa (dipakai CI)
//   dart tool/check_ui_rules.dart --update-baseline  # simpan hitungan sekarang
//
// Kode lama masih punya pelanggaran; jumlahnya dicatat di
// tool/ui_rules_baseline.json. Aturannya: jumlah per file TIDAK BOLEH NAIK.
// File baru harus bersih (0). Setiap kali merapikan file lama, jalankan
// --update-baseline agar angkanya turun dan tidak bisa naik lagi.
//
// Hanya memakai dart:io, jadi bisa dijalankan tanpa `flutter pub get`.
import 'dart:convert';
import 'dart:io';

class Rule {
  const Rule(this.id, this.pattern, this.message);
  final String id;
  final RegExp pattern;
  final String message;
}

final rules = <Rule>[
  Rule('warna-literal', RegExp(r'\bColor\(0x'), 'Pakai GwColors.* dari lib/ui/theme/tokens.dart, bukan Color(0x…).'),
  Rule('warna-material', RegExp(r'\bColors\.(?!transparent\b)\w+'), 'Pakai GwColors.* (Colors.transparent masih boleh).'),
  Rule('ukuran-huruf', RegExp(r'\bfontSize:\s*\d'), 'Pakai gaya GwText.* (boleh .copyWith(color: …)).'),
  Rule('sudut-literal', RegExp(r'BorderRadius\.circular\(\s*\d'), 'Pakai GwRadius.* (rSm, rMd, rLg, rXl, leaf, pill).'),
  Rule('gradasi', RegExp(r'\b(Linear|Radial|Sweep)Gradient\('), 'Bahasa visual v2 tidak memakai gradasi.'),
];

/// Batas panjang file UI. File di atas batas wajib dipecah per fitur.
const maxLines = 800;

const baselinePath = 'tool/ui_rules_baseline.json';

void main(List<String> args) {
  final update = args.contains('--update-baseline');
  final files = Directory('lib/ui')
      .listSync(recursive: true)
      .whereType<File>()
      .where((f) => f.path.endsWith('.dart'))
      .where((f) => !f.path.replaceAll('\\', '/').contains('lib/ui/theme/'))
      .toList()
    ..sort((a, b) => a.path.compareTo(b.path));

  final counts = <String, Map<String, int>>{};
  final samples = <String, List<String>>{};
  for (final f in files) {
    final path = f.path.replaceAll('\\', '/');
    final lines = f.readAsLinesSync();
    final c = <String, int>{};
    for (var i = 0; i < lines.length; i++) {
      final line = lines[i];
      if (line.trimLeft().startsWith('//')) continue;
      for (final r in rules) {
        final n = r.pattern.allMatches(line).length;
        if (n == 0) continue;
        c[r.id] = (c[r.id] ?? 0) + n;
        (samples['$path|${r.id}'] ??= []).add('  $path:${i + 1}: ${line.trim()}');
      }
    }
    if (lines.length > maxLines) c['file-terlalu-panjang'] = lines.length;
    if (c.isNotEmpty) counts[path] = c;
  }

  if (update) {
    const encoder = JsonEncoder.withIndent('  ');
    File(baselinePath).writeAsStringSync('${encoder.convert(counts)}\n');
    stdout.writeln('Baseline diperbarui: ${counts.length} file tercatat.');
    return;
  }

  final baseFile = File(baselinePath);
  final base = baseFile.existsSync()
      ? (jsonDecode(baseFile.readAsStringSync()) as Map<String, dynamic>)
          .map((k, v) => MapEntry(k, (v as Map<String, dynamic>).map((r, n) => MapEntry(r, n as int))))
      : <String, Map<String, int>>{};

  var failed = false;
  var improved = false;
  final total = <String, int>{};
  counts.forEach((path, c) {
    c.forEach((rule, n) {
      total[rule] = (total[rule] ?? 0) + (rule == 'file-terlalu-panjang' ? 1 : n);
      final allowed = base[path]?[rule] ?? 0;
      if (n > allowed) {
        failed = true;
        final msg = rule == 'file-terlalu-panjang'
            ? 'File $n baris (batas $maxLines, baseline $allowed). Pecah per fitur.'
            : rules.firstWhere((r) => r.id == rule).message;
        stderr.writeln('✗ [$rule] $path: $n (baseline $allowed) — $msg');
        for (final s in (samples['$path|$rule'] ?? const <String>[]).take(5)) {
          stderr.writeln(s);
        }
      } else if (n < allowed) {
        improved = true;
      }
    });
  });
  base.forEach((path, c) {
    c.forEach((rule, allowed) {
      if ((counts[path]?[rule] ?? 0) < allowed) improved = true;
    });
  });

  stdout.writeln('Sisa pelanggaran lama (target: 0):');
  for (final r in [...rules.map((r) => r.id), 'file-terlalu-panjang']) {
    stdout.writeln('  ${r.padRight(22)} ${total[r] ?? 0}');
  }
  if (improved && !failed) {
    stdout.writeln('Ada perbaikan. Jalankan `dart tool/check_ui_rules.dart --update-baseline` lalu commit baseline-nya.');
  }
  if (failed) {
    stderr.writeln('\nAturan UI dilanggar. Lihat docs/ATURAN_UI.md.');
    exit(1);
  }
  stdout.writeln('✓ Aturan UI terpenuhi.');
}
