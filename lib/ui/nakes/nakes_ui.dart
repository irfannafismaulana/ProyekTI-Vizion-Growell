// Tampilan tenaga kesehatan mengikuti desain Figma "GROWELL DASHBOARD TENAKES"
// (port dari proyek growell_frontend): warna #155DFC, latar #F6F7F9, border #E1E5EB,
// font Inter, kartu radius 16, padding 22.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../state/providers.dart';

abstract final class NakesColors {
  static const blue = Color(0xFF155DFC);
  static const ink = Color(0xFF182230);
  static const muted = Color(0xFF526071);
  static const background = Color(0xFFF6F7F9);
  static const border = Color(0xFFE1E5EB);
  static const lightBlue = Color(0xFFEAF2FF);
  static const green = Color(0xFF12865D);
  static const red = Color(0xFFB42318);
  static const amber = Color(0xFF925400);
}

ThemeData nakesTheme() => ThemeData(
      useMaterial3: true,
      fontFamily: 'Inter',
      colorScheme: ColorScheme.fromSeed(seedColor: NakesColors.blue, primary: NakesColors.blue, surface: Colors.white),
      scaffoldBackgroundColor: NakesColors.background,
      textTheme: const TextTheme(bodyMedium: TextStyle(fontSize: 14, height: 1.45, color: NakesColors.ink)),
      appBarTheme: const AppBarTheme(backgroundColor: Colors.white, foregroundColor: NakesColors.ink, elevation: 0, scrolledUnderElevation: 0),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        contentPadding: const EdgeInsets.all(16),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: const BorderSide(color: NakesColors.border)),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(double.infinity, 48),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      ),
    );

/// Warna status anak & jadwal (desain Tenakes).
Color nakesStatusColor(String status) => switch (status) {
      'Indikasi stunting' || 'Dibatalkan' => NakesColors.red,
      'Perlu perhatian' => NakesColors.amber,
      'Sesuai acuan' || 'Selesai' => NakesColors.green,
      'Terjadwal' => NakesColors.blue,
      _ => NakesColors.muted,
    };

List<Widget> spaced(List<Widget> children, {double gap = 12}) => [
      for (var i = 0; i < children.length; i++) ...[
        if (i > 0) SizedBox(height: gap),
        children[i],
      ],
    ];

class Panel extends StatelessWidget {
  const Panel({super.key, required this.children, this.color = Colors.white, this.onTap});
  final List<Widget> children;
  final Color color;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => Material(
        color: color,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(16), border: Border.all(color: NakesColors.border)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: spaced(children, gap: 8)),
          ),
        ),
      );
}

class ActionButton extends StatelessWidget {
  const ActionButton(this.label, this.onPressed, {super.key, this.secondary = false, this.danger = false});
  final String label;
  final VoidCallback? onPressed;
  final bool secondary;
  final bool danger;
  @override
  Widget build(BuildContext context) {
    final child = Text(label, textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis);
    if (danger) {
      return TextButton(
        style: TextButton.styleFrom(foregroundColor: NakesColors.red, minimumSize: const Size(double.infinity, 44)),
        onPressed: onPressed,
        child: child,
      );
    }
    return secondary
        ? FilledButton.tonal(
            style: FilledButton.styleFrom(
              backgroundColor: NakesColors.lightBlue,
              foregroundColor: NakesColors.blue,
              minimumSize: const Size(double.infinity, 48),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            onPressed: onPressed,
            child: child,
          )
        : FilledButton(onPressed: onPressed, child: child);
  }
}

class Label extends StatelessWidget {
  const Label(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) =>
      Text(text, style: const TextStyle(color: NakesColors.muted, fontSize: 12, fontWeight: FontWeight.w600));
}

class StatusText extends StatelessWidget {
  const StatusText(this.status, {super.key});
  final String status;
  @override
  Widget build(BuildContext context) =>
      Text(status, style: TextStyle(color: nakesStatusColor(status), fontWeight: FontWeight.w600));
}

/// Kerangka halaman nakes: kepala putih "GroWell" + subjudul + judul, isi bergulir (maks. 640 px).
class NakesPage extends ConsumerWidget {
  const NakesPage({
    super.key,
    required this.title,
    required this.children,
    this.subtitle,
    this.bottom,
    this.back = false,
    this.color = NakesColors.background,
  });
  final String title;
  final String? subtitle;
  final List<Widget> children;
  final Widget? bottom;
  final bool back;
  final Color color;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(currentUserProvider);
    final sub = subtitle ?? (me == null ? '' : '${me.name}${me.workplace == null ? '' : ' • ${me.workplace}'}');
    return Theme(
      data: nakesTheme(),
      child: Scaffold(
        backgroundColor: color,
        bottomNavigationBar: bottom,
        body: SafeArea(
          child: Column(children: [
            Container(
              color: Colors.white,
              width: double.infinity,
              padding: EdgeInsets.fromLTRB(back ? 8 : 22, 14, 22, 18),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                if (back)
                  IconButton(onPressed: () => Navigator.maybePop(context), icon: const Icon(Icons.arrow_back), tooltip: 'Kembali'),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Text('GroWell', style: TextStyle(fontSize: 24, color: NakesColors.blue, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 4),
                    Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11, color: NakesColors.muted)),
                    const SizedBox(height: 4),
                    Text(title, style: const TextStyle(fontSize: 23, fontWeight: FontWeight.bold, color: NakesColors.ink)),
                  ]),
                ),
              ]),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(22),
                child: Align(
                  alignment: Alignment.topCenter,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 640),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: spaced(children)),
                  ),
                ),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

void openPage(BuildContext context, Widget page) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));

void toast(BuildContext context, String text, {bool error = false}) => ScaffoldMessenger.of(context)
  ..hideCurrentSnackBar()
  ..showSnackBar(SnackBar(content: Text(text), backgroundColor: error ? NakesColors.red : null));

/// Pesan galat ramah untuk toast.
String errorText(Object e) => switch (e) {
      ArgumentError(:final message) => '$message',
      AccessDenied(:final message) => message,
      _ => describeBackendError(e),
    };

String? requiredValue(String? value) => value == null || value.trim().isEmpty ? 'Kolom ini wajib diisi.' : null;

String two(int n) => n.toString().padLeft(2, '0');
String dateLabel(DateTime d) => '${two(d.day)}/${two(d.month)}/${d.year}';
String timeLabel(DateTime d) => '${two(d.hour)}.${two(d.minute)} WIB';
