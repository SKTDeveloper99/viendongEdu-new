// "Nhiều đầu việc": each job's own people.
//
//   flutter test test/give_item_people_test.dart
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:viendongedu2_flutter/features/work/work_switch.dart';
import 'package:viendongedu2_flutter/features/work_home/give_task_screen.dart';
import 'package:viendongedu2_flutter/services/app_session.dart';
import 'package:viendongedu2_flutter/services/crm_api_service.dart';
import 'package:viendongedu2_flutter/theme/vd_theme.dart';

http.Response _json(Object body, [int status = 200]) => http.Response.bytes(
  utf8.encode(jsonEncode(body)),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

Map? _body;
const _send = ValueKey('give-send');

void main() {
  setUp(() {
    AppSession.instance
      ..emsToken = 'tok'
      ..userId = 'me';
    WorkSwitch.v2.value = true;
    _body = null;
    CrmApiService.client = MockClient((req) async {
      final p = req.url.path;
      if (p.endsWith('report-recipients')) {
        return _json({
          'people': [
            for (var i = 1; i <= 5; i++) {'id': 'u$i', 'full_name': 'Người $i'},
          ],
        });
      }
      if (req.method == 'POST' && p.endsWith('/v1/tasks')) {
        _body = jsonDecode(req.body) as Map;
        return _json({
          'batch_id': 'B',
          'task': {'id': 'T1'},
        }, 201);
      }
      return _json({'error': 'not here'}, 404);
    });
  });
  tearDown(() {
    CrmApiService.client = http.Client();
    WorkSwitch.v2.value = false;
    AppSession.instance
      ..emsToken = null
      ..userId = null;
  });

  Future<void> tap(WidgetTester t, Finder f) async {
    await t.ensureVisible(f);
    await t.pumpAndSettle();
    await t.tap(f);
    await t.pumpAndSettle();
  }

  Future<void> open(
    WidgetTester t, {
    Map<String, String> people = const {},
    ThemeData? theme,
    Size size = const Size(800, 3000),
    double scale = 1,
  }) async {
    t.view.physicalSize = size;
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
      MaterialApp(
        theme: theme ?? VdTheme.light(),
        builder: (c, child) => MediaQuery(
          data: MediaQuery.of(c).copyWith(textScaler: TextScaler.linear(scale)),
          child: child!,
        ),
        home: GiveTaskScreen(people: people),
      ),
    );
    await t.pumpAndSettle();
  }

  Future<void> pick(WidgetTester t, Finder button, List<int> who) async {
    await tap(t, button);
    for (final i in who) {
      await t.tap(find.widgetWithText(ListTile, 'Người $i'));
      await t.pump();
    }
    await t.tap(find.textContaining('Xong'));
    await t.pumpAndSettle();
  }

  Finder who(int i) => find.byKey(ValueKey('give-item-people-$i'));

  Future<void> jobs(WidgetTester t) async {
    await tap(t, find.byKey(const ValueKey('give-items-toggle')));
    for (var i = 0; i < 2; i++) {
      await t.enterText(find.byKey(ValueKey('give-item-title-$i')), 'Việc $i');
    }
    await t.pump();
  }

  bool enabled(WidgetTester t) =>
      t
          .widget<FilledButton>(find.byKey(_send, skipOffstage: false))
          .onPressed !=
      null;

  testWidgets('every job names its own: no form people needed', (t) async {
    await open(t);
    await jobs(t);
    expect(enabled(t), isFalse);
    await pick(t, who(0), [1]);
    expect(enabled(t), isFalse);
    await pick(t, who(1), [1, 2]);
    expect(enabled(t), isTrue);
    await tap(t, find.byKey(_send));
    expect(_body!['assignee_user_ids'], isEmpty);
    expect(
      [
        for (final i in _body!['items'] as List)
          (i as Map)['assignee_user_ids'],
      ],
      [
        ['u1'],
        ['u1', 'u2'],
      ],
    );
    expect(find.text('Đã giao việc cho 2 người.'), findsOneWidget);
    await t.pump(const Duration(seconds: 5));
  });

  testWidgets('a job without own people omits the field; partners follow '
      'each job', (t) async {
    await open(t, people: {'u1': 'Người 1'});
    await pick(t, find.byKey(const ValueKey('give-partners')), [2]);
    await jobs(t);
    await pick(t, who(1), [2]);
    await tap(t, find.byKey(_send));
    final items = (_body!['items'] as List).cast<Map>();
    expect(items[0].containsKey('assignee_user_ids'), isFalse);
    expect(items[0]['partner_user_ids'], ['u2']);
    expect(items[1]['assignee_user_ids'], ['u2']);
    expect(items[1].containsKey('partner_user_ids'), isFalse);
    expect(_body!.containsKey('partner_user_ids'), isFalse);
    expect(find.text('Đã giao việc cho 2 người.'), findsOneWidget);
    await t.pump(const Duration(seconds: 5));
  });

  testWidgets('a receiver of every job stops being a partner', (t) async {
    await open(t);
    await pick(t, find.byKey(const ValueKey('give-partners')), [2]);
    await jobs(t);
    await pick(t, who(0), [2]);
    expect(find.byKey(const ValueKey('partner-u2')), findsOneWidget);
    await pick(t, who(1), [2]);
    expect(find.byKey(const ValueKey('partner-u2')), findsNothing);
  });

  testWidgets('more than two is a count; remove one, then back to default', (
    t,
  ) async {
    await open(t);
    await jobs(t);
    await pick(t, who(0), [1, 2]);
    await pick(t, who(0), [3]);
    expect(find.text('Người nhận: 3 người'), findsOneWidget);
    await tap(
      t,
      find.descendant(
        of: find.byKey(const ValueKey('give-item-person-0-u1')),
        matching: find.byIcon(Icons.clear),
      ),
    );
    expect(find.text('Người nhận: Người 2, Người 3'), findsOneWidget);
    await tap(t, find.byKey(const ValueKey('give-item-people-clear-0')));
    expect(find.text('Người nhận: người đã chọn ở trên'), findsNWidgets(2));
  });

  testWidgets('"Mỗi người một việc" is offered for a job with two people '
      'and is sent', (t) async {
    await open(t);
    await jobs(t);
    await pick(t, who(0), [1]);
    await pick(t, who(1), [2]);
    expect(find.byKey(const ValueKey('give-mode')), findsNothing);
    await pick(t, who(1), [3]);
    await tap(t, find.text('Mỗi người một việc'));
    await tap(t, find.byKey(_send));
    expect(_body!['assignment_mode'], 'separate');
    await t.pump(const Duration(seconds: 5));
  });

  testWidgets('every job keeps its own day and time', (t) async {
    await open(t, people: {'u1': 'Người 1'});
    await jobs(t);
    final now = DateTime.now();
    final month = DateTime(now.year, now.month + 1);
    Future<void> due(int i, int day, String time) async {
      await tap(t, find.byKey(ValueKey('give-item-due-$i')));
      await t.tap(find.byTooltip('Next month'));
      await t.pumpAndSettle();
      // Two days ahead may already be next month.
      if (now.add(const Duration(days: 2)).month != now.month) {
        await t.tap(find.byTooltip('Previous month'));
        await t.pumpAndSettle();
      }
      await t.tap(find.text('$day').last);
      await t.tap(find.text('OK'));
      await t.pumpAndSettle();
      await t.tap(find.widgetWithText(ActionChip, time));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const ValueKey('time-ok')));
      await t.pumpAndSettle();
    }

    await due(0, 11, '08:00');
    await due(1, 24, '21:00');
    await tap(t, find.byKey(_send));
    String two(int n) => n.toString().padLeft(2, '0');
    final ym = '${month.year}-${two(month.month)}';
    expect(
      [for (final i in _body!['items'] as List) (i as Map)['due_at']],
      ['$ym-11T08:00:00+07:00', '$ym-24T21:00:00+07:00'],
    );
    expect(_body!.containsKey('due_at'), isFalse);
    await t.pump(const Duration(seconds: 5));
  });

  testWidgets('job people alone make an unsaved draft', (t) async {
    await open(t);
    await tap(t, find.byKey(const ValueKey('give-items-toggle')));
    await pick(t, who(0), [1]);
    await t.binding.handlePopRoute();
    await t.pumpAndSettle();
    expect(find.text('Bỏ việc đang soạn?'), findsOneWidget);
  });

  for (final dark in [false, true]) {
    testWidgets('fits 320x640 with large text (dark: $dark)', (t) async {
      await open(
        t,
        people: {'u1': 'Nguyễn Thị Phương Thảo', 'u2': 'Trần Minh Đức'},
        theme: dark ? VdTheme.dark() : VdTheme.light(),
        size: const Size(320, 640),
        scale: 1.3,
      );
      final list = find.byType(Scrollable).first;
      await t.scrollUntilVisible(
        find.byKey(const ValueKey('give-items-toggle')),
        200,
        scrollable: list,
      );
      await tap(t, find.byKey(const ValueKey('give-items-toggle')));
      await t.scrollUntilVisible(who(0), 100, scrollable: list);
      await pick(t, who(0), [3, 4]);
      await t.scrollUntilVisible(find.byKey(_send), 200, scrollable: list);
      expect(t.takeException(), isNull);
    });
  }
}
