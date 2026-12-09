import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';

import '../../core/zscore.dart' show roundZ;
import '../../state/providers.dart';
import '../../util/download.dart';
import 'nakes_data.dart';
import 'nakes_ui.dart';

// Ukuran huruf laporan PDF (pt). Bukan gaya layar, jadi tidak memakai GwText.
const double _pdfCell = 9, _pdfFoot = 8;

/// Ekspor rekap baduta (CSV & PDF), mengikuti filter posyandu dashboard.
class ExportPage extends ConsumerStatefulWidget {
  const ExportPage({super.key});
  @override
  ConsumerState<ExportPage> createState() => _ExportPageState();
}

class _ExportPageState extends ConsumerState<ExportPage> {
  bool _busy = false;

  static const _header = [
    'Nama',
    'Orang tua',
    'Usia (bulan)',
    'Posyandu',
    'Wilayah',
    'Status',
    'Tanggal ukur',
    'Berat (kg)',
    'Panjang (cm)',
    'Z TB/U',
    'Z BB/U',
    'Z BB/TB',
  ];

  List<List<String>> _rows(List<ChildRow> rows) => [
    for (final r in rows)
      [
        r.child.name,
        r.parentName,
        (r.child.ageDays / 30.4375).toStringAsFixed(1),
        r.child.posyandu,
        r.child.region,
        r.status,
        r.last == null ? '' : r.last!.date.toIso8601String().substring(0, 10),
        r.last?.weightKg.toString() ?? '',
        r.last?.heightCm.toString() ?? '',
        r.last == null ? '' : roundZ(r.last!.result.zHeightForAge).toString(),
        r.last == null ? '' : roundZ(r.last!.result.zWeightForAge).toString(),
        r.last?.result.zWeightForHeight == null ? '' : roundZ(r.last!.result.zWeightForHeight!).toString(),
      ],
  ];

  String get _fileBase {
    final p = ref.read(nakesPosyanduProvider);
    final d = DateTime.now();
    return 'Growell_Rekap_${(p ?? 'Semua').replaceAll(' ', '_')}_${d.year}${two(d.month)}${two(d.day)}';
  }

  /// Web: unduh langsung. Android: menu berbagi.
  Future<bool> _deliver(String name, Uint8List bytes, String mime) async {
    if (kIsWeb) return downloadBytes(name, bytes, mime: mime);
    final box = context.findRenderObject() as RenderBox?;
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile.fromData(bytes, mimeType: mime, name: name)],
        fileNameOverrides: [name],
        sharePositionOrigin: box == null ? null : box.localToGlobal(Offset.zero) & box.size,
      ),
    );
    return true;
  }

  Future<void> _export({required bool pdf}) async {
    setState(() => _busy = true);
    final rows = ref.read(nakesRowsProvider);
    final me = ref.read(currentUserProvider);
    final p = ref.read(nakesPosyanduProvider);
    try {
      final bool ok;
      if (pdf) {
        final doc = pw.Document(title: 'Growell - Rekap Baduta', author: me?.name ?? 'Growell');
        doc.addPage(
          pw.MultiPage(
            pageFormat: PdfPageFormat.a4.landscape,
            build: (_) => [
              pw.Header(level: 0, child: pw.Text('Growell - Rekap Baduta')),
              pw.Text(_latin('Posyandu: ${p ?? 'Semua'} | Dicetak ${dateLabel(DateTime.now())} oleh ${me?.name ?? '-'}')),
              pw.SizedBox(height: 12),
              pw.TableHelper.fromTextArray(
                data: [_header, ..._rows(rows).map((r) => r.map(_latin).toList())],
                headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: _pdfCell),
                cellStyle: const pw.TextStyle(fontSize: _pdfCell),
              ),
              pw.SizedBox(height: 10),
              pw.Text(
                'Status dihitung dari z-score WHO (Permenkes 2/2020); perlu ditinjau tenaga kesehatan.',
                style: const pw.TextStyle(fontSize: _pdfFoot, color: PdfColors.grey700),
              ),
            ],
          ),
        );
        ok = await _deliver('$_fileBase.pdf', await doc.save(), 'application/pdf');
      } else {
        String q(String c) => '"${c.replaceAll('"', '""')}"';
        final csv = [_header, ..._rows(rows)].map((r) => r.map(q).join(',')).join('\r\n');
        ok = await _deliver('$_fileBase.csv', Uint8List.fromList([0xEF, 0xBB, 0xBF, ...utf8.encode(csv)]), 'text/csv');
      }
      if (mounted) {
        toast(context, ok ? 'Rekap ${pdf ? 'PDF' : 'CSV'} siap (${rows.length} baduta).' : 'Ekspor belum didukung di perangkat ini.');
      }
    } catch (_) {
      if (mounted) toast(context, 'Ekspor gagal. Coba lagi atau periksa aplikasi berbagi.', error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = ref.watch(nakesPosyanduProvider);
    final rows = ref.watch(nakesRowsProvider);
    return NakesPage(
      title: 'Ekspor laporan',
      subtitle: 'Rekap wilayah / posyandu',
      back: true,
      children: [
        Panel(
          children: [
            const Label('Posyandu'),
            Text(p ?? 'Semua posyandu'),
            Text(
              '${rows.length} baduta • ${rows.where((r) => r.status == 'Indikasi stunting').length} indikasi stunting • '
              '${rows.where((r) => r.status == 'Indikasi gizi lebih').length} indikasi gizi lebih',
            ),
          ],
        ),
        ActionButton(kIsWeb ? 'Unduh CSV' : 'Bagikan CSV', _busy ? null : () => _export(pdf: false)),
        ActionButton(kIsWeb ? 'Unduh PDF' : 'Bagikan PDF', _busy ? null : () => _export(pdf: true), secondary: true),
        if (_busy) const Center(child: CircularProgressIndicator()),
        const Text('Laporan mengikuti filter dashboard yang sedang dipilih.'),
      ],
    );
  }
}

/// Font bawaan PDF hanya Latin-1.
String _latin(String s) => s.replaceAll('–', '-').replaceAll('—', '-').replaceAll('•', '-').replaceAll('’', "'");
