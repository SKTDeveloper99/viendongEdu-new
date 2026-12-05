// Characterization test for the grades screen ("Bảng điểm").
//
// Fixture is fictional (MSSV TEST260001, subjects "Môn thử nghiệm …") and the
// mock client answers the two endpoints the screen reads:
//   GET /student/me/grades              → per-subject rows
//   GET /student/me/graduation-summary  → academic totals + remaining subjects
//
//   flutter test test/grades_screen_test.dart
//
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:viendongedu2_flutter/features/grades/grades_screen.dart';
import 'package:viendongedu2_flutter/features/grades/widgets/mini_stat.dart';
import 'package:viendongedu2_flutter/features/grades/widgets/subjects_tab.dart';
import 'package:viendongedu2_flutter/services/crm_api_service.dart';

const _json = {'content-type': 'application/json; charset=utf-8'};

Map<String, dynamic> _grade(
  int id,
  String sem,
  String code,
  String name,
  int credits,
  double? score,
) => {
  'grade_id': id,
  'semester_code': sem,
  'class_code': '06CD15THUNGHIEM',
  'final_score': score,
  'recorded_at': '2026-0${id + 1}-01T00:00:00.000Z',
  'subject_code': code,
  'subject_name': name,
  'credits': credits,
  'teacher_name': 'GV Thử Nghiệm',
};

final _gradesBody = {
  'mssv': 'TEST260001',
  'summary': {
    'total': 4,
    'scored': 3,
    'passed': 2,
    'failed': 1,
    'average_score': 6.0,
  },
  'grades': [
    _grade(1, '251', 'TN101', 'Môn thử nghiệm A', 3, 9.0),
    _grade(2, '251', 'TN102', 'Môn thử nghiệm B', 2, 3.0),
    _grade(3, '252', 'TN102', 'Môn thử nghiệm B', 2, 6.0),
    _grade(4, '252', 'TN103', 'Môn thử nghiệm D', 1, null),
  ],
};

final _summaryBody = {
  'academic': {
    'total': 4,
    'scored': 3,
    'passed': 2,
    'failed': 1,
    'average_score': 6.0,
    'has_curriculum': true,
    'required_subjects': 5,
    'required_passed': 2,
    'remaining_subjects_count': 3,
    'academically_clear': false,
  },
  'remaining_subjects': [
    {
      'subject_code': 'TN201',
      'subject_name': 'Môn thử nghiệm E',
      'credits': 2,
      'completion_status': 'pending',
    },
    {
      'subject_code': 'TN202',
      'subject_name': 'Môn thử nghiệm F',
      'credits': 3,
      'completion_status': 'failed',
    },
    {
      'subject_code': 'TN203',
      'subject_name': 'Môn thử nghiệm G',
      'credits': 1,
      'completion_status': 'not_taken',
    },
  ],
};

MockClient _server({
  Object? grades,
  Object? summary,
  int status = 200,
  String? rawBody,
}) => MockClient((req) async {
  final Object body = req.url.path.endsWith('/student/me/grades')
      ? (grades ?? _gradesBody)
      : (summary ?? _summaryBody);
  return http.Response(rawBody ?? jsonEncode(body), status, headers: _json);
});

