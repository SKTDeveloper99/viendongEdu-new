import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:viendongedu2_flutter/features/work/work_switch.dart';
import 'package:viendongedu2_flutter/features/work_home/give_task_screen.dart';
import 'package:viendongedu2_flutter/services/app_session.dart';
import 'package:viendongedu2_flutter/services/crm_api_service.dart';
import 'package:viendongedu2_flutter/theme/vd_theme.dart';

http.Response _json(Object body, [int status = 200]) => http.Response.bytes(
  utf8.encode(jsonEncode(body)),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

Widget _app(Widget child) => MaterialApp(theme: VdTheme.light(), home: child);

void _big(WidgetTester t) {
  t.view.physicalSize = const Size(800, 3000);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
}

void main() {
  setUp(() {
    AppSession.instance
      ..emsToken = 'tok'
      ..userId = 'me';
    WorkSwitch.v2.value = true;
  });
  tearDown(() {
    CrmApiService.client = http.Client();
    WorkSwitch.v2.value = false;
    AppSession.instance
      ..emsToken = null
      ..userId = null;
  });

  testWidgets('Nhiều đầu việc requires two titles and sends ordered items', (
    t,
  ) async {
    _big(t);
    Map? body;
    CrmApiService.client = MockClient((req) async {
      if (req.method == 'POST' && req.url.path.endsWith('/v1/tasks')) {
        body = jsonDecode(req.body) as Map;
        return _json({
          'batch_id': 'B1',
          'task_ids': ['T1', 'T2'],
          'task': {'id': 'T1'},
        }, 201);
      }
      return _json({'error': 'not here'}, 404);
    });
    await t.pumpWidget(
      _app(const GiveTaskScreen(people: {'u1': 'A', 'u2': 'B'})),
    );
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('give-items-toggle')));
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('give-item-title-0')), findsOneWidget);
    expect(find.byKey(const ValueKey('give-item-title-1')), findsOneWidget);
    expect(
      t.widget<FilledButton>(find.byKey(const ValueKey('give-send'))).onPressed,
      isNull,
    );
    await t.enterText(
      find.byKey(const ValueKey('give-item-title-0')),
      'Việc một',
    );
    await t.enterText(
      find.byKey(const ValueKey('give-item-title-1')),
      'Việc hai',
    );
    await t.pump();
    expect(
      t.widget<FilledButton>(find.byKey(const ValueKey('give-send'))).onPressed,
      isNotNull,
    );
    await t.tap(find.byKey(const ValueKey('give-send')));
    await t.pumpAndSettle();
    expect((body!['items'] as List).map((e) => (e as Map)['title']).toList(), [
      'Việc một',
      'Việc hai',
    ]);
    expect((body!['items'] as List), hasLength(2));
    expect(body!.containsKey('due_at'), isFalse);
  });

  testWidgets('the toggle is hidden when v2 is off', (t) async {
    _big(t);
    WorkSwitch.v2.value = false;
    await t.pumpWidget(
      _app(const GiveTaskScreen(people: {'u1': 'A', 'u2': 'B'})),
    );
    expect(find.byKey(const ValueKey('give-items-toggle')), findsNothing);
  });
}
