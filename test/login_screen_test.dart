// Đăng nhập CRM (EMS) — không còn đăng nhập IMS từ 6.1.0.
//
// Ba luồng phải đúng: học viên đăng nhập thường, giảng viên đăng nhập
// thường (vai trò chọn qua nút chuyển ở đầu màn hình), và must_change_password
// đưa thẳng vào màn đổi mật khẩu bắt buộc thay vì vào app.
//
//   flutter test test/login_screen_test.dart
//
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:viendongedu2_flutter/models/crm_identity.dart';
import 'package:viendongedu2_flutter/features/change_password/change_password_screen.dart';
import 'package:viendongedu2_flutter/screens/login_screen.dart';
import 'package:viendongedu2_flutter/services/app_session.dart';
import 'package:viendongedu2_flutter/services/crm_api_service.dart';
import 'package:viendongedu2_flutter/services/saved_login.dart';

class _MemoryKv implements SecureKv {
  final map = <String, String>{};
  @override
  Future<String?> read(String key) async => map[key];
  @override
  Future<void> write(String key, String value) async => map[key] = value;
  @override
  Future<void> delete(String key) async => map.remove(key);
}

void main() {
  late _MemoryKv keychain;
  setUp(() {
    keychain = _MemoryKv();
    SavedLoginStore.useForTest(keychain);
    SharedPreferences.setMockInitialValues({});
    final s = AppSession.instance;
    s
      ..emsToken = null
      ..emsDenied = false
      ..role = null
      ..mssv = null
      ..teacherId = null
      ..teacherCode = null
      ..fullName = null
      ..mustChangePassword = false;
  });

  tearDown(() => CrmApiService.client = http.Client());

  /// App giả lập tối thiểu: chỉ đủ để biết đã điều hướng tới đâu, không kéo
  /// theo các màn hình thật (vốn còn gọi IMS và cần rất nhiều dữ liệu mock).
  Widget testApp() => const MaterialApp(
    initialRoute: '/login',
    routes: {'/login': _r, '/home': _home, '/gv_home': _gvHome},
  );

  testWidgets('học viên đăng nhập đúng mật khẩu vào thẳng /home', (
    tester,
  ) async {
    CrmApiService.client = MockClient((req) async {
      expect(req.url.path, '/api/auth/student/login');
      final body = jsonDecode(req.body) as Map<String, dynamic>;
      expect(body['mssv'], 'TEST2600001');
      expect(body['password'], 'TEST2600001');
      return http.Response(
        jsonEncode({
          'token': 'crm-student-token',
          'student': {
            'mssv': 'TEST2600001',
            'full_name': 'Thử Nghiệm Học Viên',
            'must_change_password': false,
          },
        }),
        200,
        headers: {'content-type': 'application/json'},
      );
    });

    await tester.pumpWidget(testApp());
    await tester.enterText(find.byType(TextField).at(0), 'TEST2600001');
    await tester.enterText(find.byType(TextField).at(1), 'TEST2600001');
    await tester.tap(find.text('Đăng nhập'));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('home')), findsOneWidget);
    expect(AppSession.instance.isLoggedIn, isTrue);
    expect(AppSession.instance.role, CrmRole.student);
    expect(AppSession.instance.mssv, 'TEST2600001');
    expect(AppSession.instance.mustChangePassword, isFalse);
  });

  // Owner 2026-11-16 (Overlord): one sign-in for office accounts and
  // teachers ("Cán bộ, GV", POST /auth/app/login); a teacher lands on /gv_home.
  testWidgets('giảng viên đăng nhập ở Cán bộ, GV vào /gv_home', (tester) async {
    CrmApiService.client = MockClient((req) async {
      expect(req.url.path, '/api/auth/app/login');
      final body = jsonDecode(req.body) as Map<String, dynamic>;
      expect(body['login'], '0601030');
      expect(body['password'], '0601030');
      return http.Response(
        jsonEncode({
          'token': 'crm-teacher-token',
          'teacher': {
            'teacher_id': '9',
            'teacher_code': '0601030',
            'full_name': 'Thử Nghiệm Giáo Viên',
          },
          'user': {
            'id': '9',
            'full_name': 'Thử Nghiệm Giáo Viên',
            'role': 'teacher',
          },
          'kinds': ['teacher'],
          'must_change_password': false,
        }),
        200,
        headers: {'content-type': 'application/json'},
      );
    });

    await tester.pumpWidget(testApp());
    await tester.tap(find.text('Cán bộ, GV'));
    await tester.pump();
    await tester.enterText(find.byType(TextField).at(0), '0601030');
    await tester.enterText(find.byType(TextField).at(1), '0601030');
    await tester.tap(find.text('Đăng nhập'));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('gv_home')), findsOneWidget);
    expect(AppSession.instance.role, CrmRole.teacher);
    expect(AppSession.instance.teacherCode, '0601030');
  });

  testWidgets('must_change_password đưa vào màn đổi mật khẩu bắt buộc, '
      'không vào thẳng app', (tester) async {
    CrmApiService.client = MockClient((req) async {
      return http.Response(
        jsonEncode({
          'token': 'crm-student-token',
          'student': {
            'mssv': 'TEST2600002',
            'full_name': 'Thử Nghiệm Học Viên Hai',
            'must_change_password': true,
          },
        }),
        200,
        headers: {'content-type': 'application/json'},
      );
    });

    await tester.pumpWidget(testApp());
    await tester.enterText(find.byType(TextField).at(0), 'TEST2600002');
    await tester.enterText(find.byType(TextField).at(1), 'TEST2600002');
    await tester.tap(find.text('Đăng nhập'));
    await tester.pumpAndSettle();

    expect(find.byType(ChangePasswordScreen), findsOneWidget);
    expect(find.byKey(const Key('home')), findsNothing);
    expect(AppSession.instance.mustChangePassword, isTrue);
    // Bắt buộc: không có nút back.
    expect(find.byIcon(Icons.arrow_back_ios), findsNothing);
  });

  testWidgets('sai mật khẩu hiện đúng thông báo lỗi từ máy chủ', (
    tester,
  ) async {
    CrmApiService.client = MockClient(
      (_) async => http.Response(
        jsonEncode({'error': 'Sai mã số sinh viên hoặc mật khẩu.'}),
        401,
        headers: {'content-type': 'application/json'},
      ),
    );

    await tester.pumpWidget(testApp());
    await tester.enterText(find.byType(TextField).at(0), 'TEST2600003');
    await tester.enterText(find.byType(TextField).at(1), 'saipassword');
    await tester.tap(find.text('Đăng nhập'));
    await tester.pumpAndSettle();

    expect(find.text('Sai mã số sinh viên hoặc mật khẩu.'), findsOneWidget);
    expect(AppSession.instance.isLoggedIn, isFalse);
  });

  http.Response studentOk(Object mustChange) => http.Response(
    jsonEncode({
      'token': 'crm-student-token',
      'student': {
        'mssv': 'TEST2600001',
        'full_name': 'Thử Nghiệm Học Viên',
        'must_change_password': mustChange,
      },
    }),
    200,
    headers: {'content-type': 'application/json'},
  );

  Future<void> signIn(WidgetTester tester, {required bool tick}) async {
    await tester.pumpWidget(testApp());
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(0), 'TEST2600001');
    await tester.enterText(find.byType(TextField).at(1), 'mat-khau-1');
    if (tick) await tester.tap(find.byKey(const Key('remember-password')));
    await tester.tap(find.text('Đăng nhập'));
    await tester.pumpAndSettle();
  }

  testWidgets('không tick: không lưu gì vào keychain', (tester) async {
    CrmApiService.client = MockClient((_) async => studentOk(false));
    await signIn(tester, tick: false);
    expect(find.byKey(const Key('home')), findsOneWidget);
    expect(keychain.map, isEmpty);
  });

  testWidgets('tick "Lưu mật khẩu": lưu vào keychain, lần sau tự điền', (
    tester,
  ) async {
    CrmApiService.client = MockClient((_) async => studentOk(false));
    await signIn(tester, tick: true);
    expect(keychain.map, hasLength(1));
    final saved = await SavedLoginStore.load();
    expect(saved?.role, 'student');
    expect(saved?.login, 'TEST2600001');
    expect(saved?.password, 'mat-khau-1');
    // Mật khẩu không nằm trong SharedPreferences.
    final prefs = await SharedPreferences.getInstance();
    expect(
      prefs.getKeys().any((k) => '${prefs.get(k)}'.contains('mat-khau-1')),
      isFalse,
    );

    // Mở lại màn đăng nhập: ô đã điền, hộp đã tick.
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(testApp());
    await tester.pumpAndSettle();
    final fields = tester
        .widgetList<TextField>(find.byType(TextField))
        .toList();
    expect(fields[0].controller!.text, 'TEST2600001');
    expect(fields[1].controller!.text, 'mat-khau-1');
    expect(
      tester
          .widget<CheckboxListTile>(find.byKey(const Key('remember-password')))
          .value,
      isTrue,
    );
  });

  testWidgets('đăng nhập lại không tick: xóa mật khẩu đã lưu', (tester) async {
    CrmApiService.client = MockClient((_) async => studentOk(false));
    await SavedLoginStore.save(
      const SavedLogin('student', 'TEST2600001', 'mat-khau-1'),
    );
    await tester.pumpWidget(testApp());
    await tester.pumpAndSettle();
    // Bỏ tick rồi đăng nhập.
    await tester.tap(find.byKey(const Key('remember-password')));
    await tester.tap(find.text('Đăng nhập'));
    await tester.pumpAndSettle();
    expect(keychain.map, isEmpty);
  });

  testWidgets('máy chủ từ chối mật khẩu đã lưu: xóa nó', (tester) async {
    CrmApiService.client = MockClient(
      (_) async => http.Response(
        jsonEncode({'error': 'Sai mã số sinh viên hoặc mật khẩu.'}),
        401,
        headers: {'content-type': 'application/json'},
      ),
    );
    await SavedLoginStore.save(
      const SavedLogin('student', 'TEST2600001', 'cu'),
    );
    await tester.pumpWidget(testApp());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Đăng nhập'));
    await tester.pumpAndSettle();
    expect(keychain.map, isEmpty);
    expect(find.text('Sai mã số sinh viên hoặc mật khẩu.'), findsOneWidget);
  });

  testWidgets('phải đổi mật khẩu: không lưu mật khẩu cũ dù đã tick', (
    tester,
  ) async {
    CrmApiService.client = MockClient((_) async => studentOk(true));
    await signIn(tester, tick: true);
    expect(find.byType(ChangePasswordScreen), findsOneWidget);
    expect(keychain.map, isEmpty);
  });

  test('keychain hỏng: đọc/ghi không ném lỗi', () async {
    SavedLoginStore.useForTest(_BrokenKv());
    expect(await SavedLoginStore.load(), isNull);
    await SavedLoginStore.save(const SavedLogin('student', 'a', 'b'));
    await SavedLoginStore.clear();
  });
}

class _BrokenKv implements SecureKv {
  @override
  Future<String?> read(String key) => throw Exception('keychain');
  @override
  Future<void> write(String key, String value) => throw Exception('keychain');
  @override
  Future<void> delete(String key) => throw Exception('keychain');
}

Widget _r(BuildContext _) => const LoginScreen();
Widget _home(BuildContext _) =>
    const Scaffold(key: Key('home'), body: Text('home'));
Widget _gvHome(BuildContext _) =>
    const Scaffold(key: Key('gv_home'), body: Text('gv_home'));
