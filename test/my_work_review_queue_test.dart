// "Chờ duyệt" for an assigner whose role may not list GET /v1/tasks
// (routes/tasks/tasks.js: admin and vice_admin only): the hand-ins the home's
// own queue (/auth/app/me counts) holds for them still show. Fixtures fictional.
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
      ..isStaff = true
      ..canAssign = true;
  });
  tearDown(() {
    CrmApiService.client = http.Client();
    AppSession.instance
      ..emsToken = null
      ..role = null
      ..userId = null
      ..isStaff = false
      ..canAssign = false;
  });

  testWidgets('given list refused: the home queue still fills Chờ duyệt', (
    t,
  ) async {
    CrmApiService.client = MockClient((req) async {
      final p = req.url.path;
      if (p.endsWith('/v1/tasks/my')) return _json({'tasks': []});
      if (p.endsWith('/v1/tasks')) {
        return _json({'error': 'Access denied'}, 403);
      }
      if (p.endsWith('/auth/app/me')) {
        return _json({
          'counts': {
            'queue': [
              {
                'kind': 'review',
                'task_id': 'T9',
                'title': 'Báo cáo thử nghiệm',
                'person': 'Người nộp thử',
              },
            ],
          },
        });
      }
      return _json({}, 404);
    });
    await t.pumpWidget(
      MaterialApp(
        theme: VdTheme.light(),
        home: const MyWorkScreen(initialTab: 1),
      ),
    );
    await t.pumpAndSettle();
    expect(find.text('Báo cáo thử nghiệm'), findsOneWidget);
    expect(find.textContaining('chưa mở cho tài khoản này'), findsNothing);
    // Tôi giao still says why it is empty.
    await t.tap(find.textContaining('Tôi giao'));
    await t.pumpAndSettle();
    expect(find.textContaining('chưa mở cho tài khoản này'), findsOneWidget);
  });
}
