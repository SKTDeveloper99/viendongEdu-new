// Student "Lịch thi" screen — characterization. Written against the old
// lib/features/student_exam/student_exam_screen.dart; only the import path changed after the move
// to lib/features/student_exam. Fixtures fictional.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:viendongedu2_flutter/models/crm_identity.dart';
import 'package:viendongedu2_flutter/features/student_exam/student_exam_screen.dart';
import 'package:viendongedu2_flutter/services/app_session.dart';
import 'package:viendongedu2_flutter/services/crm_api_service.dart';

const _hdr = {'content-type': 'application/json; charset=utf-8'};

Map<String, dynamic> _exam(String id, String sem, int day, String subject) => {
  'exam_id': id,
  'exam_date': '2026-11-${day.toString().padLeft(2, '0')}T00:00:00.000Z',
  'subject_name': subject,
  'start_time': '08:00',
  'duration_minutes': 90,
  'room': 'A101',
  'semester_code': sem,
};

void main() {
  late List<String?> asked; // the `semester` query of each request
  late http.Response Function(String? semester) answer;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    AppSession.instance
      ..emsToken = 'fictional-exam-token'
      ..mssv = 'TEST-EXAM'
      ..role = CrmRole.student;
    asked = [];
    answer = (_) =>
        http.Response(jsonEncode({'exams': []}), 200, headers: _hdr);
    CrmApiService.client = MockClient((req) async {
      asked.add(req.url.queryParameters['semester']);
      return answer(req.url.queryParameters['semester']);
    });
  });
  tearDown(() => CrmApiService.client = http.Client());

  http.Response ok(List<Map<String, dynamic>> exams) =>
      http.Response(jsonEncode({'exams': exams}), 200, headers: _hdr);

  Future<void> open(WidgetTester t) async {
    await t.pumpWidget(const MaterialApp(home: ExamScreen()));
    await t.pumpAndSettle();
  }

  final all = [
    _exam('a', '252', 3, 'Môn cũ'),
    _exam('b', '261', 9, 'Môn mới'),
    _exam('c', '261', 5, 'Môn giữa'),
  ];

  testWidgets('lists every exam newest first with a semester dropdown', (
    t,
  ) async {
    answer = (_) => ok(all);
    await open(t);
    expect(find.text('Lịch thi'), findsOneWidget);
    expect(find.text('Tất cả các học kỳ'), findsOneWidget);
    final y = [
      for (final s in ['Môn mới', 'Môn giữa', 'Môn cũ'])
        t.getTopLeft(find.text(s)).dy,
    ];
    expect(y[0] < y[1] && y[1] < y[2], isTrue);
    expect(asked, [null]);
  });

  testWidgets('picking a semester asks the server for that semester only', (
    t,
  ) async {
    answer = (s) => s == null
        ? ok(all)
        : ok([
            _exam('b', '261', 9, 'Môn mới'),
            _exam('d', '261', 1, 'Môn thêm'),
          ]);
    await open(t);
    await t.tap(find.byType(DropdownButton<String>));
    await t.pumpAndSettle();
    await t.tap(find.text('Học kỳ 1, 2026 - 2027').last);
    await t.pumpAndSettle();
    expect(asked, [null, '261']);
    expect(find.text('Môn mới'), findsOneWidget);
    expect(find.text('Môn thêm'), findsOneWidget);
    expect(find.text('Môn cũ'), findsNothing);
    // Back to "Tất cả" is served from memory: no new request.
    await t.tap(find.byType(DropdownButton<String>));
    await t.pumpAndSettle();
    await t.tap(find.text('Tất cả các học kỳ').last);
    await t.pumpAndSettle();
    expect(asked, [null, '261']);
    expect(find.text('Môn cũ'), findsOneWidget);
    expect(find.text('Môn thêm'), findsOneWidget);
  });

  testWidgets('a failed semester read shows the message, retry reloads all', (
    t,
  ) async {
    var fail = true;
    answer = (s) => s != null && fail
        ? http.Response('{"error":"Lỗi thử nghiệm"}', 400, headers: _hdr)
        : ok(all);
    await open(t);
    await t.tap(find.byType(DropdownButton<String>));
    await t.pumpAndSettle();
    await t.tap(find.text('Học kỳ 2, 2025 - 2026').last);
    await t.pumpAndSettle();
    expect(find.text('Lỗi thử nghiệm'), findsOneWidget);
    expect(find.text('Môn cũ'), findsNothing);
    fail = false;
    await t.tap(find.text('Thử lại'));
    await t.pumpAndSettle();
    expect(asked.last, isNull);
    expect(find.text('Môn mới'), findsOneWidget);
    expect(find.text('Tất cả các học kỳ'), findsOneWidget);
  });

  testWidgets('a failed first load shows the error and no dropdown', (t) async {
    answer = (_) =>
        http.Response('{"error":"Lỗi thử nghiệm"}', 400, headers: _hdr);
    await open(t);
    expect(find.text('Thử lại'), findsOneWidget);
    expect(find.byType(DropdownButton<String>), findsNothing);
  });

  testWidgets('no exams reads "Không có lịch thi"', (t) async {
    await open(t);
    expect(find.text('Không có lịch thi'), findsOneWidget);
    expect(find.byType(DropdownButton<String>), findsNothing);
  });
}
