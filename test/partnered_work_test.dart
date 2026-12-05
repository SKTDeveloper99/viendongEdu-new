// Việc của tôi: "Việc phối hợp" section (GET /v1/tasks/partnered) and the
// long-press mute (PUT /v1/tasks/:id/mute). Fixtures fictional.
//
//   flutter test test/partnered_work_test.dart
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:viendongedu2_flutter/features/work/my_work_screen.dart';
import 'package:viendongedu2_flutter/models/crm_identity.dart';
import 'package:viendongedu2_flutter/services/app_session.dart';
import 'package:viendongedu2_flutter/services/crm_api_service.dart';
import 'package:viendongedu2_flutter/theme/vd_theme.dart';

http.Response _json(Object body, [int status = 200]) => http.Response.bytes(
  utf8.encode(jsonEncode(body)),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

void main() {
  setUp(() {
    AppSession.instance
      ..emsToken = 'tok'
      ..role = CrmRole.staff
      ..userId = 'me'
      ..isStaff = false
      ..canAssign = false;
  });
  tearDown(() {
    CrmApiService.client = http.Client();
    AppSession.instance
      ..emsToken = null
      ..role = null
      ..userId = null;
  });

  Future<void> pump(WidgetTester t, MockClient c) async {
    CrmApiService.client = c;
    await t.pumpWidget(
      MaterialApp(theme: VdTheme.light(), home: const MyWorkScreen()),
    );
    await t.pumpAndSettle();
  }

  final partnered = {
    'tasks': [
      {
        'task_id': 'p1',
        'title': 'Chuẩn bị lễ khai giảng',
        'due_at': '2026-12-20T10:00:00Z',
        'created_by_name': 'Cô Lan',
        'main_people': [
          {'name': 'Thầy Minh', 'status': 'in_progress'},
        ],
      },
    ],
  };

  testWidgets('lists partnered work and mutes on long-press', (t) async {
    final puts = <String>[];
    await pump(
      t,
      MockClient((req) async {
        final p = req.url.path;
        if (p.endsWith('/v1/tasks/my')) return _json({'tasks': []});
        if (p.endsWith('/v1/tasks/partnered')) return _json(partnered);
        if (p.endsWith('/mute')) {
          puts.add('${req.method} $p ${req.body}');
          return _json({
            'ok': true,
            'my_mute': {'task': true},
          });
        }
        return _json(<String, dynamic>{});
      }),
    );
    expect(find.text('Việc phối hợp (1)'), findsOneWidget);
    await t.tap(find.text('Việc phối hợp (1)'));
    await t.pumpAndSettle();
    expect(find.text('Chuẩn bị lễ khai giảng'), findsOneWidget);
    expect(find.text('Từ Cô Lan'), findsOneWidget);
    await t.longPress(find.text('Chuẩn bị lễ khai giảng'));
    await t.pumpAndSettle();
    await t.tap(find.text('Tắt thông báo việc này'));
    await t.pumpAndSettle();
    expect(puts, ['PUT /api/v1/tasks/p1/mute {"on":true}']);
    expect(find.text('Đã tắt thông báo'), findsOneWidget);
  });

  testWidgets('404 on an older server: section hidden', (t) async {
    await pump(
      t,
      MockClient((req) async {
        final p = req.url.path;
        if (p.endsWith('/v1/tasks/my')) return _json({'tasks': []});
        if (p.endsWith('/v1/tasks/partnered')) {
          return _json({'error': 'Not found'}, 404);
        }
        return _json(<String, dynamic>{});
      }),
    );
    expect(find.textContaining('Việc phối hợp'), findsNothing);
  });

  testWidgets('empty list: section hidden', (t) async {
    await pump(
      t,
      MockClient((req) async {
        final p = req.url.path;
        if (p.endsWith('/v1/tasks/partnered')) return _json({'tasks': []});
        return _json({'tasks': []});
      }),
    );
    expect(find.textContaining('Việc phối hợp'), findsNothing);
  });
}
