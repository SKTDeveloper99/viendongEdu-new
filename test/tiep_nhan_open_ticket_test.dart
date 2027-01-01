// Two bugs from the live phone test: a notification tap pushed a second copy
// of the open ticket, and "Báo đã xong" lost the unsaved "Việc gì?" choice.
import 'dart:convert';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:viendongedu2_flutter/components/open_item.dart';
import 'package:viendongedu2_flutter/features/tiep_nhan/tiep_nhan_chat_screen.dart';
import 'package:viendongedu2_flutter/features/tiep_nhan/tiep_nhan_detail_screen.dart';
import 'package:viendongedu2_flutter/features/tiep_nhan/tiep_nhan_models.dart';
import 'package:viendongedu2_flutter/features/tiep_nhan/tiep_nhan_open_screen.dart';
import 'package:viendongedu2_flutter/features/tiep_nhan_staff/tiep_nhan_staff_detail_screen.dart';
import 'package:viendongedu2_flutter/features/tiep_nhan_staff/tiep_nhan_staff_screen.dart';
import 'package:viendongedu2_flutter/models/crm_identity.dart';
import 'package:viendongedu2_flutter/services/app_session.dart';
import 'package:viendongedu2_flutter/services/crm_api_service.dart';
import 'package:viendongedu2_flutter/services/notification_service.dart';
import 'package:viendongedu2_flutter/services/tiep_nhan_push.dart';
import 'package:viendongedu2_flutter/theme/vd_theme.dart';

const _id = '11111111-2222-4333-8444-555555555555';
const _other = '99999999-2222-4333-8444-555555555555';

/// The server: one ticket shape for every id, plus a log of the calls.
class _Server {
  bool chat = true;
  bool v2 = true;
  bool failUpdate = false;
  String? category = 'giay_to';
  String? content;
  final calls = <String>[];
  final bodies = <Map<String, dynamic>>[];

  Map<String, dynamic> ticket(String id) => {
    'id': id,
    'ticket_no': 'TN-2701-0142',
    'status': 'open',
    'trust': 'verified',
    'met_at': '2027-01-04T02:14:00Z',
    'staff': {'id': 's1', 'name': 'Cô Hà'},
    'student': {'mssv': '2600000001', 'name': 'Lê Minh Anh'},
    'category': category,
    'content': content,
    'can_close': true,
    if (v2) ...{
      'phase': 'open',
      'chat': chat
          ? {'can_send': true, 'used': 0, 'limit': 20, 'max_chars': 500}
          : null,
    },
  };

  Future<http.Response> handle(http.Request r) async {
    final path = r.url.path;
    final parts = r.url.pathSegments;
    calls.add('${r.method} ${parts.last}');
    http.Response json(Object body, [int status = 200]) => http.Response(
      jsonEncode(body),
      status,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );
    if (r.method == 'POST') {
      final body = jsonDecode(r.body) as Map<String, dynamic>;
      bodies.add(body);
      if (path.endsWith('/update')) {
        if (failUpdate) return json({'error': 'Máy chủ lỗi'}, 500);
        category = body['category'] as String? ?? category;
        content = body['content'] as String?;
      }
      return json({'ticket': ticket(_id)});
    }
    if (path.endsWith('/mine') || path.endsWith('/tiep-nhan/')) {
      return json({
        'tickets': [ticket(_id), ticket(_other)],
      });
    }
    return json({'ticket': ticket(parts.last), 'messages': [], 'events': []});
  }

  int count(String call) => calls.where((c) => c == call).length;
}

late _Server _server;
late GlobalKey<NavigatorState> _nav;

Future<void> _pumpApp(WidgetTester tester) async {
  tester.view.physicalSize = const Size(800, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      navigatorKey: _nav,
      theme: VdTheme.light(),
      home: const Scaffold(body: Text('home')),
      onGenerateRoute: (s) {
        final n = s.name ?? '';
        return MaterialPageRoute<void>(
          settings: s,
          builder: (_) => n == '/tiep_nhan_staff/phieu'
              ? const TiepNhanStaffScreen(initialTab: 1)
              : TiepNhanOpenScreen(ticketId: n.substring('/tiep_nhan/'.length)),
        );
      },
    ),
  );
}

