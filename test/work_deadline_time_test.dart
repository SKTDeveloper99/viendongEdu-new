// A deadline with a time: the give form's day-and-time pick, and the giver's
// Đổi hạn on the piece screen (PATCH /v1/tasks/:id {due_at}).
//
//   flutter test test/work_deadline_time_test.dart
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:viendongedu2_flutter/features/work/piece_screen.dart';
import 'package:viendongedu2_flutter/features/work/work_api.dart';
import 'package:viendongedu2_flutter/features/work_home/give_task_screen.dart';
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
      ..userId = 'me';
  });
  tearDown(() {
    CrmApiService.client = http.Client();
    AppSession.instance
      ..emsToken = null
      ..userId = null;
  });

  test('the due value is Vietnam wall time with its offset', () {
    expect(vnDueIso(DateTime(2030, 5, 2, 9, 5)), '2030-05-02T09:05:00+07:00');
    final wall = vnWallOfIso('2030-05-01T03:00:00.000Z')!;
    expect(dueWallLabel(wall), '10:00 01/05/2030');
  });

  testWidgets('Giao việc: the deadline is a day and a time', (t) async {
    t.view.physicalSize = const Size(800, 2400);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(theme: VdTheme.light(), home: const GiveTaskScreen()),
    );
    await t.tap(find.text('Chọn hạn (ngày và giờ)'));
    await t.pumpAndSettle();
    await t.tap(find.text('OK')); // the day offered
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('time-ok'))); // the time offered: 17:00
    await t.pumpAndSettle();
    expect(find.textContaining('Hạn 17:00 '), findsOneWidget);
    expect(find.text('Chọn hạn (ngày và giờ)'), findsNothing);
  });

  testWidgets('Đổi hạn sends only the new deadline, day and time', (t) async {
    final patches = <Map>[];
    CrmApiService.client = MockClient((req) async {
      final p = req.url.path;
      if (p.endsWith('/v1/tasks/T1') && req.method == 'GET') {
        return _json({
          'task': {
            'id': 'T1',
            'title': 'Báo cáo',
            'description': 'x',
            'due_at': '2030-05-01T03:00:00.000Z',
            'created_by': 'me',
            'assignments': [
              {'id': 'A1', 'teacher_name': 'Lan', 'status': 'in_progress'},
            ],
          },
        });
      }
      if (p.endsWith('/comments')) return _json({'comments': []});
      if (p.endsWith('/v1/tasks/T1') && req.method == 'PATCH') {
        patches.add(jsonDecode(req.body) as Map);
        return _json({'ok': true});
      }
      return _json({'error': 'not here'}, 404);
    });
    t.view.physicalSize = const Size(800, 2400);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        theme: VdTheme.light(),
        home: const PieceScreen(taskId: 'T1'),
      ),
    );
    await t.pumpAndSettle();
    expect(find.text('Đổi hạn'), findsOneWidget);
    await t.tap(find.byKey(const ValueKey('piece-change-due')));
    await t.pumpAndSettle();
    await t.tap(find.text('2')); // 2 May 2030
    await t.tap(find.text('OK'));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('time-ok'))); // time kept: 10:00
    await t.pumpAndSettle();
    expect(patches, [
      {'due_at': '2030-05-02T10:00:00+07:00'},
    ]);
    expect(find.textContaining('Đã đổi hạn: 10:00 02/05/2030'), findsOneWidget);
  });
}
