// The server's `motion` setting (AppSettings) drives VdMotion: `off` is the
// phone's reduce-motion, `calm` keeps transitions and drops the decoration.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:viendongedu2_flutter/core/remote/app_settings.dart';
import 'package:viendongedu2_flutter/theme/vd_motion.dart';

void main() {
  tearDown(() => AppSettings.apply(AppSettings.defaults));

  Future<VdMotion> read(WidgetTester t, String motion) async {
    AppSettings.apply(AppSettings(motion: motion));
    late VdMotion m;
    await t.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (c) {
            m = VdMotion.of(c);
            return const SizedBox();
          },
        ),
      ),
    );
    return m;
  }

  testWidgets('full: everything moves as built', (t) async {
    final m = await read(t, 'full');
    expect(m.reduced, isFalse);
    expect(m.standard, isNot(Duration.zero));
    expect(m.staggerDelay(3), isNot(Duration.zero));
  });

  testWidgets('calm: transitions stay, decoration stops', (t) async {
    final m = await read(t, 'calm');
    expect(m.reduced, isFalse);
    expect(m.standard, isNot(Duration.zero));
    expect(m.staggerDelay(3), Duration.zero);
    expect(m.countUp, Duration.zero);
    expect(m.doodle, Duration.zero);
  });

  testWidgets('off: no motion at all', (t) async {
    final m = await read(t, 'off');
    expect(m.reduced, isTrue);
    expect(m.standard, Duration.zero);
    expect(m.quick, Duration.zero);
  });
}