Future<void> _open(WidgetTester tester, Widget screen) async {
  _nav.currentState!.push(MaterialPageRoute<void>(builder: (_) => screen));
  await tester.pumpAndSettle();
}

void _student() => AppSession.instance
  ..emsToken = 'student-token'
  ..role = CrmRole.student
  ..mssv = '2600000001'
  ..isStaff = false
  ..userId = null;

void _office() => AppSession.instance
  ..emsToken = 'staff-token'
  ..role = CrmRole.staff
  ..mssv = null
  ..isStaff = true
  ..userId = 'u1';

Widget _studentChat() =>
    TiepNhanChatScreen(ticket: TiepNhanTicket.fromJson(_server.ticket(_id)));
Widget _staffDetail() => const TiepNhanStaffDetailScreen(ticketId: _id);

RemoteMessage _push(bool staff, String id) => RemoteMessage(
  data: {
    if (staff) 'category': 'tiep_nhan' else 'type': 'tiep_nhan',
    'ticket_id': id,
  },
);

Future<void> _tap(
  WidgetTester tester,
  RemoteMessage message, {
  required bool banner,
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

Finder _all(Type type) => find.byType(type, skipOffstage: false);

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    _server = _Server();
    _nav = GlobalKey<NavigatorState>();
    setNotificationNavigatorKey(_nav);
    CrmApiService.client = MockClient(_server.handle);
    _student();
  });
  tearDown(() {
    CrmApiService.client = http.Client();
    AppSession.instance
      ..emsToken = null
      ..role = null
      ..mssv = null
      ..isStaff = false
      ..userId = null;
  });

  for (final banner in [false, true]) {
    final how = banner ? 'banner' : 'system notification';

    for (final staff in [false, true]) {
      final who = staff ? 'staff' : 'student';
      testWidgets('$who, $how, same ticket: refreshed, not pushed twice', (
        tester,
      ) async {
        staff ? _office() : _student();
        await _pumpApp(tester);
        await _open(tester, staff ? _staffDetail() : _studentChat());
        final detail = 'GET $_id';
        final before = _server.count(detail);
        await _tap(tester, _push(staff, _id), banner: banner);
        expect(
          _all(staff ? TiepNhanStaffDetailScreen : TiepNhanChatScreen),
          findsOneWidget,
        );
        expect(_all(TiepNhanStaffScreen), findsNothing);
        expect(_server.count(detail), greaterThan(before));
        await _back(tester);
        expect(find.text('home'), findsOneWidget);
      });

      testWidgets('$who, $how, a different ticket is still opened', (
        tester,
      ) async {
        staff ? _office() : _student();
        await _pumpApp(tester);
        await _open(tester, staff ? _staffDetail() : _studentChat());
        await _tap(tester, _push(staff, _other), banner: banner);
        // Staff pushes open the "Phiếu" list, as before.
        expect(
          _all(staff ? TiepNhanStaffScreen : TiepNhanChatScreen),
          staff ? findsOneWidget : findsNWidgets(2),
        );
      });
    }
  }

  testWidgets('a ticket opened by a notification counts as open', (
    tester,
  ) async {
    await _pumpApp(tester);
    await _tap(tester, _push(false, _id), banner: false);
    await _tap(tester, _push(false, _id), banner: true);
    expect(_all(TiepNhanChatScreen), findsOneWidget);
    await _back(tester);
    expect(find.text('home'), findsOneWidget);
  });

  testWidgets('a covered ticket keeps what is on top and says so', (
    tester,
  ) async {
    await _pumpApp(tester);
    await _open(tester, _studentChat());
    await _open(tester, const Scaffold(body: TextField()));
    await tester.enterText(find.byType(TextField), 'đang gõ');
    await _tap(tester, _push(false, _id), banner: false);
    expect(find.text('đang gõ'), findsOneWidget);
    expect(find.text(OpenKind.studentTicket.alreadyOpenText), findsOneWidget);
    expect(_all(TiepNhanChatScreen), findsOneWidget);
  });

  testWidgets('the v1 student screen is tracked; a closed one is forgotten', (
    tester,
  ) async {
    _server.v2 = false;
    await _pumpApp(tester);
    await _open(
      tester,
      TiepNhanDetailScreen(
        ticket: TiepNhanTicket.fromJson(_server.ticket(_id)),
      ),
    );
    await _tap(tester, _push(false, _id), banner: false);
    expect(_all(TiepNhanOpenScreen), findsNothing);
    await _back(tester);
    expect(OpenItem.refreshInstead('/tiep_nhan/$_id', const {}), isFalse);
  });

  testWidgets('a student screen does not count for the staff push', (
    tester,
  ) async {
    await _pumpApp(tester);
    await _open(tester, _studentChat());
    expect(
      OpenItem.refreshInstead('/tiep_nhan_staff/phieu', {'ticket_id': _id}),
      isFalse,
    );
  });

  // ── "Báo đã xong" saves what is chosen first ──

  Future<void> openStaff(WidgetTester tester) async {
    _office();
    await _pumpApp(tester);
    await _open(tester, _staffDetail());
    if (_server.v2 && _server.chat) {
      await tester.tap(find.text('Xử lý phiếu'));
      await tester.pumpAndSettle();
    }
    _server.calls.clear();
    _server.bodies.clear();
  }

  Future<void> report(WidgetTester tester) async {
    await tester.tap(find.text('Đã giải quyết'));
    await tester.enterText(
      find.widgetWithText(
        TextField,
        _server.v2 ? 'Ghi chú đã làm gì' : 'Ghi chú đóng phiếu',
      ),
      'Đã đối chiếu biên lai và báo lại cho sinh viên.',
    );
    await tester.pump();
    await tester.tap(
      find.widgetWithText(
        FilledButton,
        _server.v2 ? 'Báo đã xong, chờ SV xác nhận' : 'Đóng phiếu',
      ),
    );
    await tester.pumpAndSettle();
  }

  bool selected(WidgetTester tester, String label) => tester
      .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, label))
      .selected;

  for (final v2 in [true, false]) {
    final kind = v2 ? 'chat ticket' : 'older ticket';
    testWidgets('$kind: unsaved choice is saved before closing', (
      tester,
    ) async {
      _server.v2 = v2;
      await openStaff(tester);
      await tester.tap(find.text('Học phí'));
      await report(tester);
      expect(_server.calls.where((c) => c.startsWith('POST')), [
        'POST update',
        'POST close',
      ]);
      expect(_server.bodies.first['category'], 'hoc_phi');
    });
  }

  testWidgets('a failed save does not report done and keeps the input', (
    tester,
  ) async {
    await openStaff(tester);
    _server.failUpdate = true;
    await tester.tap(find.text('Học phí'));
    await tester.enterText(
      find.widgetWithText(TextField, 'Nội dung'),
      'Xin giấy xác nhận',
    );
    await report(tester);
    expect(_server.count('POST update'), 1);
    expect(_server.count('POST close'), 0);
    expect(find.textContaining('Máy chủ gặp sự cố'), findsOneWidget);
    expect(selected(tester, 'Học phí'), isTrue);
    expect(find.text('Xin giấy xác nhận'), findsOneWidget);
    expect(
      find.text('Đã đối chiếu biên lai và báo lại cho sinh viên.'),
      findsOneWidget,
    );
  });

  testWidgets('nothing changed: no extra save', (tester) async {
    await openStaff(tester);
    await report(tester);
    expect(_server.count('POST update'), 0);
    expect(_server.count('POST close'), 1);
  });

  testWidgets('a live refresh keeps the choice and follows untouched fields', (
    tester,
  ) async {
    await openStaff(tester);
    await tester.tap(find.text('Học phí'));
    await tester.pump();
    _server.content = 'Ghi từ máy khác';
    tiepNhanPushTicketId = _id;
    tiepNhanPushTick.value++;
    await tester.pumpAndSettle();
    expect(selected(tester, 'Học phí'), isTrue);
    expect(find.text('Ghi từ máy khác'), findsOneWidget);
    await report(tester);
    // The save must not put the old, empty content back.
    expect(_server.bodies.first['content'], 'Ghi từ máy khác');
  });
}
