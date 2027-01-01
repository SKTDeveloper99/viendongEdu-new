// The staff owner's side of a student support request (T-45/T-78): bell, list,
// conversation and reply. Payloads follow the server's shape. Fictional.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:viendongedu2_flutter/features/bell/bell_screen.dart';
import 'package:viendongedu2_flutter/features/student_support/support_request_screen.dart';
import 'package:viendongedu2_flutter/features/tiep_nhan_staff/tiep_nhan_staff_screen.dart';
import 'package:viendongedu2_flutter/models/crm_identity.dart';
import 'package:viendongedu2_flutter/models/support_request.dart';
import 'package:viendongedu2_flutter/services/app_session.dart';
import 'package:viendongedu2_flutter/services/crm_api_service.dart';
import 'package:viendongedu2_flutter/theme/vd_theme.dart';

const _id = '11111111-2222-4333-8444-555555555555';
const _me = 'user-me';

Map<String, dynamic> _request({
  String id = _id,
  String owner = _me,
  String state = 'active',
  int version = 1,
  String name = 'Lê Minh Anh',
}) => {
  'id': id,
  'conversation_id': '901',
  'student_mssv': '2600000001',
  'student_name': name,
  'title': 'Tiếp theo phiếu TN-2701-0142 · Giấy tờ',
  'submission': 'Em cần giấy xác nhận.',
  'disposition': 'direct_support',
  'state': state,
  'owner_user_id': owner,
  'owner_name': 'Cô Hà',
  'version': version,
  'due_at': '2027-01-04T02:14:00.000Z',
};

Map<String, dynamic> _message(
  String id,
  String body, {
  String from = 'student',
}) => {
  'id': id,
  'sender_type': from,
  'body': body,
  'created_at': '2027-01-01T02:14:00.000Z',
  'actor_name': from == 'staff' ? 'Cô Hà' : null,
};

