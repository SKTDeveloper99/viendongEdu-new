// Bell "Đọc hết": POST /v1/notifications/mark-all-read, hidden when nothing
// is unread. Fixtures fictional.
//
//   flutter test test/bell_read_all_test.dart
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:viendongedu2_flutter/features/bell/bell_screen.dart';
import 'package:viendongedu2_flutter/services/app_session.dart';
import 'package:viendongedu2_flutter/services/crm_api_service.dart';
import 'package:viendongedu2_flutter/theme/vd_theme.dart';

http.Response _json(Object body) => http.Response.bytes(
  utf8.encode(jsonEncode(body)),
  200,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

void main() {
  tearDown(() {
    CrmApiService.client = http.Client();
    AppSession.instance.emsToken = null;
  });

  Future<void> pump(
    WidgetTester t,
    bool Function() readAll,
    List<String> hits,
  ) async {
    AppSession.instance.emsToken = 'tok';
    CrmApiService.client = MockClient((req) async {
      hits.add('${req.method} ${req.url.path}');
      if (req.url.path.endsWith('/mark-all-read')) {
        return _json({'ok': true, 'updated': 1});
      }
      if (req.url.path.endsWith('/v1/notifications')) {
        return _json({
          'notifications': [
            {
              'id': 'n1',
              'kind': 'user',
              'title': 'Việc mới',
              'body': 'Nội dung',
              'created_at': '2026-11-20T10:00:00Z',
              'read_at': readAll() ? '2026-11-20T11:00:00Z' : null,
              'payload': {'task_id': 't1'},
            },
          ],
        });
      }
      return _json(<String, dynamic>{});
    });
    await t.pumpWidget(
      MaterialApp(theme: VdTheme.light(), home: const BellScreen()),
    );
    await t.pumpAndSettle();
  }

  testWidgets('Đọc hết posts once, snacks, and hides itself', (t) async {
    var done = false;
    final hits = <String>[];
    await pump(t, () => done, hits);
    expect(find.text('Đọc hết'), findsOneWidget);
    done = true;
    await t.tap(find.text('Đọc hết'));
    await t.pumpAndSettle();
    expect(
      hits.where((h) => h == 'POST /api/v1/notifications/mark-all-read').length,
      1,
    );
    expect(find.text('Đã đánh dấu đã đọc'), findsOneWidget);
    expect(find.text('Đọc hết'), findsNothing);
    await t.pump(const Duration(seconds: 5));
  });

  testWidgets('nothing unread: no Đọc hết', (t) async {
    await pump(t, () => true, <String>[]);
    expect(find.text('Đọc hết'), findsNothing);
  });
}
