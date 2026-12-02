// The task header's "Giao" / "Bắt đầu" (server LAW T-69, wording of
// public/js/task-dates.js) on the piece screen.
//
//   flutter test test/task_dates_test.dart
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:viendongedu2_flutter/features/work/piece_screen.dart';
import 'package:viendongedu2_flutter/features/work/work_api.dart';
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

  group('header: Giao and Bắt đầu (task-dates.js wording)', () {
    test('a created_at with no zone is already Vietnam wall time', () {
      for (final raw in [
        '2026-11-29 19:22:00',
        '2026-11-29T19:22:00',
        '2026-11-29T19:22:00+07:00',
        '2026-11-29T12:22:00Z',
      ]) {
        expect(
          givenLabel({'created_at': raw}),
          'Giao: 29/11/2026 19:22',
          reason: raw,
        );
      }
    });

    test('Giao in Vietnam time with the giver', () {
      expect(
        givenLabel({
          'created_at': '2026-11-29T12:22:00.000Z',
          'created_by_name': 'Cao đẳng Viễn Đông',
        }),
        'Giao: 29/11/2026 19:22 · Cao đẳng Viễn Đông',
      );
      expect(givenLabel({}), '');
    });
    test('Bắt đầu only for a Lịch tuần line; a span runs to its last day', () {
      expect(
        startOnLabel({
          'start_on': {
            'from': 'line',
            'day': '2026-11-12',
            'end_day': '2027-01-13',
          },
        }),
        'Bắt đầu: T5 12/11/2026 → T4 13/01/2027',
      );
      expect(
        startOnLabel({
          'start_on': {'from': 'line', 'day': '2026-11-30', 'end_day': null},
        }),
        'Bắt đầu: T2 30/11/2026',
      );
      expect(
        startOnLabel({
          'start_on': {'from': 'given', 'day': '2026-11-29'},
        }),
        '',
      );
      expect(startOnLabel({}), '');
    });

    testWidgets('the piece header shows both', (t) async {
      CrmApiService.client = MockClient((req) async {
        final p = req.url.path;
        if (p.endsWith('/v1/tasks/T1')) {
          return _json({
            'task': {
              'id': 'T1',
              'title': 'Trực tuyển sinh',
              'created_by': 'boss',
              'created_by_name': 'Cao đẳng Viễn Đông',
              'created_at': '2026-11-29T12:22:00.000Z',
              'start_on': {
                'from': 'line',
                'day': '2026-11-30',
                'end_day': '2026-12-03',
              },
              'assignments': [
                {'id': 'A1', 'assignee_user_id': 'me', 'status': 'assigned'},
              ],
            },
          });
        }
        if (p.endsWith('/comments')) return _json({'comments': []});
        return _json({'error': 'not here'}, 404);
      });
      await pump(t);
      expect(
        find.text('Giao: 29/11/2026 19:22 · Cao đẳng Viễn Đông'),
        findsOneWidget,
      );
      expect(
        find.text('Bắt đầu: T2 30/11/2026 → T5 03/12/2026'),
        findsOneWidget,
      );
    });
  });
}
