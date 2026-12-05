import 'dart:io' show Platform;
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';

import '../core/remote/app_settings.dart';
import '../theme/vd_motion.dart';
import '../theme/vd_tokens.dart';
import 'vd_brand_lockup.dart';

/// The school's loading indicator: the crest inside a rotating accent arc.
///
/// The crest artwork is drawn untouched on a paper plate (brand rule: it
/// always sits on white) and only scaled gently ("breathing"). The ring is
/// the only part that carries colour from the theme.
///
/// Falls back to a platform [CircularProgressIndicator] when remote settings
/// ask for `loader: plain`, and to a static crest and ring (no ticker) when
/// motion is `off`, the platform asks for reduced motion, or [animate] is
/// false.
class VdLoader extends StatefulWidget {
  const VdLoader({super.key, this.size = 44, this.label}) : _arcOnly = false;

  /// Arc only, for inside buttons and rows (16 to 20 points).
  const VdLoader.small({super.key, this.size = 18})
    : label = null,
      _arcOnly = true;

  /// Outer diameter in logical pixels.
  final double size;

  /// Optional caption under the loader, in muted ink.
  final String? label;

  final bool _arcOnly;

  /// Whether loaders may run a repeating animation at all. Defaults to false
  /// under `flutter test` so an endless ticker never stalls `pumpAndSettle`.
  /// Tests that want to see motion can set it to true and restore it.
  static bool animate = !_inTestEnvironment();

  static bool _inTestEnvironment() {
    if (const bool.fromEnvironment('FLUTTER_TEST')) return true;
    if (kIsWeb) return false;
    try {
      return Platform.environment.containsKey('FLUTTER_TEST');
    } catch (_) {
      return false;
    }
  }

  @override
  State<VdLoader> createState() => _VdLoaderState();
}

class _VdLoaderState extends State<VdLoader>
    with SingleTickerProviderStateMixin {
  AnimationController? _controller;

  static const _period = Duration(milliseconds: 1400);

  void _sync(bool shouldRun) {
    if (shouldRun) {
      final c = _controller ??= AnimationController(
        vsync: this,
        duration: _period,
      );
      if (!c.isAnimating) c.repeat();
    } else {
      _controller?.dispose();
      _controller = null;
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final settings = AppSettings.current;
    final size = widget.size;
    Widget body;
    if (settings.loader == 'plain') {
      _sync(false);
      body = SizedBox.square(
        dimension: size,
        child: Padding(
          padding: EdgeInsets.all(size * 0.1),
          child: CircularProgressIndicator(strokeWidth: size < 24 ? 2 : 3),
        ),
      );
    } else {
      final still =
          settings.motion == 'off' ||
          VdMotion.of(context).reduced ||
          !VdLoader.animate;
      _sync(!still);
      final vd = context.vd;
      final c = _controller;
      Widget build(double t) => _face(vd, t);
      body = c == null
          ? build(0)
          : AnimatedBuilder(animation: c, builder: (_, _) => build(c.value));
    }
    final label = widget.label;
    final loader = Semantics(
      label: 'Đang tải',
      liveRegion: true,
      child: ExcludeSemantics(child: body),
    );
    if (label == null || label.isEmpty) return loader;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        loader,
        const SizedBox(height: 10),
        Text(
          label,
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 13,
            height: 1.3,
            color: context.vd.inkMuted,
          ),
        ),
      ],
    );
  }

  Widget _face(VdTokens vd, double t) {
    final size = widget.size;
    final stroke = (size * 0.07).clamp(2.0, 4.0);
    final ring = CustomPaint(
      size: Size.square(size),
      painter: _ArcPainter(
        progress: t,
        stroke: stroke,
        color: vd.accent,
        track: vd.accentSoft,
      ),
    );
    if (widget._arcOnly) return SizedBox.square(dimension: size, child: ring);
    // Crest sits inside the ring with clear space; one breath per turn.
    final inner = size - stroke * 2 - size * 0.12;
    final breath = 1 + 0.04 * math.sin(t * 2 * math.pi);
    return SizedBox.square(
      dimension: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          ring,
          Transform.scale(
            scale: breath,
            child: Container(
              width: inner,
              height: inner,
              decoration: BoxDecoration(
                color: vd.brandPaper,
                shape: BoxShape.circle,
              ),
              padding: EdgeInsets.all(inner * 0.04),
              child: Image.asset(
                VdBrandLockup.crestAsset,
                fit: BoxFit.contain,
                filterQuality: FilterQuality.medium,
                excludeFromSemantics: true,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ArcPainter extends CustomPainter {
  _ArcPainter({
    required this.progress,
    required this.stroke,
    required this.color,
    required this.track,
  });

  final double progress;
  final double stroke;
  final Color color;
  final Color track;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(stroke / 2);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(rect, 0, 2 * math.pi, false, paint..color = track);
    // The sweep length breathes between 80 and 140 degrees while turning.
    final sweep = (110 + 30 * math.sin(progress * 4 * math.pi)) * math.pi / 180;
    final start = progress * 2 * math.pi - math.pi / 2;
    canvas.drawArc(rect, start, sweep, false, paint..color = color);
  }

  @override
  bool shouldRepaint(_ArcPainter old) =>
      old.progress != progress ||
      old.color != color ||
      old.track != track ||
      old.stroke != stroke;
}
