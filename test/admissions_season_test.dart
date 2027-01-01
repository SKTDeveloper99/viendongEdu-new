import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:viendongedu2_flutter/features/tuyensinh/admissions_season.dart';

void main() {
  testWidgets('selects months and separates draft from historical reference', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: AdmissionsSeason(
              season: {
                'target': [
                  64,
                  56,
                  64,
                  264,
                  64,
                  792,
                  1116,
                  1428,
                  472,
                  72,
                  164,
                  64,
                ],
                'months': {
                  '2026-01': {'cd15': 12, 'other': 0},
                  '2026-02': {'cd15': 20},
                },
                'dossiers': {'total': 70, 'assigned': 60},
                'as_of': '2027-01-01T00:00:00Z',
              },
            ),
          ),
        ),
      ),
    );
    expect(find.text('4.620'), findsOneWidget);
    expect(find.text('12'), findsOneWidget);
    expect(find.text('0'), findsOneWidget);
    expect(find.text('10'), findsOneWidget);
    expect(find.textContaining('01/01/2027 07:00'), findsOneWidget);
    await tester.tap(find.text('Tháng 2'));
    await tester.pump();
    expect(find.text('20'), findsOneWidget);
    expect(find.text('Chưa rõ'), findsOneWidget);
    await tester.tap(find.text('Tháng 12'));
    await tester.pump();
    expect(find.text('Mục tiêu T12'), findsOneWidget);
    expect(find.text('64'), findsOneWidget);
    expect(find.text('Chưa rõ'), findsNWidgets(2));
  });

  testWidgets(
    'unknown source does not display stale reference values on narrow screen',
    (tester) async {
      tester.view.physicalSize = const Size(320, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: AdmissionsSeason(
                season: {
                  'unknown': true,
                  'target': [0],
                  'months': {
                    '2026-01': {'cd15': 99},
                  },
                  'dossiers': {'total': 50, 'assigned': 20},
                },
              ),
            ),
          ),
        ),
      );
      expect(find.text('99'), findsNothing);
      expect(find.text('0'), findsOneWidget);
      expect(find.text('Chưa rõ'), findsNWidgets(6));
      expect(tester.takeException(), isNull);
    },
  );
}
