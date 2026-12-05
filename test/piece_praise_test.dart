// Lời khen after Duyệt on the piece screen (web: tpPraise*,
// POST /v1/tasks/:id/praise {body, assignment_id?}).
//
//   flutter test test/piece_praise_test.dart
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:viendongedu2_flutter/features/work/piece_screen.dart';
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

  // [people] = 1 or 2 active persons; A1 waits for Duyệt.
  Future<void> setup(
    WidgetTester t, {
    required List<Map> posts,
    int people = 1,
    int praiseStatus = 201,
    String praiseError = '',
  }) async {
    var status = 'submitted';
    final comments = <Map>[];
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
                'assignee_user_id': 'u2',
                'teacher_name': 'Lan',
                'status': status,
              },
              if (people > 1)
                {
                  'id': 'A2',
                  'assignee_user_id': 'u3',
                  'teacher_name': 'Mai',
                  'status': 'in_progress',
                },
            ],
          },
        });
      }
      if (p.endsWith('/v1/tasks/T1/comments') && req.method == 'GET') {
        return _json({'comments': comments});
      }
      if (p.endsWith('/v1/tasks/T1/transition')) {
        status = '${(jsonDecode(req.body) as Map)['to_status']}';
        return _json({'ok': true});
      }
      if (p.endsWith('/v1/tasks/T1/praise')) {
        posts.add(jsonDecode(req.body) as Map);
        if (praiseStatus != 201) {
          return _json({'error': praiseError}, praiseStatus);
        }
        comments.add({
          'id': 'c1',
          'body': '⭐ Lời khen cho Lan: ${posts.last['body']}',
          'user_name': 'Cô',
        });
        return _json({'ok': true, 'comment': comments.last}, 201);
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
    await t.tap(find.widgetWithText(FilledButton, 'Duyệt'));
    await t.pumpAndSettle();
  }

  testWidgets('offered after Duyệt; posts the web body; praise shows in '
      'Bình luận', (t) async {
    final posts = <Map>[];
    await setup(t, posts: posts);
    expect(find.text('Đã duyệt Lan. Gửi lời khen?'), findsOneWidget);
    expect(find.text('Cảm ơn Lan, làm tốt lắm!'), findsOneWidget);
    // One person only: no two-way choice.
    expect(find.byType(ChoiceChip), findsNothing);
    await t.tap(find.widgetWithText(FilledButton, 'Khen Lan'));
    await t.pumpAndSettle();
    expect(posts, [
      {'body': 'Cảm ơn Lan, làm tốt lắm!', 'assignment_id': 'A1'},
    ]);
    expect(
      find.text('Đã gửi lời khen · hiện trong Bình luận của việc'),
      findsOneWidget,
    );
    expect(find.byKey(const ValueKey('praise-card')), findsNothing);
    expect(find.textContaining('⭐ Lời khen cho Lan'), findsOneWidget);
  });

  testWidgets('"Bỏ qua" posts nothing and is not offered again', (t) async {
    final posts = <Map>[];
    await setup(t, posts: posts);
    await t.tap(find.text('Bỏ qua'));
    await t.pumpAndSettle();
    expect(posts, isEmpty);
    expect(find.byKey(const ValueKey('praise-card')), findsNothing);
  });

  testWidgets('everyone: the sentence follows the choice until edited; no '
      'assignment_id is sent', (t) async {
    final posts = <Map>[];
    await setup(t, posts: posts, people: 2);
    expect(find.text('Chỉ Lan'), findsOneWidget);
    expect(find.text('Cả 2 người trong việc'), findsOneWidget);
    await t.tap(find.text('Cả 2 người trong việc'));
    await t.pumpAndSettle();
    expect(find.text('Cảm ơn mọi người, làm tốt lắm!'), findsOneWidget);
    await t.tap(find.text('Chỉ Lan'));
    await t.pumpAndSettle();
    expect(find.text('Cảm ơn Lan, làm tốt lắm!'), findsOneWidget);
    await t.enterText(find.byKey(const ValueKey('praise-text')), 'Cảm ơn nhé');
    await t.tap(find.text('Cả 2 người trong việc'));
    await t.pumpAndSettle();
    expect(find.text('Cảm ơn nhé'), findsOneWidget); // edited: kept
    await t.tap(find.widgetWithText(FilledButton, 'Khen cả 2 người'));
    await t.pumpAndSettle();
    expect(posts, [
      {'body': 'Cảm ơn nhé'},
    ]);
  });

  testWidgets('a refusal shows the server sentence and keeps the text', (
    t,
  ) async {
    final posts = <Map>[];
    await setup(
      t,
      posts: posts,
      praiseStatus: 403,
      praiseError: 'Chỉ người duyệt việc này mới gửi được lời khen.',
    );
    await t.enterText(find.byKey(const ValueKey('praise-text')), 'Giỏi lắm');
    await t.tap(find.widgetWithText(FilledButton, 'Khen Lan'));
    await t.pumpAndSettle();
    expect(
      find.text('Chỉ người duyệt việc này mới gửi được lời khen.'),
      findsOneWidget,
    );
    expect(find.text('Giỏi lắm'), findsOneWidget);
    expect(find.byKey(const ValueKey('praise-card')), findsOneWidget);
  });
}
