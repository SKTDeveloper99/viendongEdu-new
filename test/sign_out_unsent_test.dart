// Đăng xuất with unsent attendance or teaching reports: they stay on the
// phone (sent after the same teacher signs in again), and the teacher is
// told first and may stay.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:viendongedu2_flutter/features/work_home/work_home_screen.dart';
import 'package:viendongedu2_flutter/theme/vd_theme.dart';

void main() {
  Future<bool?> tapSignOut(WidgetTester t, int unsent, String answer) async {
    bool? result;
    await t.pumpWidget(
      MaterialApp(
        theme: VdTheme.light(),
        home: Builder(
          builder: (ctx) => TextButton(
            onPressed: () async => result = await confirmSignOutWithUnsent(
              ctx,
              unsentCount: () async => unsent,
            ),
            child: const Text('Đăng xuất'),
          ),
        ),
      ),
    );
    await t.tap(find.text('Đăng xuất'));
    await t.pumpAndSettle();
    if (unsent > 0) {
      expect(find.text('Còn $unsent mục chưa gửi'), findsOneWidget);
      await t.tap(find.text(answer));
      await t.pumpAndSettle();
    }
    return result;
  }

  testWidgets('nothing unsent: no question', (t) async {
    expect(await tapSignOut(t, 0, ''), isTrue);
  });

  testWidgets('unsent: Ở lại keeps the session', (t) async {
    expect(await tapSignOut(t, 2, 'Ở lại'), isFalse);
  });

  testWidgets('unsent: Vẫn đăng xuất goes on', (t) async {
    expect(await tapSignOut(t, 1, 'Vẫn đăng xuất'), isTrue);
  });
}
