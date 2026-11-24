import 'package:flutter/widgets.dart';

/// Whether coming back to the app should reload a home screen.
///
/// Only after the app was really in the background (paused or hidden). iOS
/// also reports inactive → resumed for Control Center, the notification
/// shade, a permission dialog or a call banner, and every return from the
/// camera or photo picker resumed the home under the open screen too: each
/// fired 4–6 requests. At most once per [minGap] as well.
class ResumeGate {
  ResumeGate({
    this.minGap = const Duration(seconds: 30),
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now;

  final Duration minGap;
  final DateTime Function() _now;
  bool _away = false;
  DateTime? _last;

  bool shouldRefresh(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      _away = true;
      return false;
    }
    if (state != AppLifecycleState.resumed || !_away) return false;
    _away = false;
    final t = _now();
    final last = _last;
    if (last != null && t.difference(last) < minGap) return false;
    _last = t;
    return true;
  }
}
