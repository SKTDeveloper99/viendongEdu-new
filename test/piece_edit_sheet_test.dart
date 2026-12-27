// Sửa on the piece screen: the text, the people and Huỷ việc in one sheet
// (POST/DELETE /v1/tasks/:id/assignees, POST /v1/tasks/:id/cancel).
//
//   flutter test test/piece_edit_sheet_test.dart
import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:viendongedu2_flutter/features/work/piece_screen.dart';
import 'package:viendongedu2_flutter/features/work/work_switch.dart';
import 'package:viendongedu2_flutter/services/app_session.dart';
import 'package:viendongedu2_flutter/services/crm_api_service.dart';
import 'package:viendongedu2_flutter/theme/vd_theme.dart';

http.Response _json(Object body, [int status = 200]) => http.Response.bytes(
  utf8.encode(jsonEncode(body)),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

Map<String, dynamic> _a(String n, String name, [String status = 'assigned']) =>
    {
      'id': 'A$n',
      'teacher_name': name,
      'assignee_user_id': 'U$n',
      'status': status,
    };

class _Server {
  String creator = 'me';
  List<Map<String, dynamic>> people = [_a('1', 'Lan'), _a('2', 'Ba')];
  final calls = <String>[];
  int cancelStatus = 200, removeStatus = 200;
  String said = '';
  Completer<void>? hold;

  Future<http.Response> handle(http.Request req) async {
    final p = req.url.path;
    if (p.endsWith('/v1/tasks/T1') && req.method == 'GET') {
      return _json({
        'task': {
          'id': 'T1',
          'title': 'Báo cáo tổng kết học kỳ của khoa',
          'created_by': creator,
          'due_at': '2030-05-01T03:00:00.000Z',
          'assignments': people,
        },
      });
    }
    if (p.endsWith('/comments')) return _json({'comments': []});
    if (p.endsWith('report-recipients')) {
      return _json({
        'people': [
          {'id': 'U1', 'full_name': 'Lan'},
          {'id': 'U3', 'full_name': 'Tư'},
        ],
      });
    }
    if (req.method == 'PATCH') {
      calls.add('PATCH ${req.body}');
      return _json({'ok': true});
    }
    calls.add('${req.method} $p ${req.body}'.trim());
    await hold?.future;
    if (p.endsWith('/cancel')) {
      return cancelStatus == 200
          ? _json({'ok': true, 'cancelled': 2})
          : _json({'error': said}, cancelStatus);
    }
    if (req.method == 'DELETE') {
      if (removeStatus != 200) return _json({'error': said}, removeStatus);
      people = [
        for (final a in people)
          if (!p.endsWith('/${a['assignee_user_id']}')) a,
      ];
      return _json({'ok': true});
    }
    if (p.endsWith('/assignees')) {
      people = [...people, _a('3', 'Tư')];
      return _json({'ok': true}, 201);
    }
    return _json({'error': 'not here'}, 404);
  }
}

const _cancel = ValueKey('piece-cancel');
const _confirm = ValueKey('cancel-confirm');
const _note = ValueKey('cancel-note');

void main() {
  late _Server s;
  setUp(() {
    AppSession.instance
      ..emsToken = 'tok'
      ..userId = 'me'
      ..canAssign = true;
    WorkSwitch.v2.value = true;
    s = _Server();
    CrmApiService.client = MockClient((r) => s.handle(r));
  });
  tearDown(() {
    CrmApiService.client = http.Client();
    WorkSwitch.v2.value = false;
    AppSession.instance
      ..emsToken = null
      ..userId = null
      ..canAssign = false;
  });

  Future<void> open(WidgetTester t, {bool sheet = true}) async {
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
    if (!sheet) return;
    await t.tap(find.byKey(const ValueKey('piece-edit')));
    await t.pumpAndSettle();
  }

  Future<void> tap(WidgetTester t, Finder f) async {
    await t.ensureVisible(f);
    await t.pumpAndSettle();
    await t.tap(f);
    await t.pumpAndSettle();
  }

  testWidgets('adding a person keeps the unsaved title; Lưu sends it', (
    t,
  ) async {
    await open(t);
    await t.enterText(find.byKey(const ValueKey('edit-title')), 'Tên mới');
    await tap(t, find.byKey(const ValueKey('piece-add-people')));
    await t.tap(find.text('Tư'));
    await t.pump();
    await t.tap(find.textContaining('Xong'));
    await t.pumpAndSettle();
    expect(s.calls, ['POST /api/v1/tasks/T1/assignees {"user_ids":["U3"]}']);
    expect(find.byKey(const ValueKey('piece-remove-A3')), findsOneWidget);
    expect(find.text('Tên mới'), findsOneWidget);
    await tap(t, find.byKey(const ValueKey('edit-save')));
    expect(s.calls.last, 'PATCH {"title":"Tên mới"}');
  });

  testWidgets('remove asks first', (t) async {
    await open(t);
    await tap(t, find.byKey(const ValueKey('piece-remove-A1')));
    expect(find.text('Bỏ Lan khỏi việc?'), findsOneWidget);
    await tap(t, find.text('Giữ lại'));
    expect(s.calls, isEmpty);
    await tap(t, find.byKey(const ValueKey('piece-remove-A1')));
    await tap(t, find.byKey(const ValueKey('piece-remove-ok')));
    expect(s.calls, ['DELETE /api/v1/tasks/T1/assignees/U1']);
    expect(find.byKey(const ValueKey('piece-remove-A1')), findsNothing);
  });

  testWidgets('a refused removal shows the sentence and keeps the sheet', (
    t,
  ) async {
    s
      ..removeStatus = 409
      ..said = 'Người này đã nộp việc nên không thể bỏ khỏi nhiệm vụ.';
    await open(t);
    await tap(t, find.byKey(const ValueKey('piece-remove-A1')));
    await tap(t, find.byKey(const ValueKey('piece-remove-ok')));
    expect(find.text(s.said), findsOneWidget);
    expect(find.byKey(const ValueKey('edit-title')), findsOneWidget);
  });

  testWidgets('no remove for who handed in, nor for the last live person', (
    t,
  ) async {
    s.people = [_a('1', 'Lan', 'submitted'), _a('2', 'Ba')];
    await open(t);
    expect(find.byKey(const ValueKey('piece-remove-A1')), findsNothing);
    expect(find.byKey(const ValueKey('piece-remove-A2')), findsOneWidget);
    await tap(t, find.text('Đóng'));
    s.people = [_a('1', 'Lan'), _a('2', 'Ba', 'cancelled')];
    await t.pumpWidget(const SizedBox());
    await open(t);
    expect(find.byKey(const ValueKey('piece-remove-A1')), findsNothing);
    expect(find.textContaining('bấm Huỷ việc ở dưới'), findsOneWidget);
  });

  testWidgets('cancel needs a reason, is sent once, then says so', (t) async {
    await open(t);
    expect(find.text('Hủy'), findsNothing);
    await tap(t, find.byKey(_cancel));
    expect(s.calls, isEmpty);
    expect(t.widget<TextField>(find.byKey(_note)).maxLength, 1000);
    expect(t.widget<FilledButton>(find.byKey(_confirm)).onPressed, isNull);
    await t.enterText(find.byKey(_note), '   ');
    await t.pump();
    expect(t.widget<FilledButton>(find.byKey(_confirm)).onPressed, isNull);
    await t.enterText(find.byKey(_note), ' Đổi kế hoạch ');
    await t.pump();
    s.hold = Completer();
    await t.tap(find.byKey(_confirm));
    await t.pump();
    await t.tap(find.byKey(_confirm), warnIfMissed: false);
    await t.pump();
    expect(t.widget<FilledButton>(find.byKey(_confirm)).onPressed, isNull);
    s.hold!.complete();
    await t.pumpAndSettle();
    expect(s.calls, ['POST /api/v1/tasks/T1/cancel {"note":"Đổi kế hoạch"}']);
    expect(find.text('Đã huỷ việc.'), findsOneWidget);
    expect(find.byKey(const ValueKey('edit-title')), findsNothing);
    await t.pump(const Duration(seconds: 5));
  });

  testWidgets('a refused cancel keeps the reason and shows why', (t) async {
    s
      ..cancelStatus = 409
      ..said = 'Đã có người nộp việc nên không huỷ được.';
    await open(t);
    await tap(t, find.byKey(_cancel));
    await t.enterText(find.byKey(_note), 'Đổi kế hoạch');
    await t.pump();
    await tap(t, find.byKey(_confirm));
    expect(find.text(s.said), findsOneWidget);
    expect(find.text('Đổi kế hoạch'), findsOneWidget);
    await tap(t, find.byKey(const ValueKey('cancel-back')));
    expect(find.byKey(const ValueKey('edit-title')), findsOneWidget);
  });

  testWidgets('Huỷ việc only for the creator while nobody handed in', (
    t,
  ) async {
    s.creator = 'other';
    await open(t);
    expect(find.byKey(const ValueKey('edit-title')), findsOneWidget);
    expect(find.byKey(_cancel), findsNothing);
    for (final people in [
      [_a('1', 'Lan', 'done')],
      [_a('1', 'Lan', 'cancelled')],
      [
        {
          ..._a('1', 'Lan', 'in_progress'),
          'submission_attempts': [{}],
        },
      ],
    ]) {
      s
        ..creator = 'me'
        ..people = people;
      await t.pumpWidget(const SizedBox());
      await open(t);
      expect(find.byKey(_cancel), findsNothing);
    }
  });

  for (final dark in [false, true]) {
    testWidgets('fits 320x640, large text, keyboard (dark: $dark)', (t) async {
      t.view.physicalSize = const Size(320, 640);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      await t.pumpWidget(
        MaterialApp(
          theme: dark ? VdTheme.dark() : VdTheme.light(),
          builder: (c, child) => MediaQuery(
            data: MediaQuery.of(
              c,
            ).copyWith(textScaler: const TextScaler.linear(1.3)),
            child: child!,
          ),
          home: const PieceScreen(taskId: 'T1'),
        ),
      );
      await t.pumpAndSettle();
      await t.tap(find.byKey(const ValueKey('piece-edit')));
      await t.pumpAndSettle();
      t.view.viewInsets = const FakeViewPadding(bottom: 300);
      await t.pumpAndSettle();
      await tap(t, find.byKey(_cancel));
      await t.enterText(find.byKey(_note), 'Lý do');
      await t.pumpAndSettle();
      expect(t.takeException(), isNull);
    });
  }
}
