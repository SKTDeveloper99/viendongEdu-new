// The description's light formatting on the Giao việc form (switch work_v2):
// the toolbar, and what is posted.
//
//   flutter test test/give_rich_widget_test.dart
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

void main() {
  setUp(() {
    AppSession.instance
      ..emsToken = 'tok'
      ..userId = 'me';
  });
  tearDown(() {
    CrmApiService.client = http.Client();
    WorkSwitch.v2.value = false;
    AppSession.instance
      ..emsToken = null
      ..userId = null;
  });

  testWidgets('switch off: no toolbar and the text is posted as typed', (
    t,
  ) async {
    t.view.physicalSize = const Size(800, 3000);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    Map? body;
    CrmApiService.client = MockClient((req) async {
      body = jsonDecode(req.body) as Map;
      return _json({
        'task': {'id': 'T1'},
      }, 201);
    });
    await t.pumpWidget(_app(const GiveTaskScreen(people: {'u1': 'A'})));
    expect(find.byKey(const ValueKey('give-bold')), findsNothing);
    await t.enterText(find.byType(TextField).at(0), 'Việc');
    await t.enterText(find.byType(TextField).at(1), '- một\n- hai');
    await t.pumpAndSettle();
    await t.ensureVisible(find.byKey(const ValueKey('give-send')));
    await t.tap(find.byKey(const ValueKey('give-send')));
    await t.pumpAndSettle();
    expect(body!['description'], '- một\n- hai');
  });

  testWidgets('switch on: bullets and bold are posted as the web stores '
      'them', (t) async {
    t.view.physicalSize = const Size(800, 3000);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    WorkSwitch.v2.value = true;
    Map? body;
    CrmApiService.client = MockClient((req) async {
      if (req.method == 'POST' && req.url.path.endsWith('/v1/tasks')) {
        body = jsonDecode(req.body) as Map;
        return _json({
          'task': {'id': 'T1'},
        }, 201);
      }
      return _json({'nicknames': []});
    });
    await t.pumpWidget(_app(const GiveTaskScreen(people: {'u1': 'A'})));
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('give-bold')), findsOneWidget);
    expect(find.byKey(const ValueKey('give-bullets')), findsOneWidget);
    await t.enterText(find.byType(TextField).at(0), 'Việc');
    await t.enterText(find.byType(TextField).at(1), '- một\n- hai');
    await t.pumpAndSettle();
    await t.ensureVisible(find.byKey(const ValueKey('give-send')));
    await t.tap(find.byKey(const ValueKey('give-send')));
    await t.pumpAndSettle();
    expect(
      body!['description'],
      '<!--task-rich-v1--><ul><li>một</li><li>hai</li></ul>',
    );
  });
}
