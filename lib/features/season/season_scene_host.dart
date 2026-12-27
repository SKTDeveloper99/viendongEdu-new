import 'dart:async';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/remote/app_settings.dart';
import '../../core/remote/app_settings_loader.dart';
import '../../services/app_session.dart';
import '../../theme/vd_motion.dart';
import 'season.dart';
import 'season_html.dart';
import 'season_scene_route.dart';
import 'season_scene_store.dart';
import 'season_webview_surface.dart';

/// Wraps a part of a home screen and opens the season's artwork over it, once
/// per account (or once a day): only from the stored copy, only while the home
/// is the current route and not under a gate. Draws nothing of its own.
class SeasonSceneHost extends StatefulWidget {
  final Widget child;

  /// Test seam: the signed-in account.
  final String? Function()? accountId;

  /// Test seam: what draws the artwork.
  static SeasonSurfaceBuilder surface = seasonWebViewSurface;

  const SeasonSceneHost({super.key, required this.child, this.accountId});

  /// The opening now on screen: never two at once.
  static SeasonSceneRoute? _open;

  /// Artwork that did not load: left alone until a restart or resume.
  static final Set<String> _broken = {};
  static int _brokenWake = 0;
  static bool _hooked = false;

  /// Sign-outs so far: a home from before one never opens anything again.
  static int _signOuts = 0;

  static bool get isOpen => _open?.isActive ?? false;

  /// Puts the artwork over the current screen; it shows once it is ready.
  static void open(
    BuildContext context, {
    required Season season,
    required SeasonFile scene,
    required String html,
    required bool Function() sameAccount,
    required VoidCallback onShown,
    ValueChanged<bool>? onDropped,
  }) {
    if (isOpen) return;
    final role = AppSession.instance.role?.name;
    final motion = VdMotion.of(context);
    final route = SeasonSceneRoute(
      html: prepareSeasonHtml(
        html,
        dark: Theme.of(context).brightness == Brightness.dark,
        still: motion.reduced || motion.calm,
        who: role == 'teacher' || role == 'staff' ? role! : 'student',
      ),
      surface: surface,
      fade: motion.standard,
      mayShow: (c) {
        final s = AppSettings.current.season;
        return (ModalRoute.of(c)?.isCurrent ?? false) &&
            !_gated(c) &&
            s?.id == season.id &&
            s?.scene?.sha256 == scene.sha256 &&
            s!.isLive(SeasonSceneStore.now()) &&
            sameAccount();
      },
      onShown: onShown,
      onDropped: onDropped ?? (_) {},
    );
    _open = route;
    unawaited(Navigator.of(context, rootNavigator: true).push(route));
  }

  /// Under a gate: GateHost keeps the app offstage.
  static bool _gated(BuildContext context) {
    var offstage = false;
    context.visitAncestorElements((e) {
      final w = e.widget;
      if (w is Offstage && w.offstage) offstage = true;
      return !offstage;
    });
    return offstage;
  }

  static void _signedOut() {
    _signOuts++;
    _closeOpen();
  }

  static void _closeOpen() {
    final r = _open;
    _open = null;
    if (r != null && r.isActive) r.navigator?.removeRoute(r);
  }

  @visibleForTesting
  static void reset() {
    _open = null;
    _broken.clear();
    surface = seasonWebViewSurface;
  }

  @override
  State<SeasonSceneHost> createState() => _SeasonSceneHostState();
}

class _SeasonSceneHostState extends State<SeasonSceneHost> {
  /// The shown-key (and day) already settled by this state.
  String? _settled;
  bool _armed = false;
  bool _reading = false;
  Timer? _start;
  final int _since = SeasonSceneHost._signOuts;

  String? get _account => (widget.accountId ?? AppSettingsLoader.cacheKey)();

  @override
  void initState() {
    super.initState();
    if (!SeasonSceneHost._hooked) {
      SeasonSceneHost._hooked = true;
      AppSession.clearHooks.add(SeasonSceneHost._signedOut);
    }
    SeasonSceneStore.start();
    AppSettings.changes.addListener(_changed);
    SeasonSceneStore.wake.addListener(_changed);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Depend on the route, so coming back to the home asks again.
    ModalRoute.of(context);
    _arm();
  }

  @override
  void dispose() {
    AppSettings.changes.removeListener(_changed);
    SeasonSceneStore.wake.removeListener(_changed);
    _start?.cancel();
    super.dispose();
  }

  void _changed() {
    _arm();
    WidgetsBinding.instance.scheduleFrame();
  }

  /// Looks again after the next frame. Never schedules one by itself, so
  /// waiting out a gate costs nothing while the screen is still.
  void _arm() {
    if (_armed || AppSettings.current.season?.scene == null) return;
    _armed = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _armed = false;
      if (mounted) unawaited(_tryShow());
    });
  }

  bool _blocked() =>
      !(ModalRoute.of(context)?.isCurrent ?? false) ||
      SeasonSceneHost._gated(context) ||
      SeasonSceneHost.isOpen;

  Future<void> _tryShow() async {
    final season = AppSettings.current.season;
    final scene = season?.scene;
    if (season == null || scene == null || _reading) return;
    // Sign-out is still finishing and this home is about to go.
    if (_since != SeasonSceneHost._signOuts) return;
    final now = SeasonSceneStore.now();
    if (!season.isLive(now)) {
      _start?.cancel();
      final from = season.from;
      if (from != null && now.isBefore(from)) {
        _start = Timer(from.difference(now), _changed);
      }
      return;
    }
    final account = _account;
    if (account == null) return;
    final key = 'season_shown_v1_${account}_${season.id}';
    final day = '${now.year}-${now.month}-${now.day}';
    final mark = season.daily ? '$key@$day' : key;
    if (_settled == mark || SeasonSceneStore.held.contains(scene.sha256)) {
      return;
    }
    if (SeasonSceneHost._brokenWake != SeasonSceneStore.wake.value) {
      SeasonSceneHost._brokenWake = SeasonSceneStore.wake.value;
      SeasonSceneHost._broken.clear();
    }
    if (SeasonSceneHost._broken.contains(scene.sha256)) return;
    if (_blocked()) return _arm();
    _reading = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      final seen = prefs.getString(key);
      if (seen != null && (!season.daily || seen == day)) {
        _settled = mark;
        return;
      }
      // Things may have moved while reading.
      if (!mounted || AppSettings.current.season?.id != season.id) return;
      if (_blocked()) return _arm();
      final html = SeasonSceneStore.read(scene);
      if (html == null) return;
      _settled = mark;
      SeasonSceneHost.open(
        context,
        season: season,
        scene: scene,
        html: html,
        sameAccount: () => !mounted || _account == account,
        onShown: () => unawaited(prefs.setString(key, day)),
        onDropped: (broken) {
          if (broken) SeasonSceneHost._broken.add(scene.sha256);
          // Not marked: a later chance may show it.
          _settled = null;
          if (mounted) _arm();
        },
      );
    } catch (_) {
      // Unreadable storage: nothing, rather than one on every open.
    } finally {
      _reading = false;
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
