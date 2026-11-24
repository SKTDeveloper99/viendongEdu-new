// A class the student is already in on the official roster (IMS result with
// lmh_id = the offering id, portals-registration-repo.js getResults) shows
// "Đã xếp lớp", not "Đăng ký". Fixtures fictional.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:viendongedu2_flutter/models/crm_identity.dart';
import 'package:viendongedu2_flutter/screens/registration_screen.dart';
import 'package:viendongedu2_flutter/services/app_session.dart';
import 'package:viendongedu2_flutter/services/ems_api_service.dart';

http.Response _ok(Object b) => http.Response.bytes(
  utf8.encode(jsonEncode(b)),
  200,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    AppSession.instance
      ..emsToken = 'test-token'
      ..role = CrmRole.student
      ..mssv = 'TEST2600001';
  });
  tearDown(() => EmsApiService.client = http.Client());

  void serve(List<Map<String, dynamic>> results) {
    EmsApiService.client = MockClient((req) async {
      final p = req.url.path;
      if (p.endsWith('/registration/periods')) {
        return _ok({
          'semester_code': '261',
          'periods': [
            {
              'period_id': '125',
              'period_name': 'Học kỳ thử',
              'start_at': '2026-01-01T00:00:00.000Z',
              'end_at': '2030-01-01T00:00:00.000Z',
              'is_open': true,
              'semester_code': '261',
            },
          ],
        });
      }
      if (p.endsWith('/registration/offerings')) {
        return _ok({
          'period_id': '125',
          'curriculum_resolved': true,
          'offerings': [
            {
              'offering_id': '169',
              'class_code': '06THC-TEST',
              'subject_name': 'Môn thử nghiệm',
              'max_size': 50,
            },
          ],
        });
      }
      if (p.endsWith('/registration/results')) {
        return _ok({'semester_code': '261', 'results': results});
      }
      return http.Response('{}', 404);
    });
  }

  testWidgets('already placed in the class: no Đăng ký button', (t) async {
    serve([
      {
        'lmh_id': '169',
        'class_code': '06THC-TEST',
        'subject_name': 'Môn thử nghiệm',
        'status': '1',
        'source': 'ims_roster',
      },
    ]);
    await t.pumpWidget(const MaterialApp(home: RegistrationScreen()));
    await t.pumpAndSettle();
    expect(find.text('Đăng ký'), findsNothing);
    expect(find.widgetWithText(ElevatedButton, 'Đã xếp lớp'), findsOneWidget);
    final b = t.widget<ElevatedButton>(
      find.widgetWithText(ElevatedButton, 'Đã xếp lớp'),
    );
    expect(b.onPressed, isNull);
  });

  testWidgets('a recorded request names its class from the offering', (
    t,
  ) async {
    // EMS request rows carry only the subject name (no class_code).
    serve([
      {
        'id': 'req-1',
        'offering_id': '169',
        'subject_name': 'Môn thử nghiệm',
        'status': 'pending',
        'source': 'ems_request',
        'synced_to_ims': false,
      },
    ]);
    await t.pumpWidget(const MaterialApp(home: RegistrationScreen()));
    await t.pumpAndSettle();
    expect(find.text('06THC-TEST'), findsOneWidget);
  });
}
