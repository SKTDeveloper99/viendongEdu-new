import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:viendongedu2_flutter/features/work_home/give_task_screen.dart';
import 'package:viendongedu2_flutter/services/app_session.dart';
import 'package:viendongedu2_flutter/services/crm_api_service.dart';
import 'package:viendongedu2_flutter/theme/vd_theme.dart';

http.Response _json(Object body, [int status = 200]) => http.Response.bytes(
  utf8.encode(jsonEncode(body)),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

final _people = [
  {'id': 'u1', 'full_name': 'Người A'},
  {'id': 'u2', 'full_name': 'Người B'},
  {'id': 'u3', 'full_name': 'Người C'},
];

Map<String, dynamic>? _created;

void _mock() {
  AppSession.instance.emsToken = 'tok';
  _created = null;
  CrmApiService.client = MockClient((req) async {
    if (req.method == 'GET' && req.url.path.endsWith('report-recipients')) {
      return _json({'people': _people});
    }
    if (req.method == 'POST' && req.url.path.endsWith('/v1/tasks')) {
      _created = jsonDecode(req.body) as Map<String, dynamic>;
      return _json({
        'task': {'id': 'T1'},
      }, 201);
    }
    return _json({'error': 'x'}, 404);
  });
}

Future<void> _open(WidgetTester tester) async {
  _mock();
  await tester.pumpWidget(
    MaterialApp(
      theme: VdTheme.light(),
      home: const GiveTaskScreen(people: {'u1': 'Người A'}),
    ),
  );
}

Future<void> _addPartner(WidgetTester tester, String name) async {
  await tester.ensureVisible(find.byKey(const ValueKey('give-partners')));
  await tester.tap(find.byKey(const ValueKey('give-partners')));
  await tester.pumpAndSettle();
  await tester.tap(find.text(name));
  await tester.pump();
  await tester.tap(find.textContaining('Xong'));
  await tester.pumpAndSettle();
}

void main() {
  tearDown(() {
    CrmApiService.client = http.Client();
    AppSession.instance.emsToken = null;
  });

  testWidgets('partners are sent in the create request', (tester) async {
    await _open(tester);
    await _addPartner(tester, 'Người B');
    expect(find.text('Người phối hợp (1)'), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, 'Làm báo cáo');
    await tester.pump();
    await tester.ensureVisible(find.byKey(const ValueKey('give-send')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('give-send')));
    await tester.pumpAndSettle();
    expect(_created!['partner_user_ids'], ['u2']);
    expect(_created!['assignee_user_ids'], ['u1']);
  });

  testWidgets('a receiver is not offered as a partner, nor the reverse', (
    tester,
  ) async {
    await _open(tester);
    await tester.tap(find.byKey(const ValueKey('give-partners')));
    await tester.pumpAndSettle();
    expect(find.text('Người A'), findsNothing); // already doing the work
    expect(find.text('Người B'), findsOneWidget);
    await tester.tap(find.text('Người B'));
    await tester.pump();
    await tester.tap(find.textContaining('Xong'));
    await tester.pumpAndSettle();
    // The receiver picker no longer offers the partner.
    await tester.tap(find.text('Người A')); // receivers button label
    await tester.pumpAndSettle();
    expect(find.text('Người B'), findsNothing);
    expect(find.text('Người C'), findsOneWidget);
  });

  testWidgets('removing a chip removes the id', (tester) async {
    await _open(tester);
    await _addPartner(tester, 'Người B');
    await _addPartner(tester, 'Người C');
    expect(find.text('Người phối hợp (2)'), findsOneWidget);
    final del = find.descendant(
      of: find.byKey(const ValueKey('partner-u2')),
      matching: find.byIcon(Icons.clear),
    );
    await tester.tap(del);
    await tester.pump();
    expect(find.byKey(const ValueKey('partner-u2')), findsNothing);
    await tester.enterText(find.byType(TextField).first, 'Việc');
    await tester.pump();
    await tester.ensureVisible(find.byKey(const ValueKey('give-send')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('give-send')));
    await tester.pumpAndSettle();
    expect(_created!['partner_user_ids'], ['u3']);
  });

  testWidgets('no partners sends no field', (tester) async {
    await _open(tester);
    await tester.enterText(find.byType(TextField).first, 'Việc');
    await tester.pump();
    await tester.ensureVisible(find.byKey(const ValueKey('give-send')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('give-send')));
    await tester.pumpAndSettle();
    expect(_created!.containsKey('partner_user_ids'), isFalse);
  });

  testWidgets('a chosen partner alone counts as something to lose', (
    tester,
  ) async {
    await _open(tester);
    await _addPartner(tester, 'Người B');
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Bỏ việc đang soạn?'), findsOneWidget);
  });
}
