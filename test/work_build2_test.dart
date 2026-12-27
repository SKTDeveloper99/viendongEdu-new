// Công việc Build 2 (server switch PHONE_WORK_V2): the fuller Giao việc form,
// Cần duyệt with Duyệt nhiều, add/remove people on a piece, biệt danh.
// All of it stays hidden while the switch is off.
//
//   flutter test test/work_build2_test.dart
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:viendongedu2_flutter/features/work/bulk_review_screen.dart';
import 'package:viendongedu2_flutter/features/work/my_work_screen.dart';
import 'package:viendongedu2_flutter/features/work/nickname_screen.dart';
import 'package:viendongedu2_flutter/features/work/piece_screen.dart';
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
      ..userId = 'me'
      ..isStaff = true
      ..canAssign = true;
  });
  tearDown(() {
    CrmApiService.client = http.Client();
    WorkSwitch.v2.value = false;
    WorkSwitch.canPrivate.value = false;
    AppSession.instance
      ..emsToken = null
      ..userId = null
      ..isStaff = false
      ..canAssign = false;
  });

  test('the switch is read from /auth/app/me and is off without it', () {
    WorkSwitch.readMe({});
    expect(WorkSwitch.v2.value, isFalse);
    WorkSwitch.readMe({
      'switches': {'work_v2': true},
    });
    expect(WorkSwitch.v2.value, isTrue);
    WorkSwitch.readMe({
      'switches': {'work_v2': false},
    });
    expect(WorkSwitch.v2.value, isFalse);
  });

  testWidgets('Giao việc with the switch off has none of the new fields', (
    t,
  ) async {
    _big(t);
    await t.pumpWidget(
      _app(const GiveTaskScreen(people: {'u1': 'A', 'u2': 'B'})),
    );
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('give-priority')), findsNothing);
    expect(find.byKey(const ValueKey('give-mode')), findsNothing);
    expect(find.byKey(const ValueKey('give-nicknames')), findsNothing);
  });

  testWidgets('Giao việc: priority, review, files, one piece each, a nickname '
      'pick, and the file goes to the whole đợt', (t) async {
    _big(t);
    WorkSwitch.v2.value = true;
    Map? body;
    final uploads = <String>[];
    CrmApiService.client = MockClient((req) async {
      final p = req.url.path;
      if (p.endsWith('/v1/nicknames')) {
        return _json({
          'nicknames': [
            {'person_user_id': 'u3', 'nickname': 'anh Ba', 'full_name': 'Ba'},
          ],
        });
      }
      if (req.method == 'POST' && p.endsWith('/v1/tasks')) {
        body = jsonDecode(req.body) as Map;
        return _json({
          'ok': true,
          'mode': 'separate',
          'batch_id': 'B1',
          'task_ids': ['T1', 'T2', 'T3'],
          'task': {'id': 'T1'},
        }, 201);
      }
      if (p.endsWith('/v1/tasks/batches/B1/source-files')) {
        uploads.add('batch');
        return _json({'ok': true}, 201);
      }
      return _json({'error': 'not here'}, 404);
    });
    Future<List<int>> bytes() async => utf8.encode('x');
    await t.pumpWidget(
      _app(
        GiveTaskScreen(
          people: const {'u1': 'A', 'u2': 'B'},
          pickFiles: () async => [(name: 'De.docx', size: 1, read: bytes)],
        ),
      ),
    );
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField).first, '[THỬ] Nộp bảng điểm');
    await t.tap(find.byKey(const ValueKey('nick-pick-u3')));
    await t.pumpAndSettle();
    await t.ensureVisible(find.byKey(const ValueKey('give-mode')));
    await t.tap(find.text('Mỗi người một việc'));
    await t.tap(find.byKey(const ValueKey('give-review')));
    await t.tap(find.byKey(const ValueKey('give-minfiles-more')));
    await t.pumpAndSettle();
    await t.ensureVisible(find.byKey(const ValueKey('give-attach')));
    await t.tap(find.byKey(const ValueKey('give-attach')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('attach-file')));
    await t.pumpAndSettle();
    await t.ensureVisible(find.byKey(const ValueKey('give-send')));
    await t.tap(find.byKey(const ValueKey('give-send')));
    await t.pumpAndSettle();
    expect(body!['assignment_mode'], 'separate');
    expect(body!['requires_review'], false);
    expect(body!['min_submission_files'], 1);
    expect(body!['priority'], 'normal');
    expect((body!['assignee_user_ids'] as List).toSet(), {'u1', 'u2', 'u3'});
    expect(uploads, ['batch']);
  });

  testWidgets('Duyệt nhiều ticks hand-ins and says which one was refused', (
    t,
  ) async {
    _big(t);
    Map? sent;
    CrmApiService.client = MockClient((req) async {
      final p = req.url.path;
      if (p.endsWith('/v1/tasks/review-queue') && req.method == 'GET') {
        return _json({
          'max_batch': 50,
          'groups': [
            {
              'task_id': 'T1',
              'title': 'Nộp bảng điểm',
              'items': [
                {
                  'assignment_id': 'A1',
                  'person_name': 'Lan',
                  'submitted_at': '2030-05-01T03:00:00.000Z',
                  'bulk_ok': true,
                },
                {'assignment_id': 'A2', 'person_name': 'Mai', 'bulk_ok': true},
                {
                  'assignment_id': 'A3',
                  'person_name': 'Trực',
                  'bulk_ok': false,
                },
              ],
            },
          ],
        });
      }
      if (p.endsWith('/review-queue/bulk')) {
        sent = jsonDecode(req.body) as Map;
        return _json({
          'ok': true,
          'done_count': 1,
          'done': ['A1'],
          'failed': [
            {'assignment_id': 'A2', 'error': 'Không có quyền duyệt'},
          ],
        });
      }
      return _json({'error': 'not here'}, 404);
    });
    await t.pumpWidget(_app(const BulkReviewScreen()));
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('bulk-A3')), findsNothing); // duty report
    await t.tap(find.byKey(const ValueKey('bulk-all')));
    await t.pumpAndSettle();
    expect(find.text('Duyệt 2 bài'), findsOneWidget);
    await t.tap(find.byKey(const ValueKey('bulk-approve')));
    await t.pumpAndSettle();
    expect(sent!['action'], 'accept');
    expect((sent!['items'] as List).map((i) => (i as Map)['assignment_id']), [
      'A1',
      'A2',
    ]);
    expect(find.textContaining('Không có quyền duyệt'), findsOneWidget);
  });

  testWidgets('Duyệt nhiều says so when the account may not use it', (t) async {
    CrmApiService.client = MockClient(
      (_) async => _json({'error': 'Access denied'}, 403),
    );
    await t.pumpWidget(_app(const BulkReviewScreen()));
    await t.pumpAndSettle();
    expect(find.textContaining('chưa mở cho tài khoản này'), findsOneWidget);
  });

  testWidgets('Biệt danh: listed, changed and taken off', (t) async {
    final calls = <String>[];
    CrmApiService.client = MockClient((req) async {
      final p = req.url.path;
      if (req.method == 'GET' && p.endsWith('/v1/nicknames')) {
        return _json({
          'nicknames': [
            {'person_user_id': 'u3', 'nickname': 'anh Ba', 'full_name': 'Ba'},
          ],
        });
      }
      calls.add('${req.method} ${req.url.path} ${req.body}');
      return _json({'ok': true});
    });
    await t.pumpWidget(_app(const NicknameScreen()));
    await t.pumpAndSettle();
    expect(find.text('anh Ba'), findsOneWidget);
    await t.tap(find.byKey(const ValueKey('nick-u3')));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const ValueKey('nick-field')), 'anh Tư');
    await t.tap(find.byKey(const ValueKey('nick-save')));
    await t.pumpAndSettle();
    await t.tap(find.byIcon(Icons.close));
    await t.pumpAndSettle();
    expect(calls, [
      'PUT /api/v1/nicknames/u3 {"nickname":"anh Tư"}',
      'DELETE /api/v1/nicknames/u3 ',
    ]);
  });

  testWidgets('a piece: the giver adds and removes people only with the '
      'switch on', (t) async {
    _big(t);
    final calls = <String>[];
    CrmApiService.client = MockClient((req) async {
      final p = req.url.path;
      if (p.endsWith('/v1/tasks/T1') && req.method == 'GET') {
        return _json({
          'task': {
            'id': 'T1',
            'title': 'Báo cáo',
            'created_by': 'me',
            'requires_review': true,
            'assignments': [
              {
                'id': 'A1',
                'teacher_name': 'Lan',
                'assignee_user_id': 'U1',
                'status': 'in_progress',
              },
              {
                'id': 'A2',
                'teacher_name': 'Ba',
                'assignee_user_id': 'U2',
                'status': 'assigned',
              },
            ],
          },
        });
      }
      if (p.endsWith('/comments')) return _json({'comments': []});
      if (req.method == 'DELETE') {
        calls.add('DELETE ${req.url.path}');
        return _json({'ok': true});
      }
      return _json({'error': 'not here'}, 404);
    });
    await t.pumpWidget(_app(const PieceScreen(taskId: 'T1')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('piece-edit')));
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('piece-add-people')), findsNothing);
    expect(find.byKey(const ValueKey('piece-remove-A1')), findsNothing);
    await t.tap(find.text('Đóng'));
    await t.pumpAndSettle();

    WorkSwitch.v2.value = true;
    await t.pumpWidget(_app(const SizedBox()));
    await t.pumpWidget(_app(const PieceScreen(taskId: 'T1')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('piece-edit')));
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('piece-add-people')), findsOneWidget);
    await t.ensureVisible(find.byKey(const ValueKey('piece-remove-A1')));
    await t.tap(find.byKey(const ValueKey('piece-remove-A1')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('piece-remove-ok')));
    await t.pumpAndSettle();
    expect(calls, ['DELETE /api/v1/tasks/T1/assignees/U1']);
  });

  testWidgets('Việc của tôi: Cần duyệt and Duyệt nhiều only with the switch', (
    t,
  ) async {
    _big(t);
    var on = false;
    CrmApiService.client = MockClient((req) async {
      final p = req.url.path;
      if (p.endsWith('/auth/app/me')) {
        return _json({
          'counts': {},
          'switches': {'work_v2': on},
        });
      }
      if (p.endsWith('/v1/tasks/my') ||
          p.endsWith('/v1/tasks') ||
          p.endsWith('/v1/tasks/partnered')) {
        return _json({'tasks': []});
      }
      return _json({'error': 'not here'}, 404);
    });
    await t.pumpWidget(_app(const MyWorkScreen(initialTab: 1)));
    await t.pumpAndSettle();
    expect(find.textContaining('Chờ duyệt'), findsWidgets);
    expect(find.byKey(const ValueKey('work-bulk')), findsNothing);
    expect(find.byKey(const ValueKey('work-nicknames')), findsNothing);

    on = true;
    await t.pumpWidget(_app(const SizedBox()));
    await t.pumpWidget(_app(const MyWorkScreen(initialTab: 1)));
    await t.pumpAndSettle();
    expect(find.textContaining('Cần duyệt'), findsWidgets);
    expect(find.byKey(const ValueKey('work-bulk')), findsOneWidget);
    expect(find.byKey(const ValueKey('work-nicknames')), findsOneWidget);
  });
}
