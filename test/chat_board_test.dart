// "Trao đổi của sinh viên": the dashboard, the read-only thread, sharing, and
// the bell and push that open it. Payloads follow the contract. Fictional.
import 'dart:async';
import 'dart:convert';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:viendongedu2_flutter/components/open_item.dart';
import 'package:viendongedu2_flutter/features/bell/bell_screen.dart';
import 'package:viendongedu2_flutter/features/chat_board/chat_board_list_screen.dart';
import 'package:viendongedu2_flutter/features/chat_board/chat_board_thread_screen.dart';
import 'package:viendongedu2_flutter/features/chat_board/chat_board_thread_view_model.dart';
import 'package:viendongedu2_flutter/features/work_home/work_home_screen.dart';
import 'package:viendongedu2_flutter/main.dart';
import 'package:viendongedu2_flutter/models/chat_board.dart';
import 'package:viendongedu2_flutter/models/crm_identity.dart';
import 'package:viendongedu2_flutter/services/app_session.dart';
import 'package:viendongedu2_flutter/services/crm_api_service.dart';
import 'package:viendongedu2_flutter/services/notification_service.dart';
import 'package:viendongedu2_flutter/services/work_push_route.dart';
import 'package:viendongedu2_flutter/theme/vd_theme.dart';

const _id = '901';

Map<String, dynamic> _row({
  String id = _id,
  String name = 'Lê Minh Anh',
  int? viewers = 0,
}) => {
  'id': id,
  'subject': 'Hỏi học phí',
  'student_name': name,
  'student_mssv': '2600000001',
  'target_type': 'ketoan',
  'target_label': 'Kế toán',
  'status': 'open',
  'responsible_name': null,
  'last_message_at': '2027-01-01T02:14:00.000Z',
  'last_message_preview': 'Em muốn hỏi.',
  'viewer_count': ?viewers,
};

