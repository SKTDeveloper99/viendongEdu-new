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
  });
  tearDown(() {
    CrmApiService.client = http.Client();
    WorkSwitch.v2.value = false;
    WorkSwitch.canPrivate.value = false;
    AppSession.instance
      ..emsToken = null
      ..userId = null;
  });

  testWidgets('switch off hides every new key', (t) async {
    _big(t);
    await t.pumpWidget(_app(const GiveTaskScreen()));
    for (final key in [
      'give-groups',
      'give-private',
      'give-viewers',
      'give-link',
      'give-token-person',
    ]) {
      expect(find.byKey(ValueKey(key)), findsNothing);
    }
  });

  testWidgets('group selection adds its members to receivers', (t) async {
    _big(t);
    WorkSwitch.v2.value = true;
    var gets = 0;
    CrmApiService.client = MockClient((req) async {
      if (req.method == 'GET' &&
          req.url.path.endsWith('/v1/directory/assignable')) {
        gets++;
        return _json({
          'people': [
            {'user_id': 'u1', 'name': 'Lan'},
            {'user_id': 'me', 'name': 'Me'},
          ],
          'groups': [
            {
              'key': 'g1',
              'kind': 'team',
              'label': 'Khoa Toán',
              'member_ids': ['u1', 'me'],
            },
          ],
        });
      }
      return _json({'error': 'not here'}, 404);
    });
    await t.pumpWidget(_app(const GiveTaskScreen()));
    await t.tap(find.byKey(const ValueKey('give-groups')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('give-group-g1')));
    await t.tap(find.text('Thêm'));
    await t.pumpAndSettle();
    expect(find.text('Lan'), findsWidgets);
    expect(gets, 1);
  });

  testWidgets('private fields, tokens and link are sent', (t) async {
    _big(t);
    WorkSwitch.v2.value = true;
    Map? body;
    CrmApiService.client = MockClient((req) async {
      if (req.method == 'POST' && req.url.path.endsWith('/v1/tasks')) {
        body = jsonDecode(req.body) as Map;
        return _json({
          'task': {'id': 'T1'},
        }, 201);
      }
      return _json({'ok': true});
    });
    await t.pumpWidget(_app(const GiveTaskScreen(people: {'u1': 'A'})));
    expect(find.byKey(const ValueKey('give-private')), findsNothing);
    WorkSwitch.canPrivate.value = true;
    await t.pumpWidget(_app(const GiveTaskScreen(people: {'u1': 'A'})));
    await t.enterText(find.byType(TextField).first, 'Title');
    await t.tap(find.byKey(const ValueKey('give-private')));
    await t.tap(find.byKey(const ValueKey('give-token-person')));
    await t.enterText(
      find.byKey(const ValueKey('give-link')),
      'https://example.com',
    );
    await t.tap(find.byKey(const ValueKey('give-send')));
    await t.pumpAndSettle();
    expect(body!['visibility'], 'private');
    expect(body!['title_tokens'], ['person']);
    expect(
      body!['description'],
      endsWith('<!--task-link:https%3A%2F%2Fexample.com-->'),
    );
  });

  testWidgets('non-http link is not sent', (t) async {
    _big(t);
    WorkSwitch.v2.value = true;
    Map? body;
    CrmApiService.client = MockClient((req) async {
      if (req.method == 'POST' && req.url.path.endsWith('/v1/tasks')) {
        body = jsonDecode(req.body) as Map;
        return _json({
          'task': {'id': 'T1'},
        }, 201);
      }
      return _json({'ok': true});
    });
    await t.pumpWidget(_app(const GiveTaskScreen(people: {'u1': 'A'})));
    await t.enterText(find.byType(TextField).first, 'Title');
    await t.enterText(
      find.byKey(const ValueKey('give-link')),
      'javascript:alert(1)',
    );
    await t.tap(find.byKey(const ValueKey('give-send')));
    await t.pumpAndSettle();
    expect(body!.containsKey('description'), isFalse);
  });
}
