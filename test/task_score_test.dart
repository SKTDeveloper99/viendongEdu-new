// Mức độ hoàn thành after Duyệt (server LAW T-68) on the piece screen.
//
//   flutter test test/task_score_test.dart
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:viendongedu2_flutter/features/work/piece_score.dart';
import 'package:viendongedu2_flutter/features/work/piece_screen.dart';
import 'package:viendongedu2_flutter/services/app_session.dart';
import 'package:viendongedu2_flutter/services/crm_api_service.dart';
import 'package:viendongedu2_flutter/theme/vd_theme.dart';

http.Response _json(Object body, [int status = 200]) => http.Response.bytes(
  utf8.encode(jsonEncode(body)),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

Map<String, dynamic> _level(String code) => switch (code) {
  'DAT' => {
    'score': 8,
    'text': '8',
    'level_code': 'DAT',
    'label': 'Đạt',
    'kpi_points': 0,
    'points_text': '0',
  },
  _ => {
    'score': 11,
    'text': '10+',
    'level_code': 'VUOT_MUC',
    'label': 'Vượt mức',
    'kpi_points': 2,
    'points_text': '+2',
  },
};

const _notApprover = 'Chỉ người đã bấm Duyệt việc này mới chấm được.';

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

  Future<void> pump(WidgetTester t) async {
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
  }

  testWidgets('after Duyệt the approver scores 8, changes it to 10+, sees the '
      'chip', (t) async {
    var status = 'submitted';
    Map<String, dynamic>? score;
    final posted = <Map>[];
    CrmApiService.client = MockClient((req) async {
      final p = req.url.path;
      if (p.endsWith('/v1/tasks/T1') && req.method == 'GET') {
        final done = status == 'done';
        return _json({
          'task': {
            'id': 'T1',
            'title': 'Báo cáo tuyển sinh',
            'created_by': 'me',
            'created_by_name': 'Cao đẳng Viễn Đông',
            'assignments': [
              {
                'id': 'A1',
                'assignee_user_id': 'u2',
                'teacher_name': 'Nhân Viên Thử',
                'status': status,
                // What attachToTask sends the approver.
                'score': score,
                'can_score': done,
                'score_state': score != null
                    ? 'scored'
                    : (done ? 'can_score' : 'not_done'),
              },
            ],
          },
        });
      }
      if (p.endsWith('/comments')) return _json({'comments': []});
      if (p.endsWith('/v1/tasks/T1/transition')) {
        final b = jsonDecode(req.body) as Map;
        status = '${b['to_status']}';
        return _json({
          'ok': true,
          'assignment': {'status': status},
        });
      }
      if (p.endsWith('/v1/task-scores/T1')) {
        final b = jsonDecode(req.body) as Map;
        posted.add(b);
        final prev = score;
        score = _level(b['score'] == '10+' ? 'VUOT_MUC' : 'DAT');
        return _json({
          'score': score,
          'replaced': prev == null
              ? null
              : {'score': prev['score'], 'text': prev['text']},
          'person_name': 'Nhân Viên Thử',
        }, 201);
      }
      return _json({'error': 'not here'}, 404);
    });
    await pump(t);
    expect(find.byKey(const ValueKey('score-picker')), findsNothing);

    await t.tap(find.widgetWithText(FilledButton, 'Duyệt'));
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('score-picker')), findsOneWidget);
    expect(find.textContaining('Chưa chấm · bấm một mức'), findsOneWidget);

    await t.tap(find.byKey(const ValueKey('score-8')));
    await t.pumpAndSettle();
    expect(posted.last, {'assignment_id': 'A1', 'score': 8});
    expect(find.text('Đã chấm 8 · Đạt · KPI 0'), findsOneWidget); // snack
    expect(find.text('8 · Đạt · KPI 0'), findsOneWidget); // chip
    expect(find.byKey(const ValueKey('score-picker')), findsNothing);

    // Press again to change it.
    await t.tap(find.byKey(const ValueKey('score-chip')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const ValueKey('score-10+')));
    await t.pumpAndSettle();
    expect(posted.last, {'assignment_id': 'A1', 'score': '10+'});
    expect(find.text('Đã sửa mức độ: 8 → 10+ · Vượt mức'), findsOneWidget);
    expect(find.text('10+ · Vượt mức · KPI +2'), findsOneWidget);
  });

  testWidgets('before Duyệt the giver chooses 8; Duyệt saves it; nothing is '
      'sent until then', (t) async {
    var status = 'submitted';
    Map<String, dynamic>? score;
    final calls = <String>[];
    CrmApiService.client = MockClient((req) async {
      final p = req.url.path;
      if (p.endsWith('/v1/tasks/T1') && req.method == 'GET') {
        final done = status == 'done';
        return _json({
          'task': {
            'id': 'T1',
            'title': 'Báo cáo tuyển sinh',
            'created_by': 'me',
            'assignments': [
              {
                'id': 'A1',
                'assignee_user_id': 'u2',
                'teacher_name': 'Nhân Viên Thử',
                'status': status,
                'score': score,
                'can_score': done,
                'can_prescore': !done,
                'score_state': score != null
                    ? 'scored'
                    : (done ? 'can_score' : 'not_done'),
              },
            ],
          },
        });
      }
      if (p.endsWith('/comments')) return _json({'comments': []});
      if (p.endsWith('/v1/tasks/T1/transition')) {
        status = '${(jsonDecode(req.body) as Map)['to_status']}';
        calls.add('to:$status');
        return _json({
          'ok': true,
          'assignment': {'status': status},
        });
      }
      if (p.endsWith('/v1/task-scores/T1')) {
        calls.add('score:${(jsonDecode(req.body) as Map)['score']}');
        score = _level('DAT');
        return _json({'score': score, 'replaced': null}, 201);
      }
      return _json({'error': 'not here'}, 404);
    });
    await pump(t);
    expect(find.byKey(const ValueKey('score-picker')), findsOneWidget);
    expect(find.textContaining('Chưa chọn mức'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Duyệt'), findsOneWidget);

    await t.tap(find.byKey(const ValueKey('score-8')));
    await t.pumpAndSettle();
    expect(calls, isEmpty);
    expect(find.textContaining('sẽ lưu khi bấm Duyệt'), findsOneWidget);

    // Pressing the held level again lets go of it; choose it once more.
    await t.tap(find.byKey(const ValueKey('score-8')));
    await t.pumpAndSettle();
    expect(find.widgetWithText(FilledButton, 'Duyệt'), findsOneWidget);
    await t.tap(find.byKey(const ValueKey('score-8')));
    await t.pumpAndSettle();

    await t.tap(find.widgetWithText(FilledButton, 'Duyệt · mức 8'));
    await t.pumpAndSettle();
    expect(calls, ['to:in_review', 'to:done', 'score:8']);
    expect(find.text('Đã duyệt và lưu mức 8 · Đạt · KPI 0'), findsOneWidget);
    expect(find.text('8 · Đạt · KPI 0'), findsOneWidget); // chip
  });

  testWidgets('a level the server refuses after Duyệt never undoes the Duyệt', (
    t,
  ) async {
    var status = 'submitted';
    CrmApiService.client = MockClient((req) async {
      final p = req.url.path;
      if (p.endsWith('/v1/tasks/T1') && req.method == 'GET') {
        final done = status == 'done';
        return _json({
          'task': {
            'id': 'T1',
            'title': 'Việc nhóm',
            'created_by': 'me',
            'assignments': [
              {
                'id': 'A1',
                'assignee_user_id': 'u2',
                'teacher_name': 'Nhân Viên Thử',
                'status': status,
                'score': null,
                'can_score': false,
                'can_prescore': !done,
                'score_state': done ? 'not_approver' : 'not_done',
              },
            ],
          },
        });
      }
      if (p.endsWith('/comments')) return _json({'comments': []});
      if (p.endsWith('/v1/tasks/T1/transition')) {
        status = '${(jsonDecode(req.body) as Map)['to_status']}';
        return _json({'ok': true});
      }
      if (p.endsWith('/v1/task-scores/T1')) {
        return _json({'error': _notApprover, 'code': 'not_approver'}, 403);
      }
      return _json({'error': 'not here'}, 404);
    });
    await pump(t);
    await t.tap(find.byKey(const ValueKey('score-9')));
    await t.pumpAndSettle();
    await t.tap(find.widgetWithText(FilledButton, 'Duyệt · mức 9'));
    await t.pumpAndSettle();
    expect(status, 'done');
    expect(
      find.text('Đã duyệt, nhưng mức độ chưa lưu: $_notApprover'),
      findsOneWidget,
    );
  });

  testWidgets('a refusal shows the server\'s Vietnamese sentence', (t) async {
    CrmApiService.client = MockClient((req) async {
      final p = req.url.path;
      if (p.endsWith('/v1/tasks/T1')) {
        return _json({
          'task': {
            'id': 'T1',
            'title': 'Việc',
            'created_by': 'me',
            'assignments': [
              {
                'id': 'A1',
                'teacher_name': 'Nhân Viên Thử',
                'status': 'done',
                'score': null,
                'can_score': true,
                'score_state': 'can_score',
              },
            ],
          },
        });
      }
      if (p.endsWith('/comments')) return _json({'comments': []});
      if (p.endsWith('/v1/task-scores/T1')) {
        return _json({'error': _notApprover, 'code': 'not_approver'}, 403);
      }
      return _json({'error': 'not here'}, 404);
    });
    await pump(t);
    await t.tap(find.byKey(const ValueKey('score-7')));
    await t.pumpAndSettle();
    expect(find.text(_notApprover), findsOneWidget);
    expect(find.byKey(const ValueKey('score-picker')), findsOneWidget);
  });

  group('saved text never says "null"', () {
    test('fields left out fall back', () {
      expect(scoreSavedText({}), 'Đã lưu mức độ.');
      expect(scoreSavedText({'score': null}), 'Đã lưu mức độ.');
      expect(
        scoreSavedText({
          'score': {'score': 8},
        }),
        'Đã chấm 8 · KPI 0',
      );
      expect(
        scoreSavedText({
          'score': {'score': 11, 'label': 'Vượt mức'},
          'replaced': {'score': 8},
        }),
        'Đã sửa mức độ: 8 → 10+ · Vượt mức',
      );
      for (final r in [
        <String, dynamic>{},
        {
          'score': {'score': 8},
          'replaced': {'text': null},
        },
      ]) {
        expect(scoreSavedText(r), isNot(contains('null')));
      }
    });
    test('"10+" as a string reads as 10+, not 0', () {
      expect(
        scoreChipText({'score': '10+', 'label': 'Vượt mức', 'kpi_points': 2}),
        '10+ · Vượt mức · KPI +2',
      );
    });
  });

  testWidgets('a score that saved is never reported as unsaved', (t) async {
    var posts = 0;
    CrmApiService.client = MockClient((req) async {
      final p = req.url.path;
      if (p.endsWith('/v1/tasks/T1')) {
        return _json({
          'task': {
            'id': 'T1',
            'title': 'Việc',
            'created_by': 'me',
            'assignments': [
              {
                'id': 'A1',
                'teacher_name': 'Nhân Viên Thử',
                'status': 'done',
                'score': null,
                'can_score': true,
                'score_state': 'can_score',
              },
            ],
          },
        });
      }
      if (p.endsWith('/comments')) return _json({'comments': []});
      if (p.endsWith('/v1/task-scores/T1')) {
        posts++;
        return _json({}, 201); // saved, but an answer with nothing in it
      }
      return _json({'error': 'not here'}, 404);
    });
    await pump(t);
    await t.tap(find.byKey(const ValueKey('score-8')));
    await t.pumpAndSettle();
    expect(posts, 1);
    expect(find.text('Đã lưu mức độ.'), findsOneWidget);
    expect(find.textContaining('Mất kết nối'), findsNothing);
    expect(find.textContaining('null'), findsNothing);
  });

  group('who sees what: only the server\'s fields', () {
    Map<String, dynamic> a(Map<String, dynamic> extra) => {
      'id': 'A1',
      'status': 'done',
      ...extra,
    };

    test('no score fields (the scored person, a non-reviewer): nothing', () {
      expect(scoreShowOf(a({})), ScoreShow.none);
    });
    test('the approver, not yet scored: the picker', () {
      expect(
        scoreShowOf(
          a({'score': null, 'can_score': true, 'score_state': 'can_score'}),
        ),
        ScoreShow.picker,
      );
    });
    test('another reviewer (admin, VP): the chip, or "Chưa chấm"', () {
      expect(
        scoreShowOf(
          a({
            'score': _level('DAT'),
            'can_score': false,
            'score_state': 'scored',
          }),
        ),
        ScoreShow.chip,
      );
      expect(
        scoreShowOf(
          a({'score': null, 'can_score': false, 'score_state': 'not_approver'}),
        ),
        ScoreShow.unscored,
      );
    });
    test('never counted: own work, reports, duty, review off', () {
      for (final why in [
        'own_work',
        'report_task',
        'duty_report',
        'review_off',
      ]) {
        expect(
          scoreShowOf(
            a({'score': null, 'can_score': false, 'score_state': why}),
          ),
          ScoreShow.none,
          reason: why,
        );
      }
    });
    test('not approved yet: nothing', () {
      expect(
        scoreShowOf({
          'status': 'submitted',
          'score_state': 'not_done',
          'can_score': false,
        }),
        ScoreShow.none,
      );
    });
  });
}
