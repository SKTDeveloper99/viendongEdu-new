// A notification tap must not stack a second copy of an open Hỏi nhà trường
// conversation or staff support request.
import 'dart:convert';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:viendongedu2_flutter/components/open_item.dart';
import 'package:viendongedu2_flutter/features/bell/bell_screen.dart';
import 'package:viendongedu2_flutter/features/student_support/support_request_screen.dart';
import 'package:viendongedu2_flutter/models/crm_identity.dart';
import 'package:viendongedu2_flutter/screens/student_questions_screen.dart';
import 'package:viendongedu2_flutter/services/app_session.dart';
import 'package:viendongedu2_flutter/services/crm_api_service.dart';
import 'package:viendongedu2_flutter/services/notification_service.dart';
import 'package:viendongedu2_flutter/theme/vd_theme.dart';

const _id = '11111111-2222-4333-8444-555555555555';

late GlobalKey<NavigatorState> _nav;
final _calls = <String>[];

http.Response _json(Object body) => http.Response.bytes(
  utf8.encode(jsonEncode(body)),
  200,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

Future<http.Response> _server(http.Request r) async {
  final path = r.url.path;
  final last = r.url.pathSegments.last;
  _calls.add(path);
  if (path.endsWith('/student/conversations')) {
    return _json({
      'conversations': [
        {'id': '901', 'subject': 'Học phí', 'status': 'open'},
      ],
    });
  }
  if (path.contains('/student/conversations/')) {
    return _json({
      'conversation': {'id': last, 'subject': 'Trao đổi $last'},
      'messages': [],
    });
  }
  if (path.endsWith('/student-support/$last')) {
    return _json({
      'request': {'id': last, 'state': 'active', 'version': 1},
      'messages': [],
      'can_resolve': true,
    });
  }
  if (path.endsWith('/v1/notifications')) {
    return _json({
      'notifications': [
        {
          'id': 'n1',
          'kind': 'user',
          'title': 'Yêu cầu hỗ trợ',
          'body': 'Có tin mới',
          'created_at': '2027-01-01T02:00:00Z',
          'read_at': '2027-01-01T02:00:00Z',
          'payload': {'route': 'student-support', 'request_id': _id},
        },
      ],
    });
  }
  return _json({'tickets': [], 'requests': []});
}

Future<void> _pumpApp(WidgetTester tester) async {
  await tester.pumpWidget(
    MaterialApp(
      navigatorKey: _nav,
      theme: VdTheme.light(),
      home: const Scaffold(body: Text('home')),
      onGenerateRoute: (s) {
        final n = s.name ?? '';
        final id = n.substring(n.lastIndexOf('/') + 1);
        return MaterialPageRoute<void>(
          settings: s,
          builder: (_) => n.startsWith('/student_support/')
              ? SupportRequestScreen(requestId: id)
              : n == '/bell'
              ? const BellScreen()
              : StudentQuestionsScreen(openThreadId: id),
        );
      },
    ),
  );
}

Future<void> _push(WidgetTester tester, Widget screen) async {
  _nav.currentState!.push(MaterialPageRoute<void>(builder: (_) => screen));
  await tester.pumpAndSettle();
}

RemoteMessage _reply(String id) =>
    RemoteMessage(data: {'route': '/student_questions', 'conversation_id': id});

const _support = RemoteMessage(
  data: {'route': 'student-support', 'request_id': _id},
);

Future<void> _tap(
  WidgetTester tester,
  RemoteMessage message, {
  bool banner = false,
}) async {
  final service = NotificationService.instance;
  if (banner) {
    service.showInAppBanner('Thông báo thử', 'Tin mới', message);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Thông báo thử'));
  } else {
    service.handleNotificationTap(message);
  }
  await tester.pumpAndSettle();
  await tester.pump(const Duration(seconds: 5)); // banner auto-close timer
}

Future<void> _back(WidgetTester tester) async {
  await _nav.currentState!.maybePop();
  await tester.pumpAndSettle();
}

/// Screens in the stack, hidden ones included. Threads are private widgets.
int _count(String type) => find
    .byWidgetPredicate(
      (w) => w.runtimeType.toString() == type,
      skipOffstage: false,
    )
    .evaluate()
    .length;
int get _threads => _count('_QuestionThreadScreen');
int get _lists => _count('StudentQuestionsScreen');
int get _requests => _count('SupportRequestScreen');
int _reads(String end) => _calls.where((c) => c.endsWith(end)).length;

void _student() => AppSession.instance
  ..emsToken = 't'
  ..role = CrmRole.student
  ..isStaff = false;

void _office() => AppSession.instance
  ..emsToken = 't'
  ..role = CrmRole.staff
  ..isStaff = true
  ..userId = 'u1';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    _calls.clear();
    _nav = GlobalKey<NavigatorState>();
    setNotificationNavigatorKey(_nav);
    CrmApiService.client = MockClient(_server);
    _student();
  });
  tearDown(() {
    CrmApiService.client = http.Client();
    AppSession.instance
      ..emsToken = null
      ..role = null
      ..isStaff = false
      ..userId = null;
  });

  for (final banner in [false, true]) {
    final how = banner ? 'banner' : 'system notification';

    testWidgets('$how: thread from the ticket view is not stacked, '
        'typed text stays', (tester) async {
      await _pumpApp(tester);
      await _push(tester, studentThreadScreen('901'));
      await tester.enterText(find.byType(TextField), 'đang gõ');
      final before = _reads('/conversations/901');
      await _tap(tester, _reply('901'), banner: banner);
      expect((_threads, _lists), (1, 0));
      expect(find.text('đang gõ'), findsOneWidget);
      expect(_reads('/conversations/901'), greaterThan(before));
      await _back(tester);
      expect(find.text('home'), findsOneWidget);
    });

    testWidgets('$how: a push opens list + thread once; two Backs', (
      tester,
    ) async {
      await _pumpApp(tester);
      await _tap(tester, _reply('901'), banner: banner);
      await _tap(tester, _reply('901'), banner: banner);
      expect((_threads, _lists), (1, 1));
      await _back(tester);
      expect((_threads, _lists), (0, 1));
      await _back(tester);
      expect(find.text('home'), findsOneWidget);
    });

    testWidgets('$how: support request is not stacked', (tester) async {
      _office();
      await _pumpApp(tester);
      await _tap(tester, _support, banner: banner);
      expect(_requests, 1);
      await tester.enterText(find.byType(TextField), 'cô trả lời');
      final before = _reads('/student-support/$_id');
      await _tap(tester, _support, banner: banner);
      expect(_requests, 1);
      expect(find.text('cô trả lời'), findsOneWidget);
      expect(_reads('/student-support/$_id'), greaterThan(before));
      await _back(tester);
      expect(find.text('home'), findsOneWidget);
    });
  }

  testWidgets('thread opened from the list is not stacked', (tester) async {
    await _pumpApp(tester);
    await _push(tester, const StudentQuestionsScreen());
    await tester.tap(find.text('Học phí'));
    await tester.pumpAndSettle();
    await _tap(tester, _reply('901'));
    expect((_threads, _lists), (1, 1));
  });

  testWidgets('list on top: only the thread is added', (tester) async {
    await _pumpApp(tester);
    await _push(tester, const StudentQuestionsScreen());
    await _tap(tester, _reply('901'));
    expect((_threads, _lists), (1, 1));
    await _back(tester);
    await _back(tester);
    expect(find.text('home'), findsOneWidget);
  });

  testWidgets('another conversation still opens', (tester) async {
    await _pumpApp(tester);
    await _push(tester, studentThreadScreen('901'));
    await _tap(tester, _reply('902'));
    expect(_threads, 2);
  });

  testWidgets('a covered conversation says so, in its own words', (
    tester,
  ) async {
    await _pumpApp(tester);
    await _push(tester, studentThreadScreen('901'));
    await _push(tester, const Scaffold(body: Text('khác')));
    await _tap(tester, _reply('901'));
    expect(_threads, 1);
    expect(find.text(OpenKind.conversation.alreadyOpenText), findsOneWidget);
    expect(find.textContaining('Phiếu'), findsNothing);
  });

  testWidgets('ids of different kinds never match', (tester) async {
    await _pumpApp(tester);
    await _push(tester, studentThreadScreen('901'));
    for (final route in ['/tiep_nhan/901', '/student_support/901']) {
      expect(OpenItem.refreshInstead(route), isFalse);
    }
  });

  testWidgets('the bell over an open request does not stack it', (
    tester,
  ) async {
    _office();
    await _pumpApp(tester);
    await _push(tester, const SupportRequestScreen(requestId: _id));
    await _push(tester, const BellScreen());
    await tester.tap(find.text('Yêu cầu hỗ trợ'));
    await tester.pumpAndSettle();
    expect(_requests, 1);
    expect(find.text(OpenKind.supportRequest.alreadyOpenText), findsOneWidget);
  });

  testWidgets('a malformed request id goes to the bell', (tester) async {
    _office();
    await _pumpApp(tester);
    await _tap(
      tester,
      const RemoteMessage(
        data: {'route': 'student-support', 'request_id': '../1'},
      ),
    );
    expect(find.byType(BellScreen), findsOneWidget);
    expect(_requests, 0);
  });
}
