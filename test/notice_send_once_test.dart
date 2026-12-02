// "Gửi thông báo" after a lost answer: the resend carries the same
// client_request_id (CRM lib/request-once.js answers it once and rings nobody
// again); changed text gets a new one. Fixtures fictional.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:viendongedu2_flutter/features/notices/notice_screens.dart';
import 'package:viendongedu2_flutter/features/work/work_api.dart';
import 'package:viendongedu2_flutter/services/app_session.dart';
import 'package:viendongedu2_flutter/services/crm_api_service.dart';
import 'package:viendongedu2_flutter/theme/vd_theme.dart';

void main() {
  test('RequestIds: same content keeps its id, new content gets a new one', () {
    final ids = RequestIds();
    final a = ids.forContent([
      'Họp lúc 9 giờ',
      {'kind': 'space', 'id': 's1'},
    ]);
    expect(
      ids.forContent([
        'Họp lúc 9 giờ',
        {'kind': 'space', 'id': 's1'},
      ]),
      a,
    );
    final b = ids.forContent([
      'Họp lúc 10 giờ',
      {'kind': 'space', 'id': 's1'},
    ]);
    expect(b, isNot(a));
    expect(RegExp(r'^[A-Za-z0-9_-]{8,100}$').hasMatch(b), isTrue);
    // After a success the same words later are a new post, with a new id.
    ids.sent();
    expect(
      ids.forContent([
        'Họp lúc 10 giờ',
        {'kind': 'space', 'id': 's1'},
      ]),
      isNot(b),
    );
  });

  tearDown(() {
    CrmApiService.client = http.Client();
    AppSession.instance.emsToken = null;
  });

  testWidgets('a resend after a lost answer reuses the request id', (t) async {
    AppSession.instance.emsToken = 'test-token';
    final posted = <Map<String, dynamic>>[];
    CrmApiService.client = MockClient((req) async {
      if (req.method == 'POST') {
        posted.add(jsonDecode(req.body) as Map<String, dynamic>);
        throw http.ClientException('test-timeout');
      }
      return http.Response('{}', 200);
    });
    await t.pumpWidget(
      MaterialApp(
        theme: VdTheme.light(),
        home: const NoticeComposeScreen(
          preset: {'kind': 'space', 'id': 's1', 'name': 'Nhóm thử'},
        ),
      ),
    );
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField).last, 'Họp lúc 9 giờ');
    await t.pump();
    await t.tap(find.text('Gửi'));
    await t.pumpAndSettle();
    await t.tap(find.text('Gửi'));
    await t.pumpAndSettle();
    await t.tap(find.text('Vẫn gửi'));
    await t.pumpAndSettle();
    expect(posted, hasLength(2));
    expect(posted[0]['client_request_id'], isNotNull);
    expect(posted[1]['client_request_id'], posted[0]['client_request_id']);
  });
}
