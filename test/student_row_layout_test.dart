// A roster row on a 360 dp phone with a larger text size: the gate scan
// must not run under the Có / Vắng / Khác pills. Fixtures fictional.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:viendongedu2_flutter/features/teacher_attendance/widgets/student_row.dart';
import 'package:viendongedu2_flutter/services/crm_api_service.dart';
import 'package:viendongedu2_flutter/theme/vd_theme.dart';

void main() {
  // The app's real font: the test font's square glyphs overflow anything.
  setUpAll(() async {
    final be = FontLoader('BeVietnamPro');
    for (final w in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
      be.addFont(rootBundle.load('assets/fonts/BeVietnamPro-$w.ttf'));
    }
    await be.load();
  });

  testWidgets('scanned student row fits 360 dp at text size 1.3', (t) async {
    t.view.physicalSize = const Size(720, 1280);
    t.view.devicePixelRatio = 2;
    t.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(t.view.reset);
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    await t.pumpWidget(
      MaterialApp(
        theme: VdTheme.light(),
        home: Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(12),
            child: StudentRow(
              student: EmsRosterStudent(
                mssv: 'TEST260001',
                fullName: 'An Thử Nghiệm',
                scanned: true,
                scannedAt: DateTime.utc(2026, 9, 8, 11, 5),
              ),
              mark: 'present',
              onSelect: (_) {},
              onOpenDetail: () {},
            ),
          ),
        ),
      ),
    );
    expect(t.takeException(), isNull);
    expect(find.text('quẹt 18:05'), findsOneWidget);
  });
}
