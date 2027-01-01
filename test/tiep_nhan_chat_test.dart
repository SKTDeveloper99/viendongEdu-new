import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:viendongedu2_flutter/features/tiep_nhan/tiep_nhan_chat_screen.dart';
import 'package:viendongedu2_flutter/features/tiep_nhan/tiep_nhan_detail_screen.dart';
import 'package:viendongedu2_flutter/features/tiep_nhan/tiep_nhan_models.dart';
import 'package:viendongedu2_flutter/features/tiep_nhan/tiep_nhan_open_screen.dart';
import 'package:viendongedu2_flutter/features/tiep_nhan_chat/chat_draft.dart';
import 'package:viendongedu2_flutter/features/tiep_nhan_chat/widgets/question_groups.dart';
import 'package:viendongedu2_flutter/features/tiep_nhan_staff/tiep_nhan_staff_detail_screen.dart';
import 'package:viendongedu2_flutter/features/tiep_nhan_staff/tiep_nhan_staff_screen.dart';
import 'package:viendongedu2_flutter/models/crm_identity.dart';
import 'package:viendongedu2_flutter/screens/student_questions_screen.dart';
import 'package:viendongedu2_flutter/services/app_session.dart';
import 'package:viendongedu2_flutter/services/crm_api_service.dart';
import 'package:viendongedu2_flutter/services/tiep_nhan_push.dart';
import 'package:viendongedu2_flutter/theme/vd_theme.dart';

const _id = '11111111-2222-4333-8444-555555555555';

Map<String, dynamic> _v1({String id = _id, String status = 'open'}) => {
  'id': id,
  'ticket_no': 'TN-2701-0142',
  'status': status,
  'trust': 'verified',
  'source': 'qr',
  'met_at': '2027-01-04T02:14:00Z',
  'staff': {'id': 's1', 'name': 'Cô Hà'},
  'student': {'mssv': '2600000001', 'name': 'Lê Minh Anh'},
  'category': 'giay_to',
};

Map<String, dynamic> _v2({
  String id = _id,
  String phase = 'open',
  bool canSend = true,
  String? blocked,
  int used = 0,
  bool chat = true,
  bool canMove = true,
  String? category = 'giay_to',
}) => {
  ..._v1(id: id, status: phase == 'open' ? 'open' : 'closed'),
  'category': category,
  'phase': phase,
  'chat': chat
      ? {
          'can_send': canSend,
          'blocked': blocked,
          'used': used,
          'limit': 20,
          'max_chars': 500,
          'unread': 0,
          'last': null,
        }
      : null,
  'can_move': canMove,
  if (phase != 'open') ...{
    'close_result': 'resolved',
    'close_note': 'Đã đối chiếu biên lai.',
    'closed_at': '2027-01-05T02:00:00Z',
  },
};

