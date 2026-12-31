import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

/// Cuplikan awal video sebagai gambar sampul (v0.9.3). Selama memuat, atau bila video
/// tidak dapat dibuka, [fallback] yang tampil.
class VideoThumb extends StatefulWidget {
  const VideoThumb({super.key, required this.url, required this.fallback});
  final String url;
  final Widget fallback;
  @override
  State<VideoThumb> createState() => _VideoThumbState();
}

class _VideoThumbState extends State<VideoThumb> {
  VideoPlayerController? _c;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final c = VideoPlayerController.networkUrl(Uri.parse(widget.url));
    try {
      await c.initialize();
      await c.setVolume(0);
      // Lewati bingkai pertama yang sering hitam.
      final d = c.value.duration;
      await c.seekTo(d > const Duration(seconds: 2) ? const Duration(seconds: 1) : Duration.zero);
    } catch (_) {
      await c.dispose();
      return;
    }
    if (!mounted) return c.dispose();
    setState(() => _c = c);
  }

  @override
  void dispose() {
    _c?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = _c;
    if (c == null) return widget.fallback;
    return FittedBox(
      fit: BoxFit.cover,
      clipBehavior: Clip.hardEdge,
      child: SizedBox(width: c.value.size.width, height: c.value.size.height, child: VideoPlayer(c)),
    );
  }
}