http.Response _json(Object body, [int status = 200]) => http.Response.bytes(
  utf8.encode(jsonEncode(body)),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

/// The support endpoints with the server's version check.
class _Server {
  final messages = [_message('1', 'Em cần giấy xác nhận.')];
  final posts = <Map<String, dynamic>>[];
  var version = 1;
  var state = 'active';
  var owner = _me;

  /// Answer of the next note: null = saved; 'lost' = saved, answer lost;
  /// 'down' = not saved.
  String? next;

  Map<String, dynamic> get detail => {
    'request': _request(owner: owner, state: state, version: version),
    'events': [],
    'participants': [],
    'messages': messages,
    'can_manage': false,
    'can_resolve': owner == _me,
  };

  Future<http.Response> answer(http.Request req) async {
    final path = req.url.path;
    if (path.endsWith('/student-support/$_id/note')) {
      final body = jsonDecode(req.body) as Map<String, dynamic>;
      posts.add(body);
      final fail = next;
      next = null;
      if (fail == 'down') return _json({'error': 'x'}, 500);
      if (body['version'] != version) {
        return _json({'error': 'Yêu cầu đã thay đổi. Vui lòng tải lại.'}, 409);
      }
      version++;
      messages.add(
        _message('${messages.length + 1}', '${body['note']}', from: 'staff'),
      );
      if (fail == 'lost') return _json({'error': 'x'}, 502);
      return _json(detail);
    }
    if (path.endsWith('/student-support/$_id')) return _json(detail);
    if (path.endsWith('/student-support')) {
      expect(req.url.queryParameters['bucket'], 'ongoing');
      return _json({
        'requests': [
          _request(),
          _request(id: 'other', owner: 'someone', name: 'Người Khác'),
        ],
      });
    }
    return _json({'tickets': []});
  }
}

void main() {
  late _Server server;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    AppSession.instance
      ..emsToken = 'tok'
      ..role = CrmRole.teacher
      ..userId = _me;
    server = _Server();
    CrmApiService.client = MockClient(server.answer);
  });
  tearDown(() {
    CrmApiService.client = http.Client();
    AppSession.instance
      ..emsToken = null
      ..role = null
      ..userId = null;
  });

  Widget app(Widget home) => MaterialApp(theme: VdTheme.light(), home: home);

  Future<void> open(WidgetTester t) async {
    await t.pumpWidget(app(const SupportRequestScreen(requestId: _id)));
    await t.pumpAndSettle();
  }

  Future<void> send(WidgetTester t, [String? text]) async {
    if (text != null) await t.enterText(find.byType(TextField), text);
    await t.pump();
    await t.tap(find.byTooltip('Gửi tin nhắn'));
    await t.pumpAndSettle();
  }

  String typed(WidgetTester t) =>
      t.widget<TextField>(find.byType(TextField)).controller!.text;

  test('parses the detail the server sends', () {
    final d = SupportDetail.fromJson(server.detail);
    expect(d.request.version, 1);
    expect(d.request.studentName, 'Lê Minh Anh');
    expect(d.messages.single.fromStudent, isTrue);
    expect(d.canReply, isTrue);
    server.state = 'satisfied';
    expect(SupportDetail.fromJson(server.detail).canReply, isFalse);
  });

  testWidgets('a support bell opens that request and is marked read', (
    t,
  ) async {
    final reads = <String>[];
    CrmApiService.client = MockClient((req) async {
      if (req.url.path.endsWith('/v1/notifications')) {
        return _json({
          'notifications': [
            {
              'id': 'n1',
              'kind': 'user',
              'category': 'student_support',
              'title': 'Bạn được phân công hỗ trợ sinh viên',
              'body': 'Tiếp theo phiếu TN-2701-0142',
              'created_at': '2027-01-01T02:00:00Z',
              'payload': {'route': 'student-support', 'request_id': _id},
            },
          ],
        });
      }
      if (req.method == 'PATCH') {
        reads.add(req.url.path);
        return _json({'ok': true});
      }
      return server.answer(req);
    });
    await t.pumpWidget(app(const BellScreen()));
    await t.pumpAndSettle();
    await t.tap(find.text('Bạn được phân công hỗ trợ sinh viên'));
    await t.pumpAndSettle();
    expect(find.byType(SupportRequestScreen), findsOneWidget);
    expect(find.text('Em cần giấy xác nhận.'), findsOneWidget);
    expect(reads.single, endsWith('/v1/notifications/user/n1/read'));
  });

  testWidgets('the Phiếu tab lists my open requests and opens one', (t) async {
    await t.pumpWidget(app(const TiepNhanStaffScreen(initialTab: 1)));
    await t.pumpAndSettle();
    expect(find.text('Hỏi nhà trường bạn đang phụ trách'), findsOneWidget);
    expect(find.text('Người Khác'), findsNothing);
    await t.tap(find.text('Lê Minh Anh'));
    await t.pumpAndSettle();
    expect(find.byType(SupportRequestScreen), findsOneWidget);
  });

  testWidgets('no request, no section', (t) async {
    CrmApiService.client = MockClient(
      (req) async => _json({'requests': [], 'tickets': []}),
    );
    await t.pumpWidget(app(const TiepNhanStaffScreen(initialTab: 1)));
    await t.pumpAndSettle();
    expect(find.textContaining('Hỏi nhà trường'), findsNothing);
  });

  testWidgets('a reply is posted as a student-visible note and shown', (
    t,
  ) async {
    await open(t);
    expect(find.textContaining('Quét mã'), findsNothing);
    await send(t, 'Cô đã nhận.');
    expect(server.posts.single, {
      'note': 'Cô đã nhận.',
      'visibility': 'student',
      'version': 1,
    });
    expect(find.text('Cô đã nhận.'), findsOneWidget);
    expect(typed(t), isEmpty);
  });

  testWidgets('a failed send keeps the text; the retry posts once', (t) async {
    await open(t);
    server.next = 'down';
    await send(t, 'Cô đã nhận.');
    expect(typed(t), 'Cô đã nhận.');
    expect(find.textContaining('Máy chủ gặp sự cố'), findsOneWidget);
    await send(t);
    expect(server.posts.length, 2);
    expect(server.messages.length, 2);
    expect(typed(t), isEmpty);
  });

  testWidgets('a lost answer does not send the reply twice', (t) async {
    await open(t);
    server.next = 'lost';
    await send(t, 'Cô đã nhận.');
    expect(typed(t), 'Cô đã nhận.');
    await send(t);
    expect(server.posts.length, 1);
    expect(server.messages.length, 2);
    expect(typed(t), isEmpty);
  });

  testWidgets('a changed request is reloaded and the text kept', (t) async {
    await open(t);
    server.messages.add(_message('2', 'Em hỏi thêm.'));
    server.version = 2;
    await send(t, 'Cô đã nhận.');
    expect(find.text('Em hỏi thêm.'), findsOneWidget);
    expect(typed(t), 'Cô đã nhận.');
    await send(t);
    expect(server.posts.last['version'], 2);
    expect(typed(t), isEmpty);
  });

  testWidgets('someone who is not the owner cannot reply', (t) async {
    server.owner = 'someone';
    await open(t);
    expect(find.byType(TextField), findsNothing);
    expect(find.text('Chỉ người phụ trách trả lời sinh viên.'), findsOneWidget);
  });
}