http.Response _json(Object body, [int status = 200]) => http.Response(
  jsonEncode(body),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

/// Answers the ticket endpoints with [ticket]; [onSend] answers a message.
void _serve(
  Map<String, dynamic> Function() ticket, {
  http.Response Function(Map<String, dynamic> body)? onSend,
  List<Map<String, dynamic>> messages = const [],
  List<Map<String, dynamic>> conversations = const [],
}) {
  CrmApiService.client = MockClient((request) async {
    final path = request.url.path;
    if (path.endsWith('/messages') && request.method == 'POST') {
      return onSend!(jsonDecode(request.body) as Map<String, dynamic>);
    }
    if (path.endsWith('/conversations')) {
      return _json({'conversations': conversations});
    }
    if (path.endsWith('/tiep-nhan/')) {
      return _json({
        'tickets': [ticket()],
      });
    }
    if (path.endsWith('/mine')) {
      return _json({
        'tickets': [ticket()],
      });
    }
    return _json({'ticket': ticket(), 'messages': messages, 'events': []});
  });
}

Widget _app(Widget home) => MaterialApp(theme: VdTheme.light(), home: home);

void _student() {
  AppSession.instance
    ..emsToken = 'student-token'
    ..role = CrmRole.student
    ..mssv = '2600000001'
    ..isStaff = false
    ..userId = null;
}

void _office() {
  AppSession.instance
    ..emsToken = 'staff-token'
    ..role = CrmRole.staff
    ..mssv = null
    ..isStaff = true
    ..userId = 'u1';
}

Finder get _send => find.byIcon(Icons.send_outlined);

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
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

  test('a ticket without phase is v1; with phase it carries the chat', () {
    expect(TiepNhanTicket.fromJson(_v1()).v2, isNull);
    final v2 = TiepNhanTicket.fromJson(_v2(used: 3)).v2!;
    expect((v2.phase, v2.chat!.used, v2.canMove), ('open', 3, true));
    expect(TiepNhanTicket.fromJson(_v2(chat: false)).v2!.chat, isNull);
  });

  test('client ids are uuid v4 and kept per body', () {
    final uuid = RegExp(
      r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
    );
    expect(newClientId(), matches(uuid));
    final draft = ChatDraft('k');
    final first = draft.clientIdFor('a');
    expect(draft.clientIdFor('a'), first);
    expect(draft.clientIdFor('b'), isNot(first));
  });

  test('push routes, with ids checked', () {
    String? r(Map<String, dynamic> d) => studentPushRoute(d);
    expect(r({'route': '/student_questions'}), '/student_questions');
    expect(
      r({'route': '/student_questions', 'conversation_id': '42'}),
      '/student_questions/42',
    );
    expect(
      r({'route': '/student_questions', 'conversation_id': '../1'}),
      '/student_questions',
    );
    expect(r({'type': 'tiep_nhan', 'ticket_id': _id}), '/tiep_nhan/$_id');
    expect(r({'type': 'tiep_nhan', 'ticket_id': 'a/b'}), '/tiep_nhan');
    expect(r({'route': '/student/tiep-nhan'}), '/tiep_nhan');
    expect(r({'route': '/student/board'}), isNull);
  });

  testWidgets('a v1 ticket opens the old screen', (tester) async {
    final repoTicket = TiepNhanTicket.fromJson(_v1());
    expect(
      tiepNhanTicketScreen(
        repoTicket,
        const TiepNhanOpenScreen(ticketId: _id).repo,
      ),
      isA<TiepNhanDetailScreen>(),
    );
  });

  testWidgets('first prompt, counter and composer', (tester) async {
    _serve(() => _v2(category: null, used: 16));
    await tester.pumpWidget(
      _app(TiepNhanChatScreen(ticket: TiepNhanTicket.fromJson(_v2()))),
    );
    await tester.pumpAndSettle();
    expect(find.text('Bạn cần hỗ trợ việc gì?'), findsOneWidget);
    expect(find.text('Giấy tờ'), findsOneWidget);
    expect(find.text('16/20 tin nhắn'), findsOneWidget);
    expect(find.text('Viết tin nhắn…'), findsOneWidget);
  });

  testWidgets('at the limit: no composer, move button and sheet', (
    tester,
  ) async {
    _serve(() => _v2(canSend: false, blocked: 'limit', used: 20));
    await tester.pumpWidget(
      _app(TiepNhanChatScreen(ticket: TiepNhanTicket.fromJson(_v2()))),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('Phiếu đã đủ 20 tin nhắn'), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
    await tester.tap(find.text('Chuyển sang Hỏi nhà trường'));
    await tester.pumpAndSettle();
    expect(find.text('Cô Hà vẫn là người phụ trách.'), findsOneWidget);
    expect(find.text('Nội dung cần trao đổi tiếp'), findsOneWidget);
  });

  testWidgets('waiting: question asked, both answers, reason needs no stars', (
    tester,
  ) async {
    _serve(() => _v2(phase: 'waiting_student'));
    await tester.pumpWidget(
      _app(TiepNhanChatScreen(ticket: TiepNhanTicket.fromJson(_v2()))),
    );
    await tester.pumpAndSettle();
    expect(find.text('Việc của bạn đã xong chưa?'), findsOneWidget);
    expect(find.text('Chờ bạn xác nhận'), findsOneWidget);
    await tester.ensureVisible(find.text('Chưa xong'));
    await tester.tap(find.text('Chưa xong'));
    await tester.pumpAndSettle();
    expect(find.text('Việc nào chưa xong?'), findsOneWidget);
    expect(find.text('Cô Hà sẽ đọc được phần này.'), findsOneWidget);
    expect(find.byIcon(Icons.star_outline_rounded), findsNothing);
  });

  testWidgets('a failed send keeps the text and retries with the same id, '
      'also after leaving the screen', (tester) async {
    final ids = <String>[];
    var fail = true;
    _serve(
      () => _v2(),
      onSend: (body) {
        ids.add(body['client_id'] as String);
        if (fail) return _json({'error': 'Máy chủ lỗi'}, 500);
        return _json({
          'ticket': _v2(used: 1),
          'message': {
            'id': '1',
            'from': 'student',
            'body': body['body'],
            'mine': true,
            'at': '2027-01-04T02:16:00Z',
          },
        });
      },
    );
    final screen = TiepNhanChatScreen(ticket: TiepNhanTicket.fromJson(_v2()));
    await tester.pumpWidget(_app(screen));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Em chào cô');
    await tester.pump();
    await tester.tap(_send);
    await tester.pumpAndSettle();
    expect(find.text('Em chào cô'), findsOneWidget);

    await tester.pumpWidget(_app(const SizedBox()));
    await tester.pumpWidget(_app(screen));
    await tester.pumpAndSettle();
    expect(find.text('Em chào cô'), findsOneWidget);
    fail = false;
    await tester.tap(_send);
    await tester.pumpAndSettle();
    expect(ids, hasLength(2));
    expect(ids[1], ids[0]);
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      isEmpty,
    );
  });

  testWidgets('refreshes every 10 s only while on top', (tester) async {
    var reads = 0;
    CrmApiService.client = MockClient((request) async {
      reads++;
      return _json({'ticket': _v2(), 'messages': []});
    });
    await tester.pumpWidget(
      _app(TiepNhanChatScreen(ticket: TiepNhanTicket.fromJson(_v2()))),
    );
    await tester.pumpAndSettle();
    expect(reads, 1);
    await tester.pump(const Duration(seconds: 10));
    expect(reads, 2);
    Navigator.of(
      tester.element(find.byType(TextField)),
    ).push(MaterialPageRoute<void>(builder: (_) => const Scaffold()));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 30));
    expect(reads, 2);
  });

  testWidgets('Hỏi nhà trường: three groups, waiting never folded', (
    tester,
  ) async {
    CrmApiService.client = MockClient((request) async {
      if (request.url.path.endsWith('/conversations')) {
        return _json({
          'conversations': [
            {'id': 1, 'subject': 'Bài tập tuần 3', 'status': 'open'},
            {
              'id': 2,
              'subject': 'Xin chuyển lớp',
              'status': 'open',
              'support': {'status': 'in_progress'},
            },
          ],
        });
      }
      return _json({
        'tickets': [
          _v2(id: 'a'),
          _v2(id: 'b', phase: 'waiting_student'),
          _v2(id: 'c', phase: 'done', canSend: false, blocked: 'done'),
          _v1(id: 'old'),
        ],
      });
    });
    await tester.pumpWidget(_app(const StudentQuestionsScreen()));
    await tester.pumpAndSettle();
    expect(find.text('Tiếp nhận'), findsOneWidget);
    expect(find.text('3 phiếu'), findsOneWidget);
    expect(find.text('1 phiếu đã xong'), findsOneWidget);
    expect(find.text('Chờ bạn xác nhận'), findsOneWidget);
    expect(find.text('Đã xong'), findsNothing);
    await tester.scrollUntilVisible(find.text('Câu hỏi cho giảng viên'), 200);
    expect(find.text('Yêu cầu bạn đã gửi'), findsOneWidget);
    expect(
      isFinishedTicket(TiepNhanTicket.fromJson(_v2(phase: 'waiting_student'))),
      isFalse,
    );
  });

  testWidgets('Hỏi nhà trường without a v2 ticket is as before', (
    tester,
  ) async {
    _serve(
      () => _v1(),
      conversations: [
        {'id': 1, 'subject': 'Bài tập tuần 3', 'status': 'open'},
      ],
    );
    await tester.pumpWidget(_app(const StudentQuestionsScreen()));
    await tester.pumpAndSettle();
    expect(find.textContaining('Câu hỏi được gửi đến'), findsOneWidget);
    expect(find.text('Bài tập tuần 3'), findsOneWidget);
    expect(find.text('Tiếp nhận'), findsNothing);
  });

  testWidgets('staff: two tabs, report button, no referred', (tester) async {
    _office();
    _serve(() => {..._v2(), 'can_close': true});
    await tester.pumpWidget(
      _app(const TiepNhanStaffDetailScreen(ticketId: _id)),
    );
    await tester.pumpAndSettle();
    expect(find.text('Trao đổi'), findsOneWidget);
    expect(find.text('Nhắn cho sinh viên…'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'Em mang học bạ nhé');
    await tester.tap(find.text('Xử lý phiếu'));
    await tester.pumpAndSettle();
    expect(find.text('Báo đã xong, chờ SV xác nhận'), findsOneWidget);
    expect(find.text('Đã hướng dẫn nơi khác'), findsNothing);
    await tester.tap(find.text('Trao đổi'));
    await tester.pumpAndSettle();
    expect(find.text('Em mang học bạ nhé'), findsOneWidget);
    // The office account's draft is on disk, not only on screen.
    await tester.pumpWidget(_app(const SizedBox()));
    await tester.pumpWidget(
      _app(const TiepNhanStaffDetailScreen(ticketId: _id)),
    );
    await tester.pumpAndSettle();
    expect(find.text('Em mang học bạ nhé'), findsOneWidget);
  });

  testWidgets('staff: a manual ticket has no chat', (tester) async {
    _office();
    _serve(() => {..._v2(chat: false), 'can_close': true});
    await tester.pumpWidget(
      _app(const TiepNhanStaffDetailScreen(ticketId: _id)),
    );
    await tester.pumpAndSettle();
    expect(find.text('Trao đổi'), findsNothing);
    expect(find.text('Nhắn cho sinh viên…'), findsNothing);
    expect(find.text('Báo đã xong, chờ SV xác nhận'), findsOneWidget);
  });

  testWidgets('staff: a v1 ticket is unchanged', (tester) async {
    _office();
    _serve(() => {..._v1(), 'can_close': true});
    await tester.pumpWidget(
      _app(const TiepNhanStaffDetailScreen(ticketId: _id)),
    );
    await tester.pumpAndSettle();
    expect(find.text('Phiếu tiếp nhận'), findsOneWidget);
    expect(find.text('Trao đổi'), findsNothing);
    await tester.scrollUntilVisible(
      find.text('Đã hướng dẫn nơi khác'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
  });

  testWidgets('staff: a waiting ticket stays open, never closed, and can '
      'still move without can_close', (tester) async {
    _office();
    _serve(
      () => {
        ..._v2(phase: 'waiting_student', canSend: false, canMove: true),
        'can_close': false,
      },
    );
    await tester.pumpWidget(_app(const TiepNhanStaffScreen(initialTab: 1)));
    await tester.pumpAndSettle();
    expect(find.text('Chờ SV xác nhận'), findsOneWidget);
    // Even if the server listed it under closed, the phone does not.
    await tester.tap(find.text('Đã đóng'));
    await tester.pumpAndSettle();
    expect(find.text('Chờ SV xác nhận'), findsNothing);
    expect(find.text('Chưa có phiếu đã đóng.'), findsOneWidget);
    await tester.tap(find.text('Đang mở'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Lê Minh Anh'));
    await tester.pumpAndSettle();
    expect(find.byType(PopupMenuButton<void>), findsOneWidget);
  });

  testWidgets('360 px, large text, dark, keyboard open: nothing overflows', (
    tester,
  ) async {
    tester.view
      ..physicalSize = const Size(360, 640)
      ..devicePixelRatio = 1
      ..viewInsets = const FakeViewPadding(bottom: 280);
    addTearDown(tester.view.reset);
    for (final phase in ['open', 'waiting_student', 'done']) {
      _serve(
        () => _v2(phase: phase, canSend: phase != 'done', used: 19),
        messages: [
          {
            'id': '1',
            'from': 'staff',
            'name': 'Cô Hà',
            'body': 'Chào em ' * 20,
          },
        ],
      );
      await tester.pumpWidget(
        MaterialApp(
          key: ValueKey(phase),
          theme: VdTheme.dark(),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: const TextScaler.linear(1.6)),
            child: child!,
          ),
          home: TiepNhanChatScreen(ticket: TiepNhanTicket.fromJson(_v2())),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: phase);
    }
  });

  testWidgets('closed by the school: chip, reopen only when allowed', (
    tester,
  ) async {
    var allowed = true;
    _serve(
      () => {
        ..._v2(phase: 'admin_closed', canSend: false, blocked: 'admin_closed'),
        'can_reopen': allowed,
      },
    );
    for (final can in [true, false]) {
      allowed = can;
      await tester.pumpWidget(
        _app(
          TiepNhanChatScreen(
            key: ValueKey(can),
            ticket: TiepNhanTicket.fromJson(_v2()),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Nhà trường đã đóng'), findsOneWidget);
      expect(find.text('Việc của bạn đã xong chưa?'), findsNothing);
      expect(find.text('Mở lại phiếu'), can ? findsOneWidget : findsNothing);
      expect(find.text('Viết tin nhắn…'), findsNothing);
    }
    expect(
      isFinishedTicket(TiepNhanTicket.fromJson(_v2(phase: 'admin_closed'))),
      isTrue,
    );
  });

  testWidgets('an unknown phase is read-only for both sides', (tester) async {
    final future = {
      ..._v2(phase: 'parked'),
      'can_close': true,
      'can_reopen': true,
      'admin_actions': ['reply', 'close'],
    };
    _serve(() => future);
    await tester.pumpWidget(
      _app(TiepNhanChatScreen(ticket: TiepNhanTicket.fromJson(future))),
    );
    await tester.pumpAndSettle();
    expect(find.text('Chỉ xem'), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
    expect(find.text('Mở lại phiếu'), findsNothing);

    _office();
    await tester.pumpWidget(
      _app(const TiepNhanStaffDetailScreen(ticketId: _id)),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Xử lý phiếu'));
    await tester.pumpAndSettle();
    expect(find.text('Báo đã xong, chờ SV xác nhận'), findsNothing);
    expect(find.text('Quyền quản trị'), findsNothing);
    expect(find.text('Lưu'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('admin actions only as listed; reassign needs a person and a '
      'reason of 10', (tester) async {
    _office();
    Map<String, dynamic>? posted;
    var actions = <String>['reassign', 'close'];
    CrmApiService.client = MockClient((request) async {
      final path = request.url.path;
      if (path.endsWith('/people')) {
        return _json({
          'people': [
            {'id': 'u9', 'name': 'Thầy Bảo', 'role': 'Kế toán'},
          ],
        });
      }
      if (path.endsWith('/admin/reassign')) {
        posted = jsonDecode(request.body) as Map<String, dynamic>;
        return _json({'ticket': _v2()});
      }
      return _json({
        'ticket': {..._v2(), 'can_close': false, 'admin_actions': actions},
        'messages': [],
        'events': [],
      });
    });
    await tester.pumpWidget(
      _app(const TiepNhanStaffDetailScreen(ticketId: _id)),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Xử lý phiếu'));
    await tester.pumpAndSettle();
    expect(find.text('Đóng phiếu'), findsOneWidget);
    expect(find.text('Mở lại phiếu'), findsNothing);
    await tester.ensureVisible(find.text('Giao cho người khác'));
    await tester.tap(find.text('Giao cho người khác'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'Bao');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Thầy Bảo'));
    await tester.pumpAndSettle();
    final button = find.byType(FilledButton).last;
    await tester.enterText(find.byType(TextField).last, 'ngắn');
    await tester.pump();
    expect(tester.widget<FilledButton>(button).onPressed, isNull);
    await tester.enterText(find.byType(TextField).last, 'Cán bộ nghỉ phép dài');
    await tester.pump();
    await tester.ensureVisible(button);
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(posted, {'to_user_id': 'u9', 'reason': 'Cán bộ nghỉ phép dài'});

    actions = [];
    await tester.pumpWidget(_app(const SizedBox()));
    await tester.pumpWidget(
      _app(const TiepNhanStaffDetailScreen(ticketId: _id)),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Xử lý phiếu'));
    await tester.pumpAndSettle();
    expect(find.text('Quyền quản trị'), findsNothing);
  });

  testWidgets('owner loses the ticket: says so, keeps the draft, stops '
      'reading', (tester) async {
    _office();
    var reads = 0;
    var gone = false;
    CrmApiService.client = MockClient((request) async {
      reads++;
      if (gone) return _json({'error': 'Không tìm thấy phiếu.'}, 404);
      return _json({'ticket': _v2(), 'messages': [], 'events': []});
    });
    await tester.pumpWidget(
      _app(const TiepNhanStaffDetailScreen(ticketId: _id)),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Em mang học bạ nhé');
    gone = true;
    await tester.pump(const Duration(seconds: 10));
    await tester.pumpAndSettle();
    expect(find.text('Phiếu này đã được giao cho người khác.'), findsOneWidget);
    expect(find.text('Em mang học bạ nhé'), findsOneWidget);
    final after = reads;
    await tester.pump(const Duration(seconds: 60));
    expect(reads, after);
  });

  testWidgets('the student sees the new staff name on refresh', (tester) async {
    var name = 'Cô Hà';
    _serve(
      () => {
        ..._v2(),
        'staff': {'id': 's', 'name': name},
      },
    );
    await tester.pumpWidget(
      _app(TiepNhanChatScreen(ticket: TiepNhanTicket.fromJson(_v2()))),
    );
    await tester.pumpAndSettle();
    name = 'Thầy Bảo';
    await tester.pump(const Duration(seconds: 10));
    await tester.pumpAndSettle();
    expect(find.text('Thầy Bảo'), findsOneWidget);
    expect(find.text('Cô Hà'), findsNothing);
  });

  testWidgets('admin: move is offered when listed', (tester) async {
    _office();
    _serve(
      () => {
        ..._v2(canMove: false),
        'admin_actions': ['move'],
      },
    );
    await tester.pumpWidget(
      _app(const TiepNhanStaffDetailScreen(ticketId: _id)),
    );
    await tester.pumpAndSettle();
    expect(find.byType(PopupMenuButton<void>), findsOneWidget);
  });

  testWidgets('Giao cho tôi sends my own id; hidden when unknown or I own it', (
    tester,
  ) async {
    _office();
    Map<String, dynamic>? posted;
    var owner = 's1';
    CrmApiService.client = MockClient((request) async {
      if (request.url.path.endsWith('/admin/reassign')) {
        posted = jsonDecode(request.body) as Map<String, dynamic>;
        return _json({'ticket': _v2()});
      }
      return _json({
        'ticket': {
          ..._v2(),
          'staff': {'id': owner, 'name': 'Cô Hà'},
          'admin_actions': ['reassign'],
        },
        'messages': [],
        'events': [],
      });
    });
    Future<void> openSheet() async {
      await tester.pumpWidget(_app(const SizedBox()));
      await tester.pumpWidget(
        _app(const TiepNhanStaffDetailScreen(ticketId: _id)),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Xử lý phiếu'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Giao cho người khác'));
      await tester.tap(find.text('Giao cho người khác'));
      await tester.pumpAndSettle();
    }

    Future<void> closeSheet() async {
      Navigator.of(tester.element(find.byType(TextField).last)).pop();
      await tester.pumpAndSettle();
    }

    await openSheet();
    await tester.tap(find.text('Giao cho tôi'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'Tôi nhận xử lý tiếp');
    await tester.pump();
    await tester.ensureVisible(find.byType(FilledButton).last);
    await tester.tap(find.byType(FilledButton).last);
    await tester.pumpAndSettle();
    expect(posted, {'to_user_id': 'u1', 'reason': 'Tôi nhận xử lý tiếp'});

    owner = 'u1';
    await openSheet();
    expect(find.text('Giao cho tôi'), findsNothing);
    await closeSheet();

    owner = 's1';
    AppSession.instance.userId = null;
    await openSheet();
    expect(find.text('Giao cho tôi'), findsNothing);
    await closeSheet();
  });

  testWidgets('admin edit without can_close; close only when listed', (
    tester,
  ) async {
    _office();
    Map<String, dynamic>? saved;
    CrmApiService.client = MockClient((request) async {
      final path = request.url.path;
      if (path.endsWith('/update')) {
        saved = jsonDecode(request.body) as Map<String, dynamic>;
        return _json({'ticket': _v2()});
      }
      return _json({
        'ticket': {
          ..._v2(),
          'can_close': false,
          'admin_actions': ['edit'],
        },
        'messages': [],
        'events': [],
      });
    });
    await tester.pumpWidget(
      _app(const TiepNhanStaffDetailScreen(ticketId: _id)),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Xử lý phiếu'));
    await tester.pumpAndSettle();
    expect(find.text('Đóng phiếu'), findsNothing);
    expect(find.text('Báo đã xong, chờ SV xác nhận'), findsNothing);
    await tester.tap(find.text('Học phí'));
    await tester.ensureVisible(find.text('Lưu'));
    await tester.tap(find.text('Lưu'));
    await tester.pumpAndSettle();
    expect(saved!['category'], 'hoc_phi');
  });

  testWidgets('a refused admin close shows the server text', (tester) async {
    _office();
    const refusal =
        'Phiếu của chính bạn: chỉ sinh viên hoặc một quản trị khác đóng được.';
    CrmApiService.client = MockClient((request) async {
      if (request.url.path.endsWith('/admin/close')) {
        return _json({'error': refusal}, 403);
      }
      return _json({
        'ticket': {
          ..._v2(),
          'admin_actions': ['close'],
        },
        'messages': [],
        'events': [],
      });
    });
    await tester.pumpWidget(
      _app(const TiepNhanStaffDetailScreen(ticketId: _id)),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Xử lý phiếu'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Đóng phiếu'));
    await tester.tap(find.text('Đóng phiếu'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'Phiếu bị kẹt lâu rồi');
    await tester.pump();
    await tester.ensureVisible(find.byType(FilledButton).last);
    await tester.tap(find.byType(FilledButton).last);
    await tester.pumpAndSettle();
    expect(find.text(refusal), findsOneWidget);
  });
}
