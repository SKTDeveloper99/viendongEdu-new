// "Giao một phần" only for accounts in the Triển khai trial: the server
// refuses everyone else (week-calendar-service.js assertTrial, 403).
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:viendongedu2_flutter/features/work/piece_screen.dart';
import 'package:viendongedu2_flutter/services/app_session.dart';
import 'package:viendongedu2_flutter/services/ems_api_service.dart';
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
    EmsApiService.client = MockClient((req) async {
      final p = req.url.path;
      if (p.endsWith('/v1/tasks/T1')) {
        return _json({
          'task': {
            'id': 'T1',
            'title': 'Việc thử nghiệm',
            'assignments': [
              {'id': 'A1', 'assignee_user_id': 'me', 'status': 'in_progress'},
            ],
          },
        });
      }
      if (p.endsWith('/comments')) return _json({'comments': []});
      return _json({'error': 'not here'}, 404);
    });
  });
  tearDown(() {
    EmsApiService.client = http.Client();
    AppSession.instance
      ..emsToken = null
      ..userId = null
      ..trienKhai = false;
  });

  for (final trial in [false, true]) {
    testWidgets('Giao một phần ${trial ? 'shows' : 'is hidden'} '
        '${trial ? 'in' : 'outside'} the trial', (tester) async {
      AppSession.instance.trienKhai = trial;
      await tester.pumpWidget(
        MaterialApp(
          theme: VdTheme.light(),
          home: const PieceScreen(taskId: 'T1'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.widgetWithText(FilledButton, 'Nộp'), findsOneWidget);
      expect(find.text('Giao một phần'), trial ? findsOneWidget : findsNothing);
    });
  }
}