http.Response _json(Object body, [int status = 200]) => http.Response.bytes(
  utf8.encode(jsonEncode(body)),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

class _Server {
  var canShare = true;
  var gone = false;
  var failWrite = false;
  final viewers = <Map<String, dynamic>>[];
  final requests = <http.Request>[];

  /// Holds the answer of a list search until completed.
  final held = <String, Completer<void>>{};

  Map<String, dynamic> get detail => {
    'conversation': _row(viewers: canShare ? viewers.length : null),
    'messages': [
      {
        'id': '1',
        'sender_type': 'student',
        'actor_name': null,
        'body': 'Em muốn hỏi.',
        'created_at': '2027-01-01T02:14:00.000Z',
      },
      {
        'id': '2',
        'sender_type': 'staff',
        'actor_name': 'Cô Hà',
        'body': 'Cô trả lời em.',
        'created_at': '2027-01-01T02:20:00.000Z',
      },
    ],
    'can_share': canShare,
    'viewers': viewers,
  };

  Iterable<http.Request> at(String method, String end) =>
      requests.where((r) => r.method == method && r.url.path.endsWith(end));

  Future<http.Response> answer(http.Request r) async {
    requests.add(r);
    final path = r.url.path;
    if (path.endsWith('/chat-board')) {
      final q = r.url.queryParameters['q'] ?? '';
      final page = int.parse(r.url.queryParameters['page']!);
      await held[q]?.future;
      return _json({
        'can_share': canShare,
        'scope': canShare ? 'all' : 'shared',
        'total': 31,
        'page': page,
        'page_size': 30,
        'conversations': [
          _row(
            name: q.isEmpty ? 'Trang $page' : 'Tìm $q',
            viewers: canShare ? 2 : null,
          ),
        ],
      });
    }
    if (path.endsWith('/chat-board/people')) {
      return _json({
        'people': [
          {
            'user_id': 'u9',
            'full_name': 'Thầy Bình',
            'role_label': 'Giảng viên',
            'unit': 'Khoa CNTT',
          },
        ],
      });
    }
    if (path.contains('/chat-board/')) {
      if (gone) return _json({'error': 'Không tìm thấy.'}, 404);
      if (r.method != 'GET' && failWrite) {
        return _json({'error': 'Người này không nhận được quyền xem.'}, 400);
      }
      if (r.method == 'POST') {
        final b = jsonDecode(r.body) as Map<String, dynamic>;
        viewers.add({
          'user_id': b['user_id'],
          'full_name': 'Thầy Bình',
          'role_label': 'Giảng viên',
          'reason': b['reason'],
          'granted_by_name': 'Quản trị',
          'granted_at': '2027-01-01T03:00:00.000Z',
        });
      }
      if (r.method == 'DELETE') viewers.clear();
      return _json(detail);
    }
    if (path.endsWith('/v1/notifications')) {
      return _json({
        'notifications': [
          {
            'id': 'n1',
            'kind': 'user',
            'category': 'chat_board',
            'title': 'Bạn được xem một cuộc trao đổi',
            'body': 'Hỏi học phí',
            'created_at': '2027-01-01T02:00:00Z',
            'read_at': '2027-01-01T02:00:00Z',
            'payload': {'route': 'chat-board', 'conversation_id': _id},
          },
        ],
      });
    }
    return _json({
      'counts': {},
      'can': {},
      'kinds': ['staff'],
      'tickets': [],
    });
  }
}

const _push = RemoteMessage(
  data: {
    'category': 'chat_board',
    'route': 'chat-board',
    'conversation_id': _id,
  },
);

void main() {
  late _Server server;
  final session = AppSession.instance;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    session
      ..emsToken = 'tok'
      ..role = CrmRole.staff
      ..isStaff = true
      ..userId = 'u1'
      ..chatBoard = false;
    server = _Server();
    CrmApiService.client = MockClient(server.answer);
  });
  tearDown(() {
    CrmApiService.client = http.Client();
    session
      ..emsToken = null
      ..role = null
      ..isStaff = false
      ..userId = null
      ..chatBoard = false;
  });

  Widget app(Widget home) => MaterialApp(theme: VdTheme.light(), home: home);

  Future<void> show(WidgetTester t, Widget screen) async {
    await t.pumpWidget(app(screen));
    await t.pumpAndSettle();
  }

  const thread = ChatBoardThreadScreen(conversationId: _id);

  test('parses rows, detail and people', () {
    server.viewers.add({'user_id': 7, 'full_name': 'A', 'reason': 'vì'});
    final d = ChatBoardDetail.fromJson(server.detail);
    expect(d.conversation.id, _id);
    expect(d.conversation.responsibleName, '');
    expect(d.conversation.viewerCount, 1);
    expect(d.messages.map((m) => m.fromStudent), [true, false]);
    expect(d.viewers.single.userId, '7');
    expect(ChatBoardRow.fromJson(_row(viewers: null)).viewerCount, isNull);
    final p = ChatBoardPage.fromJson({
      'conversations': [_row()],
      'scope': 'all',
      'total': 31,
      'page': 1,
      'page_size': 30,
      'can_share': true,
    });
    expect((p.scope, p.total, p.canShare), ('all', 31, true));
  });

  test('flag: absent is false, present is kept, sign-out clears it', () async {
    final base = {
      'user': {'id': 'u1'},
      'kinds': ['staff'],
    };
    expect(session.applyAppMe({...base, 'permissions': {}}), isFalse);
    expect(session.chatBoard, isFalse);
    final on = {
      ...base,
      'permissions': {'chatBoard': true},
    };
    expect(session.applyAppMe(on), isTrue);
    expect(session.applyAppMe(on), isFalse);
    expect(session.chatBoard, isTrue);
    await session.persist();
    session.chatBoard = false;
    expect(await session.tryRestore(), isTrue);
    expect(session.chatBoard, isTrue);
    // A server that stopped sending it turns it off.
    expect(session.applyAppMe({...base, 'permissions': {}}), isTrue);
    expect(session.chatBoard, isFalse);
    session.chatBoard = true;
    await session.clear(revokeDevice: false);
    expect(session.chatBoard, isFalse);
    expect(
      CrmIdentity.fromAppLogin({
        'permissions': {'chatBoard': true},
      }).chatBoard,
      isTrue,
    );
  });

  for (final flag in [false, true]) {
    testWidgets('home tile, flag $flag', (t) async {
      t.view.physicalSize = const Size(360, 640);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      session.chatBoard = flag;
      CrmApiService.client = MockClient(
        (r) async => _json({
          'counts': {},
          'can': {},
          'kinds': ['staff'],
          'permissions': {'chatBoard': flag},
        }),
      );
      await t.pumpWidget(app(const WorkHomeScreen()));
      await t.pump(const Duration(seconds: 1));
      expect(
        find.text('Trao đổi của sinh viên'),
        flag ? findsOneWidget : findsNothing,
      );
      expect(t.takeException(), isNull);
      await t.pumpWidget(const SizedBox());
    });
  }

  testWidgets('list: rows, viewer count, filters, search and paging', (
    t,
  ) async {
    await show(t, const ChatBoardListScreen());
    expect(find.text('Trang 1 · 2600000001'), findsOneWidget);
    expect(find.textContaining('2 người được xem'), findsOneWidget);
    expect(find.textContaining('Chưa có người phụ trách'), findsOneWidget);

    await t.tap(find.text('Trang sau'));
    await t.pumpAndSettle();
    expect(find.text('Trang 2 · 2600000001'), findsOneWidget);
    expect(find.text('Trang 2/2'), findsOneWidget);

    await t.tap(find.widgetWithText(ChoiceChip, 'Kế toán'));
    await t.pumpAndSettle();
    var q = server.at('GET', '/chat-board').last.url.queryParameters;
    expect(q, {'target': 'ketoan', 'page': '1'});

    final before = server.at('GET', '/chat-board').length;
    await t.enterText(find.byType(TextField), 'a');
    await t.pump(const Duration(milliseconds: 100));
    await t.enterText(find.byType(TextField), 'an');
    await t.pump(const Duration(milliseconds: 400));
    await t.pumpAndSettle();
    expect(server.at('GET', '/chat-board').length, before + 1);
    q = server.at('GET', '/chat-board').last.url.queryParameters;
    expect(q['q'], 'an');
  });

  testWidgets('an older search answering late is dropped', (t) async {
    await show(t, const ChatBoardListScreen());
    final slow = server.held['cũ'] = Completer<void>();
    await t.enterText(find.byType(TextField), 'cũ');
    await t.pump(const Duration(milliseconds: 400));
    await t.enterText(find.byType(TextField), 'mới');
    await t.pump(const Duration(milliseconds: 400));
    await t.pumpAndSettle();
    slow.complete();
    await t.pumpAndSettle();
    expect(find.text('Tìm mới · 2600000001'), findsOneWidget);
    expect(find.textContaining('Tìm cũ'), findsNothing);
  });

  testWidgets('a viewer reads only', (t) async {
    server.canShare = false;
    await show(t, thread);
    expect(find.text('Chỉ xem'), findsOneWidget);
    expect(find.text('Cô trả lời em.'), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
    expect(find.byTooltip('Ai được xem'), findsNothing);
    expect(server.at('GET', '/$_id').single.url.query, isEmpty);
    await t.pump(const Duration(seconds: 10));
    await t.pumpAndSettle();
    expect(server.at('GET', '/$_id').last.url.query, 'poll=1');
  });

  testWidgets('404 after reading clears the content', (t) async {
    await show(t, thread);
    server.gone = true;
    await t.pump(const Duration(seconds: 10));
    await t.pumpAndSettle();
    expect(find.text('Cô trả lời em.'), findsNothing);
    expect(find.textContaining('Lê Minh Anh'), findsNothing);
    expect(find.text(ChatBoardThreadViewModel.lostText), findsOneWidget);
  });

  testWidgets('admin shares and unshares on a small screen', (t) async {
    t.view.physicalSize = const Size(360, 640);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await show(t, thread);
    await t.tap(find.byTooltip('Ai được xem'));
    await t.pumpAndSettle();
    t.view.viewInsets = const FakeViewPadding(bottom: 300);
    await t.pumpAndSettle();

    final search = find.widgetWithText(TextField, 'Tìm người theo tên');
    final reason = find.widgetWithText(
      TextField,
      'Lý do (bắt buộc, ít nhất 3 ký tự)',
    );
    final add = find.widgetWithText(FilledButton, 'Cho xem');
    await t.enterText(search, 'Bì');
    await t.pumpAndSettle();
    await t.ensureVisible(find.text('Thầy Bình'));
    await t.tap(find.text('Thầy Bình'));
    await t.pumpAndSettle();
    expect(t.widget<FilledButton>(add).onPressed, isNull); // no reason yet

    // A refusal keeps the person and the reason.
    server.failWrite = true;
    await t.enterText(reason, 'Cần tư vấn');
    await t.pumpAndSettle();
    await t.ensureVisible(add);
    await t.tap(add);
    await t.pumpAndSettle();
    expect(find.text('Người này không nhận được quyền xem.'), findsOneWidget);
    expect(find.text('Cần tư vấn'), findsOneWidget);
    expect(find.text('Đã chọn: Thầy Bình'), findsOneWidget);

    // Two taps, one request.
    server.failWrite = false;
    await t.ensureVisible(add);
    await t.tap(add);
    await t.tap(add);
    await t.pumpAndSettle();
    expect(server.at('POST', '/viewers').length, 2);
    expect(jsonDecode(server.at('POST', '/viewers').last.body), {
      'user_id': 'u9',
      'reason': 'Cần tư vấn',
    });
    expect(find.text('Lý do: Cần tư vấn'), findsOneWidget);
    expect(find.text('Đã chọn: Thầy Bình'), findsNothing);

    final remove = find.widgetWithText(TextButton, 'Bỏ quyền xem');
    await t.ensureVisible(remove);
    await t.tap(remove);
    await t.pumpAndSettle();
    await t.tap(find.widgetWithText(FilledButton, 'Bỏ quyền xem'));
    await t.pumpAndSettle();
    expect(server.at('DELETE', '/viewers/u9').length, 1);
    expect(find.text('Chưa chia sẻ cho ai.'), findsOneWidget);
    expect(t.takeException(), isNull);
  });

  test('push data: safe ids only, never another conversation screen', () {
    expect(workItemPushRoute(_push.data), '/chat_board/901');
    for (final bad in ['../1', '', 'a/b', null]) {
      expect(
        workItemPushRoute({'route': 'chat-board', 'conversation_id': bad}),
        '/bell',
      );
    }
    expect(chatBoardPushId({'conversation_id': _id}), isNull);
  });

  testWidgets('push and bell open the thread once', (t) async {
    await t.pumpWidget(const MyApp());
    // The app's own routes, without waiting out the splash screen.
    final routes = t.widget<MaterialApp>(find.byType(MaterialApp));
    final key = GlobalKey<NavigatorState>();
    await t.pumpWidget(const SizedBox());
    await t.pump(const Duration(seconds: 5)); // splash timers
    await t.pumpWidget(
      MaterialApp(
        navigatorKey: key,
        theme: VdTheme.light(),
        home: const Scaffold(body: Text('home')),
        onGenerateRoute: routes.onGenerateRoute,
      ),
    );
    setNotificationNavigatorKey(key);
    int threads() => find
        .byType(ChatBoardThreadScreen, skipOffstage: false)
        .evaluate()
        .length;

    NotificationService.instance.handleNotificationTap(_push);
    await t.pumpAndSettle();
    expect(threads(), 1);
    final reads = server.at('GET', '/$_id').length;
    NotificationService.instance.handleNotificationTap(_push);
    await t.pumpAndSettle();
    expect(threads(), 1);
    expect(server.at('GET', '/$_id').length, greaterThan(reads));

    key.currentState!.push(
      MaterialPageRoute<void>(builder: (_) => const BellScreen()),
    );
    await t.pumpAndSettle();
    await t.tap(find.text('Bạn được xem một cuộc trao đổi'));
    await t.pumpAndSettle();
    expect(threads(), 1);
    expect(find.text(OpenKind.chatBoard.alreadyOpenText), findsOneWidget);
  });

  testWidgets('a bell with the thread closed opens it', (t) async {
    await show(t, const BellScreen());
    await t.tap(find.text('Bạn được xem một cuộc trao đổi'));
    await t.pumpAndSettle();
    expect(find.byType(ChatBoardThreadScreen), findsOneWidget);
  });
}
