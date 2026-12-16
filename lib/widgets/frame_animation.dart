import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// مشغّل حركة من ملف Lottie مكوّن من صور متتالية (Image sequence)،
/// مثل assets/animations/splash.json.
///
/// لماذا لا نستخدم مكتبة lottie؟ الملف يحتوي 114 صورة بدقة 720×1280،
/// ومكتبة lottie تفك كل الصور في الذاكرة دفعة واحدة (~420MB) مما قد يُغلق
/// التطبيق على الهواتف. هذا المشغل يفك صورة واحدة فقط في كل لحظة (+ التالية).
class FrameSequenceAnimation extends StatefulWidget {
  final String asset;
  final BoxFit fit;
  final VoidCallback? onCompleted;
  final WidgetBuilder? errorBuilder;

  const FrameSequenceAnimation({
    super.key,
    required this.asset,
    this.fit = BoxFit.cover,
    this.onCompleted,
    this.errorBuilder,
  });

  @override
  State<FrameSequenceAnimation> createState() => _FrameSequenceAnimationState();
}

class _SequenceData {
  final double fps;
  final List<Uint8List> frames; // صورة مضغوطة (webp/png) لكل إطار
  const _SequenceData(this.fps, this.frames);
}

/// يُنفذ في Isolate منفصل حتى لا تتجمد الواجهة أثناء قراءة الملف
_SequenceData _parseSequence(String raw) {
  final json = jsonDecode(raw) as Map<String, dynamic>;
  final fps = (json['fr'] as num?)?.toDouble() ?? 30;
  final op = (json['op'] as num?)?.round() ?? 0;

  final images = <String, Uint8List>{};
  for (final a in (json['assets'] as List? ?? const [])) {
    final m = a as Map<String, dynamic>;
    final p = m['p'];
    if (p is String && p.startsWith('data:')) {
      images[m['id'] as String] = base64Decode(p.substring(p.indexOf(',') + 1));
    }
  }

  // لكل إطار: الطبقة الظاهرة فيه (ip <= f < op)
  final layers = (json['layers'] as List? ?? const [])
      .cast<Map<String, dynamic>>()
      .where((l) => l['ty'] == 2 && images.containsKey(l['refId']))
      .toList();
  final frames = <Uint8List>[];
  for (var f = 0; f < op; f++) {
    for (final l in layers) {
      final ip = (l['ip'] as num).toDouble();
      final lop = (l['op'] as num).toDouble();
      if (f >= ip && f < lop) {
        frames.add(images[l['refId']]!);
        break;
      }
    }
  }
  return _SequenceData(fps, frames);
}

class _FrameSequenceAnimationState extends State<FrameSequenceAnimation>
    with SingleTickerProviderStateMixin {
  _SequenceData? _data;
  Ticker? _ticker;
  ui.Image? _image;
  int _shown = -1;
  int _decoding = -1;
  final Map<int, Future<ui.Image>> _pending = {};
  bool _failed = false;
  bool _done = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final raw = await rootBundle.loadString(widget.asset);
      final data = await compute(_parseSequence, raw);
      if (!mounted) return;
      if (data.frames.isEmpty) throw StateError('no frames');
      _data = data;
      await _showFrame(0);
      _ticker = createTicker(_onTick)..start();
    } catch (e) {
      debugPrint('FrameSequenceAnimation: $e');
      if (mounted) setState(() => _failed = true);
      _complete();
    }
  }

  Future<ui.Image> _decode(int i) {
    return _pending.putIfAbsent(i, () async {
      final codec = await ui.instantiateImageCodec(_data!.frames[i]);
      final frame = await codec.getNextFrame();
      codec.dispose();
      return frame.image;
    });
  }

  Future<void> _showFrame(int i) async {
    if (_decoding == i) return;
    _decoding = i;
    final img = await _decode(i);
    _pending.remove(i);
    // تجاهل إطار قديم انتهى فكّه بعد إطار أحدث
    if (!mounted || i < _shown) {
      img.dispose();
      return;
    }
    final old = _image;
    setState(() {
      _image = img;
      _shown = i;
    });
    old?.dispose();
    // فك الإطار التالي مسبقاً
    final next = i + 1;
    if (next < _data!.frames.length) _decode(next);
  }

  void _onTick(Duration elapsed) {
    final data = _data!;
    final index = (elapsed.inMicroseconds * data.fps / 1e6).floor();
    if (index >= data.frames.length) {
      _ticker?.stop();
      _complete();
      return;
    }
    if (index != _shown && index != _decoding) _showFrame(index);
  }

  void _complete() {
    if (_done) return;
    _done = true;
    widget.onCompleted?.call();
  }

  @override
  void dispose() {
    _ticker?.dispose();
    _image?.dispose();
    for (final f in _pending.values) {
      f.then((img) => img.dispose());
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_failed) return widget.errorBuilder?.call(context) ?? const SizedBox.shrink();
    return RawImage(
      image: _image,
      fit: widget.fit,
      filterQuality: FilterQuality.medium,
    );
  }
}
