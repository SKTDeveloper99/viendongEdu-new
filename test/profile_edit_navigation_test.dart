// Nút sửa hồ sơ (hv_profile_info_screen / gv_profile_info_screen) điều
// hướng sang ProfileEditScreen ('/profile_edit') — bot A5, 2026-09-25.
//
//   flutter test test/profile_edit_navigation_test.dart
//
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:viendongedu2_flutter/models/crm_identity.dart';
import 'package:viendongedu2_flutter/models/crm_teacher_profile.dart';
import 'package:viendongedu2_flutter/screens/gv_profile_info_screen.dart';
import 'package:viendongedu2_flutter/screens/hv_profile_info_screen.dart';
import 'package:viendongedu2_flutter/screens/profile_edit_screen.dart';
import 'package:viendongedu2_flutter/services/app_session.dart';
import 'package:viendongedu2_flutter/services/crm_api_service.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });
  tearDown(() => CrmApiService.client = http.Client());

  Widget testApp(Widget home) => MaterialApp(
    home: home,
    routes: {'/profile_edit': (context) => const ProfileEditScreen()},
  );

  testWidgets('học viên: nút sửa hồ sơ mở ProfileEditScreen', (tester) async {
    AppSession.instance
      ..emsToken = 'test-token'
      ..role = CrmRole.student
      ..mssv = 'TEST2600001'
      ..fullName = 'Thử Nghiệm';

    CrmApiService.client = MockClient((request) async {
      if (request.url.path.endsWith('/student/me')) {
        return http.Response(
          jsonEncode({
            'student': {
              'mssv': 'TEST2600001',
              'full_name': 'Thử Nghiệm',
              'email': 'thunghiem@thunghiem.test',
              'phone': '0900000000',
            },
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      }
      return http.Response('{}', 404);
    });

    await tester.pumpWidget(testApp(const HvProfileInfoScreen()));
    await tester.pumpAndSettle();

    expect(find.text('Sửa hồ sơ'), findsNothing);
    await tester.tap(find.byTooltip('Sửa hồ sơ'));
    await tester.pumpAndSettle();

    // Đã điều hướng sang ProfileEditScreen — tiêu đề của nó xuất hiện.
    expect(find.text('Sửa hồ sơ'), findsOneWidget);
  });

  testWidgets('giảng viên: nút sửa hồ sơ mở ProfileEditScreen', (tester) async {
    AppSession.instance
      ..emsToken = 'test-token'
      ..role = CrmRole.teacher
      ..teacherId = '99'
      ..teacherCode = 'GV-TEST'
      ..fullName = 'Thử Nghiệm';

    CrmApiService.client = MockClient((request) async {
      if (request.url.path.endsWith('/teacher/me')) {
        return http.Response(
          jsonEncode({
            'teacher': {
              'teacher_id': '99',
              'teacher_code': 'GV-TEST',
              'name': 'Thử Nghiệm',
              'email': 'gv@thunghiem.test',
              'phone': '0922222222',
            },
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      }
      return http.Response('{}', 404);
    });

    await tester.pumpWidget(
      testApp(
        GvProfileInfoScreen(
          profile: const CrmTeacherProfile(
            teacherId: '99',
            teacherCode: 'GV-TEST',
            name: 'Thử Nghiệm',
          ),
          fallbackName: 'Thử Nghiệm',
          teacherCode: 'GV-TEST',
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Sửa hồ sơ'));
    await tester.pumpAndSettle();

    expect(find.text('Sửa hồ sơ'), findsOneWidget);
  });

  testWidgets(
    'lưu hồ sơ: dòng Đã lưu lúc nằm lại, sửa tiếp thì thành chưa lưu',
    (tester) async {
      AppSession.instance
        ..emsToken = 'test-token'
        ..role = CrmRole.teacher
        ..teacherId = '99';
      var patchStatus = 200;
      CrmApiService.client = MockClient((request) async {
        final json = {
          'teacher': {
            'teacher_id': '99',
            'name': 'Thử Nghiệm',
            'email': 'gv@thunghiem.test',
            'phone': '0922222222',
          },
        };
        if (request.method == 'PATCH' && patchStatus != 200) {
          return http.Response(
            jsonEncode({'error': 'Số điện thoại đã được dùng.'}),
            patchStatus,
            headers: {'content-type': 'application/json'},
          );
        }
        return http.Response(
          jsonEncode(json),
          200,
          headers: {'content-type': 'application/json'},
        );
      });
      await tester.pumpWidget(testApp(const ProfileEditScreen()));
      await tester.pumpAndSettle();
      expect(find.textContaining('Đã lưu lúc'), findsNothing);

      await tester.enterText(find.byType(TextFormField).at(1), '0933333333');
      await tester.pump();
      expect(find.text('Có thay đổi chưa lưu'), findsOneWidget);

      patchStatus = 422;
      await tester.tap(find.text('Lưu thay đổi'));
      await tester.pumpAndSettle();
      expect(find.text('Số điện thoại đã được dùng.'), findsWidgets);
      expect(find.text('0933333333'), findsOneWidget, reason: 'input kept');

      patchStatus = 200;
      await tester.tap(find.text('Lưu thay đổi'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Đã lưu lúc'), findsOneWidget);

      await tester.enterText(find.byType(TextFormField).at(1), '0944444444');
      await tester.pump();
      expect(find.text('Có thay đổi chưa lưu'), findsOneWidget);
      expect(find.textContaining('Đã lưu lúc'), findsNothing);
    },
  );
}
