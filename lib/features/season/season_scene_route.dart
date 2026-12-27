import 'dart:async';

import 'package:flutter/material.dart';

import '../../components/status_bar_icons.dart';
import '../../theme/vd_motion.dart';
import '../../theme/vd_tokens.dart';
import 'season_webview_surface.dart';

/// The opening over a home. Invisible and untouchable until the artwork is
/// ready; dropped if that takes over [wait]. The app draws its own close
/// button, and the system back closes, whatever the artwork does.
class SeasonSceneRoute extends PopupRoute<void> {
  static const Duration wait = Duration(seconds: 3);

  final String html;
  final SeasonSurfaceBuilder surface;
  final Duration fade;

  /// Whether it may still appear (on top, no gate, season unchanged).
  final bool Function(BuildContext context) mayShow;

  /// Called once, as it becomes visible.
  final VoidCallback onShown;

  /// Ended without appearing; [broken] when the artwork itself is why.
  final ValueChanged<bool> onDropped;

  SeasonSceneRoute({
    required this.html,
    required this.surface,
    required this.fade,
    required this.mayShow,
    required this.onShown,
    required this.onDropped,
  });

  bool _shown = false;
  bool _reported = false;

  void _drop(bool broken) {
    if (_shown || _reported) return;
    _reported = true;
    onDropped(broken);
  }

  @override
  Color? get barrierColor => null;
  @override
  bool get barrierDismissible => false;
  @override
  String? get barrierLabel => null;

  // No barrier: the home stays usable while the artwork loads.
  @override
  Widget buildModalBarrier() => const SizedBox.shrink();

  @override
  Duration get transitionDuration => Duration.zero;
  @override
  Duration get reverseTransitionDuration => fade;

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) => FadeTransition(opacity: animation, child: child);

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) => _ScenePage(route: this);

  @override
  void dispose() {
    // Closed (back, sign-out) before it appeared.
    _drop(false);
    super.dispose();
  }

  void _remove() {
    if (isActive) navigator?.removeRoute(this);
  }
}

class _ScenePage extends StatefulWidget {
  final SeasonSceneRoute route;
  const _ScenePage({required this.route});

  @override
  State<_ScenePage> createState() => _ScenePageState();
}

class _ScenePageState extends State<_ScenePage> {
  Timer? _deadline;

  SeasonSceneRoute get _route => widget.route;

  @override
  void initState() {
    super.initState();
    _deadline = Timer(SeasonSceneRoute.wait, () {
      _route._drop(true);
      _route._remove();
    });
  }

  @override
  void dispose() {
    _deadline?.cancel();
    super.dispose();
  }

  void _reveal() {
    if (!mounted || _route._shown || !_route.isActive) return;
    _deadline?.cancel();
    if (!_route.mayShow(context)) {
      _route._drop(false);
      _route._remove();
      return;
    }
    setState(() => _route._shown = true);
    _route.onShown();
  }

  void _close() {
    if (!_route.isActive) return;
    if (!_route._shown) {
      _route._drop(true);
      _route._remove();
    } else if (_route.isCurrent) {
      _route.navigator?.pop();
    } else {
      _route._remove();
    }
  }

  void _message(String message) {
    if (message == 'ready') _reveal();
    if (message == 'close') _close();
  }

  @override
  Widget build(BuildContext context) {
    final t = context.vd;
    final shown = _route._shown;
    final page = IgnorePointer(
      ignoring: !shown,
      child: ExcludeSemantics(
        excluding: !shown,
        // Not quite 0, so the platform view is attached while it loads.
        child: AnimatedOpacity(
          opacity: shown ? 1 : 0.01,
          duration: VdMotion.of(context).standard,
          child: Stack(
            fit: StackFit.expand,
            children: [
              ColoredBox(color: t.scrim),
              _route.surface(
                context,
                SeasonSurfaceArgs(
                  html: _route.html,
                  onMessage: _message,
                  onLoaded: _reveal,
                ),
              ),
              SafeArea(
                child: Align(
                  alignment: Alignment.topRight,
                  child: Padding(
                    padding: const EdgeInsets.all(8),
                    child: IconButton(
                      tooltip: 'Đóng',
                      onPressed: _close,
                      style: IconButton.styleFrom(
                        fixedSize: const Size(48, 48),
                        backgroundColor: t.surface,
                        foregroundColor: t.ink,
                      ),
                      icon: const Icon(Icons.close),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (!shown) return page;
    // The clock and battery over the artwork, which follows the app's theme.
    return StatusBarIcons.onPage(context, child: page);
  }
}
