// The scroll time picker that replaces the clock dial.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:viendongedu2_flutter/components/time_wheel_sheet.dart';
import 'package:viendongedu2_flutter/theme/vd_theme.dart';

void main() {
  TimeOfDay? got;
  Future<void> open(WidgetTester t, TimeOfDay at, {bool dark = false}) async {
    got = null;
    t.view.physicalSize = const Size(320, 568);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        theme: dark ? VdTheme.dark() : VdTheme.light(),
        builder: (c, w) => MediaQuery(
          data: MediaQuery.of(
            c,
          ).copyWith(textScaler: const TextScaler.linear(1.3)),
          child: w!,
        ),
        home: Builder(
          builder: (c) => Scaffold(
            body: TextButton(
              onPressed: () async => got = await pickTimeOfDay(c, initial: at),
              child: const Text('mở'),
            ),
          ),
        ),
      ),
    );
    await t.tap(find.text('mở'));
    await t.pumpAndSettle();
  }

  Future<void> ok(WidgetTester t) async {
    await t.ensureVisible(find.byKey(const ValueKey('time-ok')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('time-ok')));
    await t.pumpAndSettle();
  }

  testWidgets('scrolling both wheels changes hour and minute', (t) async {
    await open(t, const TimeOfDay(hour: 17, minute: 0));
    await t.drag(find.byKey(const ValueKey('time-Giờ')), const Offset(0, 96));
    await t.pumpAndSettle();
    await t.drag(find.byKey(const ValueKey('time-Phút')), const Offset(0, -96));
    await t.pumpAndSettle();
    await ok(t);
    expect(got, const TimeOfDay(hour: 15, minute: 10));
  });

  testWidgets('tapping a number picks it', (t) async {
    await open(t, const TimeOfDay(hour: 17, minute: 0));
    await t.tap(find.text('18'));
    await t.pumpAndSettle();
    await ok(t);
    expect(got, const TimeOfDay(hour: 18, minute: 0));
  });

  testWidgets('one tap on a usual time; an odd minute is kept', (t) async {
    await open(t, const TimeOfDay(hour: 9, minute: 37), dark: true);
    expect(find.text('Chọn 09:37'), findsOneWidget);
    await t.ensureVisible(find.widgetWithText(ActionChip, '11:30'));
    await t.tap(find.widgetWithText(ActionChip, '11:30'));
    await t.pumpAndSettle();
    await ok(t);
    expect(got, const TimeOfDay(hour: 11, minute: 30));
  });

  testWidgets('Đóng changes nothing', (t) async {
    await open(t, const TimeOfDay(hour: 17, minute: 0));
    await t.ensureVisible(find.text('Đóng'));
    await t.tap(find.text('Đóng'));
    await t.pumpAndSettle();
    expect(got, isNull);
  });
}
