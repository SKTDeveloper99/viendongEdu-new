import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:viendongedu2_flutter/services/resume_gate.dart';

void main() {
  test('only a real return from the background, at most every 30 s', () {
    var now = DateTime(2026, 11, 24, 8);
    final g = ResumeGate(now: () => now);
    // iOS Control Center / a permission dialog: inactive → resumed.
    expect(g.shouldRefresh(AppLifecycleState.inactive), isFalse);
    expect(g.shouldRefresh(AppLifecycleState.resumed), isFalse);
    // Home button and back.
    g.shouldRefresh(AppLifecycleState.hidden);
    g.shouldRefresh(AppLifecycleState.paused);
    expect(g.shouldRefresh(AppLifecycleState.resumed), isTrue);
    // Out and back again 10 s later (photo picker): no second reload.
    now = now.add(const Duration(seconds: 10));
    g.shouldRefresh(AppLifecycleState.paused);
    expect(g.shouldRefresh(AppLifecycleState.resumed), isFalse);
    now = now.add(const Duration(seconds: 25));
    g.shouldRefresh(AppLifecycleState.paused);
    expect(g.shouldRefresh(AppLifecycleState.resumed), isTrue);
  });
}
