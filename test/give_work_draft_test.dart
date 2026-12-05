import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:viendongedu2_flutter/features/nhom/nhom_screens.dart'
    show GiveWorkScreen;
import 'package:viendongedu2_flutter/features/work_home/give_task_screen.dart';
import 'package:viendongedu2_flutter/services/app_session.dart';
import 'package:viendongedu2_flutter/services/crm_api_service.dart';
import 'package:viendongedu2_flutter/theme/vd_theme.dart';

const _ask = 'Bỏ việc đang soạn?';

http.Response _json(Object body, [int status = 200]) => http.Response.bytes(
  utf8.encode(jsonEncode(body)),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

/// A home page that opens [screen] on top, so back has somewhere to go.
Future<void> _open(WidgetTester tester, Widget screen) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: VdTheme.light(),
      home: Builder(
        builder: (c) => Scaffold(
          body: TextButton(
            onPressed: () =>
                Navigator.push(c, MaterialPageRoute(builder: (_) => screen)),
            child: const Text('open'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
}

Future<void> _back(WidgetTester tester) async {
  await tester.binding.handlePopRoute();
  await tester.pumpAndSettle();
}

void _suite(
  String name,
  Widget Function() make,
  Type type,
  Future<void> Function(WidgetTester) sendOk,
) {
  group(name, () {
    testWidgets('an empty form leaves at once', (tester) async {
      await _open(tester, make());
      await _back(tester);
      expect(find.byType(type), findsNothing);
      expect(find.text(_ask), findsNothing);
    });

    testWidgets('typed text asks; Tiếp tục soạn keeps the form and the text', (
      tester,
    ) async {
      await _open(tester, make());
      await tester.enterText(find.byType(TextField).first, 'Làm báo cáo');
      await _back(tester);
      expect(find.text(_ask), findsOneWidget);
      await tester.tap(find.text('Tiếp tục soạn'));
      await tester.pumpAndSettle();
      expect(find.text(_ask), findsNothing);
      expect(find.byType(type), findsOneWidget);
      expect(find.text('Làm báo cáo'), findsOneWidget);
    });

    testWidgets('Bỏ leaves', (tester) async {
      await _open(tester, make());
      await tester.enterText(find.byType(TextField).first, 'Làm báo cáo');
      await _back(tester);
      await tester.tap(find.text('Bỏ'));
      await tester.pumpAndSettle();
      expect(find.byType(type), findsNothing);
    });

    testWidgets('the app bar back button asks too', (tester) async {
      await _open(tester, make());
      await tester.enterText(find.byType(TextField).first, 'x');
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(find.text(_ask), findsOneWidget);
    });

    testWidgets('after a send it leaves without the question', (tester) async {
      AppSession.instance.emsToken = 'tok';
      CrmApiService.client = MockClient((req) async {
        if (req.method == 'POST') {
          return _json({
            'task': {'id': 'T1'},
          }, 201);
        }
        return _json({'error': 'x'}, 404);
      });
      await _open(tester, make());
      await sendOk(tester);
      expect(find.text(_ask), findsNothing);
      expect(find.byType(type), findsNothing);
    });
  });
}

void main() {
  tearDown(() {
    CrmApiService.client = http.Client();
    AppSession.instance.emsToken = null;
  });

  _suite(
    'GiveWorkScreen (Nhóm)',
    () => GiveWorkScreen(
      spaceId: 'S1',
      people: const [
        {'user_id': 'u1', 'teacher_name': 'Người A'},
        {'user_id': 'u2', 'teacher_name': 'Người B'},
      ],
    ),
    GiveWorkScreen,
    (tester) async {
      await tester.enterText(find.byType(TextField).first, 'Làm báo cáo');
      await tester.tap(find.widgetWithText(FilledButton, 'Giao việc'));
      await tester.pumpAndSettle();
    },
  );

  _suite(
    'GiveTaskScreen (home)',
    () => const GiveTaskScreen(people: {'u1': 'Người A'}),
    GiveTaskScreen,
    (tester) async {
      await tester.enterText(find.byType(TextField).first, 'Làm báo cáo');
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('give-send')));
      await tester.pumpAndSettle();
    },
  );

  testWidgets('a picked file alone counts as something to lose', (
    tester,
  ) async {
    await _open(
      tester,
      GiveTaskScreen(
        people: const {'u1': 'Người A'},
        pickFiles: () async => [
          (name: 'Bang.xlsx', size: 1, read: () async => [1]),
        ],
      ),
    );
    await tester.tap(find.byKey(const ValueKey('give-attach')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('attach-file')));
    await tester.pumpAndSettle();
    await _back(tester);
    expect(find.text(_ask), findsOneWidget);
  });
}
