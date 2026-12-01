// LAW P-32 on the phone: the group's own head (or an admin) adds and removes
// ordinary members; nobody else sees the buttons, and a head is never
// removable here. The server's `can_manage_members` decides. Fixtures
// fictional.
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:viendongedu2_flutter/features/nhom/nhom_screens.dart';
import 'package:viendongedu2_flutter/services/app_session.dart';
import 'package:viendongedu2_flutter/services/ems_api_service.dart';
import 'package:viendongedu2_flutter/theme/vd_theme.dart';

http.Response _ok(Object body) => http.Response(
  jsonEncode(body),
  200,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

void main() {
  late List<http.Request> calls;

  setUp(() {
    calls = [];
    AppSession.instance.emsToken = 'test-token';
    AppSession.instance.userId = 'u-me';
  });

  tearDown(() {
    EmsApiService.client = http.Client();
    AppSession.instance.emsToken = null;
    AppSession.instance.userId = null;
  });

  void serve({required bool canManageMembers}) {
    EmsApiService.client = MockClient((req) async {
      calls.add(req);
      final p = req.url.path;
      if (req.method == 'DELETE') return _ok({'ok': true});
      if (p.endsWith('/spaces/s1')) {
        return _ok({
          'space': {'id': 's1', 'name': 'Nhóm thử'},
          'members': [
            {'user_id': 'u-head', 'role': 'lead', 'full_name': 'Trưởng Thử'},
            {'user_id': 'u-a', 'role': 'member', 'full_name': 'Người A'},
            {'user_id': 'u-me', 'role': 'member', 'full_name': 'Tôi Thử'},
          ],
          'counts': {},
          'can_manage': false,
          'can_manage_members': canManageMembers,
        });
      }
      if (p.endsWith('/directory/report-recipients')) {
        return _ok({
          'people': [
            {'id': 'u-a', 'full_name': 'Người A'},
            {'id': 'u-b', 'full_name': 'Người B'},
            {'id': 'u-c', 'full_name': 'Người C'},
          ],
        });
      }
      if (req.method == 'POST' && p.endsWith('/spaces/s1/members')) {
        final who = (jsonDecode(req.body) as Map)['user_id'];
        if (who == 'u-c') {
          const no = 'Nhóm này đã đủ 30 người. Hỏi quản trị viên để thêm.';
          return http.Response(
            jsonEncode({'error': no, 'message': no}),
            403,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }
        return _ok({'ok': true, 'added': true});
      }
      if (p.endsWith('/feed')) return _ok({'feed': []});
      if (p.endsWith('/tasks')) return _ok({'assignments': []});
      return _ok({'lists': []});
    });
  }

  Future<void> openMembers(WidgetTester t) async {
    await t.pumpWidget(
      MaterialApp(
        theme: VdTheme.light(),
        home: const NhomScreen(spaceId: 's1', name: 'Nhóm thử'),
      ),
    );
    await t.pumpAndSettle();
    await t.tap(find.textContaining('Thành viên ('));
    await t.pumpAndSettle();
  }

  testWidgets('head: add button; remove only on others who are not heads', (
    t,
  ) async {
    serve(canManageMembers: true);
    await openMembers(t);
    expect(find.text('Thêm người vào nhóm'), findsOneWidget);
    // Người A only: never the head, never the person themself.
    expect(find.byTooltip('Bỏ khỏi nhóm'), findsOneWidget);
  });

  testWidgets('add: members already in are not offered; a refusal part-way '
      'names that person and keeps the server sentence', (t) async {
    serve(canManageMembers: true);
    await openMembers(t);
    await t.tap(find.text('Thêm người vào nhóm'));
    await t.pumpAndSettle();
    expect(find.widgetWithText(ListTile, 'Người A'), findsNothing);
    await t.tap(find.widgetWithText(ListTile, 'Người B'));
    await t.pump();
    await t.tap(find.widgetWithText(ListTile, 'Người C'));
    await t.pump();
    await t.tap(find.text('Xong (2)'));
    await t.pumpAndSettle();
    final posts = calls
        .where((c) => c.method == 'POST' && c.url.path.endsWith('/members'))
        .map((c) => (jsonDecode(c.body) as Map)['user_id'])
        .toList();
    expect(posts, ['u-b', 'u-c']);
    expect(find.textContaining('Đã thêm 1 người.'), findsOneWidget);
    expect(
      find.textContaining('Chưa thêm được Người C: Nhóm này đã đủ 30 người.'),
      findsOneWidget,
    );
  });

  testWidgets('ordinary member: no add, no remove', (t) async {
    serve(canManageMembers: false);
    await openMembers(t);
    expect(find.text('Thêm người vào nhóm'), findsNothing);
    expect(find.byTooltip('Bỏ khỏi nhóm'), findsNothing);
  });

  testWidgets('remove asks first; Thôi sends nothing, yes sends DELETE', (
    t,
  ) async {
    serve(canManageMembers: true);
    await openMembers(t);
    await t.tap(find.byTooltip('Bỏ khỏi nhóm'));
    await t.pumpAndSettle();
    expect(find.text('Bỏ Người A khỏi nhóm?'), findsOneWidget);
    await t.tap(find.text('Thôi'));
    await t.pumpAndSettle();
    expect(calls.where((c) => c.method == 'DELETE'), isEmpty);

    await t.tap(find.byTooltip('Bỏ khỏi nhóm'));
    await t.pumpAndSettle();
    await t.tap(find.text('Bỏ khỏi nhóm'));
    await t.pumpAndSettle();
    final del = calls.where((c) => c.method == 'DELETE').toList();
    expect(del.single.url.path, endsWith('/spaces/s1/members/u-a'));
    expect(find.text('Đã bỏ Người A khỏi nhóm.'), findsOneWidget);
  });
}
