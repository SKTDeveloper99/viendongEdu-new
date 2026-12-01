// A student-care bell opens the Viva student page instead of nothing, and
// "Gửi thông báo" offers Dòng lịch / Nhóm only to a sender who has one.
// Fixtures fictional.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:viendongedu2_flutter/core/crm_web/crm_web_target.dart';
import 'package:viendongedu2_flutter/features/bell/bell_screen.dart';
import 'package:viendongedu2_flutter/features/notices/notice_screens.dart';
import 'package:viendongedu2_flutter/services/app_session.dart';
import 'package:viendongedu2_flutter/services/ems_api_service.dart';
import 'package:viendongedu2_flutter/theme/vd_theme.dart';

http.Response _ok(Object body) => http.Response.bytes(
  utf8.encode(jsonEncode(body)),
  200,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

void main() {
  setUp(() => AppSession.instance.emsToken = 'tok');
  tearDown(() {
    EmsApiService.client = http.Client();
    AppSession.instance.emsToken = null;
  });

  testWidgets('a student-care bell opens the Viva student page', (t) async {
    EmsApiService.client = MockClient((req) async {
      if (req.url.path.endsWith('/v1/notifications')) {
        return _ok({
          'notifications': [
            {
              'id': 'n1',
              'kind': 'work',
              'title': 'Câu trả lời chờ duyệt',
              'body': 'Vào Sinh viên quan tâm để duyệt.',
              'created_at': '2026-11-20T10:00:00Z',
              'payload': {'case_id': 'c1', 'event': 'reply'},
            },
          ],
        });
      }
      return _ok({});
    });
    final pushed = <String>[];
    await t.pumpWidget(
      MaterialApp(
        theme: VdTheme.light(),
        home: const BellScreen(),
        onGenerateRoute: (s) {
          pushed.add('${s.name}');
          return MaterialPageRoute(builder: (_) => const Text('trang Viva'));
        },
      ),
    );
    await t.pumpAndSettle();
    expect(find.byIcon(Icons.task_alt), findsOneWidget);
    await t.tap(find.text('Câu trả lời chờ duyệt'));
    await t.pumpAndSettle();
    expect(pushed, [const CrmTarget.students().routeName]);
  });

  testWidgets('Gửi thông báo: no Dòng lịch for a sender who chairs no line', (
    t,
  ) async {
    EmsApiService.client = MockClient(
      (req) async => _ok({
        'lines': [],
        'spaces': [
          {'id': 's1', 'name': 'Nhóm thử'},
        ],
      }),
    );
    await t.pumpWidget(
      MaterialApp(theme: VdTheme.light(), home: const NoticeComposeScreen()),
    );
    await t.pumpAndSettle();
    expect(find.widgetWithText(ChoiceChip, 'Dòng lịch'), findsNothing);
    expect(find.widgetWithText(ChoiceChip, 'Nhóm'), findsOneWidget);
  });
}
