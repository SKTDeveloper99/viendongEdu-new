import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/remote/app_settings.dart';
import '../../services/app_session.dart';
import 'gate_api.dart';
import 'gate_screen.dart';

/// Shows the server's gate over [child] until the person confirms it on this
/// phone. Fails open: no gate, a prefs error or a failed post never traps
/// anyone. [child] is built only while no gate is showing.
class GateHost extends StatefulWidget {
  final Widget child;

  /// Test seams; the defaults are the signed-in account, the real post and
  /// the same sign-out the homes use.
  final String Function()? accountId;
  final Future<void> Function(String id)? ack;
  final Future<void> Function(BuildContext context)? onLogout;

  const GateHost({
    super.key,
    required this.child,
    this.accountId,
    this.ack,
    this.onLogout,
  });

  /// Gate ids put off with "Để sau" in this app session.
  static final Set<String> _skipped = {};

  @visibleForTesting
  static void resetSession() => _skipped.clear();

  @override
  State<GateHost> createState() => _GateHostState();
}

class _GateHostState extends State<GateHost> {
  final _homeKey = GlobalKey();

  /// Gate id whose local key was read, and whether it says done.
  String? _checkedId;
  bool _done = false;
  bool _checking = false;

  String _account() {
    try {
      final s = AppSession.instance;
      return (widget.accountId ??
          () => s.userId ?? s.mssv ?? s.teacherId ?? s.teacherCode ?? '')();
    } catch (_) {
      return '';
    }
  }

  String _key(String id) => 'gate_done_${_account()}_$id';

  Future<void> _check(String id) async {
    _checking = true;
    var done = false;
    try {
      final p = await SharedPreferences.getInstance();
      done = p.getBool(_key(id)) ?? false;
    } catch (_) {
      done = true; // fail open
    }
    if (!mounted) return;
    setState(() {
      _checking = false;
      _checkedId = id;
      _done = done;
    });
  }

  Future<void> _confirm(String id) async {
    setState(() {
      _checkedId = id;
      _done = true;
    });
    try {
      final p = await SharedPreferences.getInstance();
      await p.setBool(_key(id), true);
    } catch (_) {}
    try {
      await (widget.ack ?? GateApi.ack)(id);
    } catch (_) {} // never blocks; nothing queued
  }

  Future<void> _logout() async {
    final custom = widget.onLogout;
    if (custom != null) return custom(context);
    final nav = Navigator.of(context);
    await AppSession.instance.clear();
    nav.pushNamedAndRemoveUntil('/login', (_) => false);
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: AppSettings.changes,
      builder: (context, _, _) {
        final gate = AppSettings.current.gate;
        final id = '${gate?['id'] ?? ''}';
        if (gate == null || id.isEmpty || GateHost._skipped.contains(id)) {
          return _layers(null);
        }
        if (_checkedId != id) {
          if (!_checking) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted && _checkedId != id && !_checking) _check(id);
            });
          }
          return _layers(const SizedBox.expand());
        }
        if (_done) return _layers(null);
        return _layers(
          GateScreen(
            gate: gate,
            onConfirm: () => _confirm(id),
            onSkip: () => setState(() => GateHost._skipped.add(id)),
            onLogout: _logout,
          ),
        );
      },
    );
  }

  /// While anything is on top the home is not built at all: a home that runs
  /// underneath can push its own screens over the gate (the student home's
  /// must-read notice did, seen on the simulator 2026-12-06). The home is
  /// built once the gate is gone.
  Widget _layers(Widget? top) =>
      top ?? KeyedSubtree(key: _homeKey, child: widget.child);
}
