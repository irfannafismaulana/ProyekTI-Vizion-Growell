// Tampilan tenaga kesehatan: alur & tata letak dari desain Tenakes (Aflah),
// warna/huruf/sudut mengikuti token Growell v2 (lib/ui/theme/tokens.dart).
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../state/providers.dart';
import '../theme/theme.dart';
import '../widgets/avatar.dart';

/// Nama warna khusus layar nakes — semuanya menunjuk ke token v2.
abstract final class NakesColors {
  static const brand = GwColors.brand;
  static const ink = GwColors.textPrimary;
  static const muted = GwColors.textMuted;
  static const background = GwColors.page;
  static const border = GwColors.border;
  static const brandSoft = GwColors.brandSoft;
  static const green = GwColors.normalFg;
  static const red = GwColors.kurangFg;
  static const amber = GwColors.waspadaFg;
}

/// Warna status anak & jadwal.
Color nakesStatusColor(String status) => switch (status) {
  'Indikasi stunting' || 'Indikasi gizi lebih' || 'Dibatalkan' => NakesColors.red,
  'Perlu perhatian' => NakesColors.amber,
  'Sesuai acuan' || 'Selesai' => NakesColors.green,
  'Terjadwal' => NakesColors.brand,
  _ => NakesColors.muted,
};

List<Widget> spaced(List<Widget> children, {double gap = GwSpace.s3}) => [
  for (var i = 0; i < children.length; i++) ...[if (i > 0) SizedBox(height: gap), children[i]],
];

class Panel extends StatelessWidget {
  const Panel({super.key, required this.children, this.color = GwColors.surface, this.onTap});
  final List<Widget> children;
  final Color color;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => Material(
    color: color,
    borderRadius: GwRadius.rLg,
    child: InkWell(
      borderRadius: GwRadius.rLg,
      onTap: onTap,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(GwSpace.s4),
        decoration: BoxDecoration(
          borderRadius: GwRadius.rLg,
          border: Border.all(color: NakesColors.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: spaced(children, gap: GwSpace.s2),
        ),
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
              backgroundColor: NakesColors.brandSoft,
              foregroundColor: NakesColors.brand,
              minimumSize: const Size(double.infinity, 48),
              shape: const RoundedRectangleBorder(borderRadius: GwRadius.rLg),
            ),
            onPressed: onPressed,
            child: child,
          )
        : FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(double.infinity, 48)),
            onPressed: onPressed,
            child: child,
          );
  }
}

class Label extends StatelessWidget {
  const Label(this.text, {super.key});
  final String text;
  @override
  Widget build(BuildContext context) => Text(
    text,
    style: GwText.caption.copyWith(color: NakesColors.muted, fontWeight: FontWeight.w600),
  );
}

class StatusText extends StatelessWidget {
  const StatusText(this.status, {super.key});
  final String status;
  @override
  Widget build(BuildContext context) => Text(status, style: GwText.label.copyWith(color: nakesStatusColor(status)));
}

/// Kerangka halaman nakes: kepala berisi foto + nama + judul, isi bergulir (maks. 640 px).
class NakesPage extends ConsumerWidget {
  const NakesPage({
    super.key,
    required this.title,
    required this.children,
    this.subtitle,
    this.bottom,
    this.back = false,
    this.color = NakesColors.background,
    this.onProfileTap,
    this.action,
  });
  final String title;
  final String? subtitle;
  final List<Widget> children;
  final Widget? bottom;
  final bool back;
  final Color color;

  /// Bila diisi, foto profil di kepala halaman dapat diketuk (mis. membuka Pengaturan).
  final VoidCallback? onProfileTap;

  /// Tombol di kanan kepala halaman (mis. lonceng notifikasi).
  final Widget? action;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(currentUserProvider);
    final sub = subtitle ?? (me == null ? '' : '${me.name}${me.workplace == null ? '' : ' · ${me.workplace}'}');
    return Scaffold(
      backgroundColor: color,
      bottomNavigationBar: bottom,
      body: SafeArea(
        child: Column(
          children: [
            Container(
              color: GwColors.surface,
              width: double.infinity,
              padding: EdgeInsets.fromLTRB(back ? GwSpace.s2 : GwSpace.screen, GwSpace.s3, GwSpace.screen, GwSpace.s4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  if (back)
                    IconButton(onPressed: () => Navigator.maybePop(context), icon: const Icon(Icons.arrow_back), tooltip: 'Kembali')
                  else if (me != null) ...[
                    UserAvatar(user: me, size: 44, onTap: onProfileTap, tooltip: onProfileTap == null ? null : 'Pengaturan'),
                    const SizedBox(width: GwSpace.s3),
                  ],
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          sub,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GwText.caption.copyWith(color: NakesColors.muted),
                        ),
                        const SizedBox(height: 2),
                        Text(title, style: GwText.titleL.copyWith(color: NakesColors.ink)),
                      ],
                    ),
                  ),
                  ?action,
                ],
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(GwSpace.screen),
                child: Align(
                  alignment: Alignment.topCenter,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 640),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: spaced(children)),
                  ),
                ),
              ),
            ),
          ],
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
