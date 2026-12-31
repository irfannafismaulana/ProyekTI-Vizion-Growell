import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

/// Teks dengan tautan http(s) yang bisa diketuk (dipakai di chat konsultasi).
class LinkText extends StatefulWidget {
  const LinkText(this.text, {super.key, this.style, this.linkColor});
  final String text;
  final TextStyle? style;
  final Color? linkColor;

  static final _url = RegExp(r'https?://[^\s]+');

  @override
  State<LinkText> createState() => _LinkTextState();
}

class _LinkTextState extends State<LinkText> {
  final _taps = <TapGestureRecognizer>[];

  @override
  void dispose() {
    for (final t in _taps) {
      t.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    for (final t in _taps) {
      t.dispose();
    }
    _taps.clear();
    final spans = <InlineSpan>[];
    var last = 0;
    for (final m in LinkText._url.allMatches(widget.text)) {
      if (m.start > last) spans.add(TextSpan(text: widget.text.substring(last, m.start)));
      final url = m.group(0)!;
      final tap = TapGestureRecognizer()..onTap = () => launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
      _taps.add(tap);
      spans.add(TextSpan(
        text: url,
        recognizer: tap,
        style: TextStyle(decoration: TextDecoration.underline, fontWeight: FontWeight.w600, color: widget.linkColor),
      ));
      last = m.end;
    }
    if (last < widget.text.length) spans.add(TextSpan(text: widget.text.substring(last)));
    return Text.rich(TextSpan(children: spans), style: widget.style);
  }
}