void main() {
  tearDown(() => CrmApiService.client = http.Client());

  Future<void> pump(WidgetTester tester) async {
    await tester.pumpWidget(const MaterialApp(home: GradesScreen()));
    await tester.pumpAndSettle();
  }

  testWidgets(
    'true zero average remains zero; absent remaining list is unknown',
    (tester) async {
      CrmApiService.client = _server(
        grades: {'mssv': 'TEST260001', 'summary': {}, 'grades': []},
        summary: {
          'academic': {
            'average_score': '0.0',
            'has_curriculum': true,
            'required_subjects': '5',
            'required_passed': '0',
          },
        },
      );
      await pump(tester);
      expect(find.text('0.00'), findsOneWidget);
      expect(find.text('0 / 5 môn đạt'), findsOneWidget);
      expect(find.text('0 môn'), findsNothing); // Missing counts are not zero.
      await tester.tap(find.text('Môn học'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Chưa học'));
      await tester.pumpAndSettle();
      expect(find.text('Chưa có dữ liệu môn học còn lại'), findsOneWidget);
      expect(find.text('Không còn môn chưa học'), findsNothing);
    },
  );

  testWidgets('unknown curriculum copy fits a narrow phone', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    CrmApiService.client = _server(
      summary: {'academic': {}, 'remaining_subjects': []},
    );
    await pump(tester);
    expect(find.text('Chưa có chương trình đào tạo'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('no curriculum: no "0 / 0 môn đạt" and no "Chưa học" count', (
    tester,
  ) async {
    for (final academic in [
      {'has_curriculum': false, 'required_subjects': 0, 'required_passed': 0},
      {'required_subjects': 0, 'required_passed': 0}, // flag missing
      {'has_curriculum': true, 'required_subjects': 0, 'required_passed': 0},
    ]) {
      CrmApiService.client = _server(
        summary: {'academic': academic, 'remaining_subjects': []},
      );
      await pump(tester);
      expect(find.textContaining('0 / 0'), findsNothing, reason: '$academic');
      expect(find.text('Chưa có chương trình đào tạo'), findsOneWidget);
      await tester.tap(find.text('Môn học'));
      await tester.pumpAndSettle();
      final chip = tester
          .widgetList<SubjectFilterChip>(find.byType(SubjectFilterChip))
          .firstWhere((c) => c.label == 'Chưa học');
      expect(chip.count, isNull, reason: '$academic');
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('overview tab shows server totals, distribution and mini stats', (
    tester,
  ) async {
    CrmApiService.client = _server();
    await pump(tester);

    expect(find.text('Bảng điểm'), findsOneWidget);
    expect(find.text('ĐTB tích lũy'), findsOneWidget);
    expect(find.text('6.00'), findsOneWidget);
    expect(find.text('Tổng kết: 6.00'), findsOneWidget);
    expect(find.text('2 / 5 môn đạt'), findsOneWidget);
    expect(find.text('40%'), findsOneWidget);
    expect(find.text('hoàn thành'), findsOneWidget);
    expect(find.text('Môn đã học'), findsOneWidget);
    // 3 graded rows, but B was retaken: 2 subjects studied.
    final studied = tester
        .widgetList<MiniStat>(find.byType(MiniStat))
        .firstWhere((m) => m.label == 'Môn đã học');
    expect(studied.value, '2');
    expect(find.text('Không đạt'), findsOneWidget);
    expect(find.text('1 môn'), findsNWidgets(2)); // failed + no score
    expect(find.text('Phân bổ điểm chữ'), findsOneWidget);
    expect(find.text('Loại A'), findsOneWidget);
    expect(find.text('Loại C'), findsOneWidget);
    expect(find.text('Loại F'), findsOneWidget);
    expect(find.text('1 môn · 33%'), findsNWidgets(3));
  });

  testWidgets(
    'detail tab lists graded subjects best score first with letters',
    (tester) async {
      CrmApiService.client = _server();
      await pump(tester);
      await tester.tap(find.text('Chi tiết'));
      await tester.pumpAndSettle();

      expect(find.text('Môn thử nghiệm A'), findsOneWidget);
      expect(find.text('Môn thử nghiệm B'), findsNWidgets(2)); // 2 attempts
      expect(find.text('Môn thử nghiệm D'), findsNothing); // no score yet
      expect(find.text('9.0'), findsOneWidget);
      expect(find.text('6.0'), findsOneWidget);
      expect(find.text('3.0'), findsOneWidget);
      expect(find.text('A'), findsOneWidget);
      expect(find.text('C'), findsOneWidget);
      expect(find.text('F'), findsOneWidget);
      expect(find.text('Lần 2'), findsOneWidget); // TN102 second attempt
      expect(find.text('Lần 1'), findsNothing);
      expect(find.text('3 TC'), findsOneWidget);
      expect(find.text('TN101'), findsOneWidget);

      final top = tester.getTopLeft(find.text('9.0')).dy;
      final mid = tester.getTopLeft(find.text('6.0')).dy;
      final low = tester.getTopLeft(find.text('3.0')).dy;
      expect(top < mid && mid < low, isTrue);
    },
  );

  testWidgets(
    'subjects tab: unscored list, then remaining subjects by status',
    (tester) async {
      CrmApiService.client = _server();
      await pump(tester);
      await tester.tap(find.text('Môn học'));
      await tester.pumpAndSettle();

      expect(find.text('Chưa có điểm'), findsNWidgets(2)); // chip + row badge
      // A grade row with no score is enrolled, never "not taken".
      expect(find.text('Chưa học'), findsOneWidget); // chip only
      expect(find.text('1 môn chưa có điểm'), findsOneWidget);
      expect(find.text('Môn thử nghiệm D'), findsOneWidget);
      expect(find.text('TN103'), findsOneWidget);

      await tester.tap(find.text('Chưa học').first);
      await tester.pumpAndSettle();

      expect(find.text('3 môn chưa học'), findsOneWidget);
      expect(find.text('Môn thử nghiệm E'), findsOneWidget);
      expect(find.text('Môn thử nghiệm F'), findsOneWidget);
      expect(find.text('Môn thử nghiệm G'), findsOneWidget);
      expect(find.text('Đang học'), findsOneWidget);
      expect(find.text('Không đạt'), findsOneWidget);
      expect(find.text('Chưa học'), findsNWidgets(2)); // chip + not_taken badge
    },
  );

  testWidgets('empty account: detail and subject tabs show empty states', (
    tester,
  ) async {
    CrmApiService.client = _server(
      grades: {'mssv': 'TEST260001', 'summary': {}, 'grades': []},
      summary: {'academic': {}, 'remaining_subjects': []},
    );
    await pump(tester);

    expect(find.text('0.00'), findsNothing);
    expect(find.text('Chưa có điểm tổng kết'), findsOneWidget);
    // No has_curriculum from the server = curriculum unknown, not "0 / 0".
    expect(find.text('Chưa có chương trình đào tạo'), findsOneWidget);
    expect(find.text('Phân bổ điểm chữ'), findsNothing);

    await tester.tap(find.text('Chi tiết'));
    await tester.pumpAndSettle();
    expect(find.text('Chưa có điểm'), findsOneWidget);

    await tester.tap(find.text('Môn học'));
    await tester.pumpAndSettle();
    expect(find.text('Không còn môn chưa có điểm'), findsOneWidget);
    await tester.tap(find.text('Chưa học'));
    await tester.pumpAndSettle();
    expect(
      find.text('Chưa có chương trình đào tạo của lớp này trên hệ thống.'),
      findsOneWidget,
    );
  });

  testWidgets(
    'partial-open student (CRM T-33/T-35): raw scores show, curriculum says unknown',
    (tester) async {
      CrmApiService.client = _server(
        summary: {
          'academic': {
            'total': 4,
            'scored': 3,
            'passed': 2,
            'failed': 1,
            'average_score': 6.0,
            'has_curriculum': false,
            'required_subjects': 0,
            'required_passed': 0,
            'remaining_subjects_count': 0,
            'academically_clear': null,
          },
          'remaining_subjects': [],
        },
      );
      await pump(tester);

      expect(find.text('6.00'), findsOneWidget);
      expect(find.text('Chưa có chương trình đào tạo'), findsOneWidget);
      expect(find.text('0 / 0 môn đạt'), findsNothing);
      expect(find.text('—'), findsOneWidget);

      await tester.tap(find.text('Chi tiết'));
      await tester.pumpAndSettle();
      expect(find.text('Môn thử nghiệm A'), findsWidgets);

      await tester.tap(find.text('Môn học'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Chưa học').first); // the filter chip
      await tester.pumpAndSettle();
      expect(find.text('Không còn môn chưa học'), findsNothing);
      expect(
        find.text('Chưa có chương trình đào tạo của lớp này trên hệ thống.'),
        findsOneWidget,
      );
    },
  );

  testWidgets('server error → retry state, header still visible; retry works', (
    tester,
  ) async {
    var fail = true;
    CrmApiService.client = MockClient((req) async {
      if (fail) return http.Response('{"error":"boom"}', 404, headers: _json);
      final body = req.url.path.endsWith('/student/me/grades')
          ? _gradesBody
          : _summaryBody;
      return http.Response(jsonEncode(body), 200, headers: _json);
    });
    await pump(tester);

    expect(find.text('Bảng điểm'), findsOneWidget);
    expect(find.text('Thử lại'), findsOneWidget);
    expect(find.byIcon(Icons.error_outline), findsOneWidget);
    expect(find.text('Tổng kết: 6.00'), findsNothing);

    fail = false;
    await tester.tap(find.text('Thử lại'));
    await tester.pumpAndSettle();
    expect(find.text('Thử lại'), findsNothing);
    expect(find.text('Tổng kết: 6.00'), findsOneWidget);
  });
}
