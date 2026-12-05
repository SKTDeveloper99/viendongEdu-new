import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:viendongedu2_flutter/core/remote/app_settings.dart';
import 'package:viendongedu2_flutter/features/gate/gate_host.dart';

Map<String, dynamic> _gate({String mode = 'hard', String? button}) => {
  'id': 'g1',
  'title': 'Thông báo quan trọng',
  'body': 'Nội dung ${'rất dài ' * 200}',
  'mode': mode,
  'kind': 'notice',
  'button': ?button,
};

void _set(Map<String, dynamic>? g) => AppSettings.apply(AppSettings(gate: g));

Widget _app(List<String> posts, {bool failAck = false, double scale = 1}) =>
    MaterialApp(
      builder: (c, w) => MediaQuery(
        data: MediaQuery.of(c).copyWith(textScaler: TextScaler.linear(scale)),
        child: w!,
      ),
      home: GateHost(
        accountId: () => 'u1',
        ack: (id) async {
          posts.add(id);
          if (failAck) throw Exception('offline');
        },
        child: const Text('HOME'),
      ),
    );

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    GateHost.resetSession();
    AppSettings.apply(AppSettings.defaults);
  });
  tearDown(() => AppSettings.apply(AppSettings.defaults));

  testWidgets('no gate shows the child', (t) async {
    await t.pumpWidget(_app([]));
    await t.pumpAndSettle();
    expect(find.text('HOME'), findsOneWidget);
    expect(find.text('Tôi đã đọc'), findsNothing);
  });

  testWidgets('hard gate hides child; confirm posts once, stays hidden', (
    t,
  ) async {
    final posts = <String>[];
    _set(_gate());
    await t.pumpWidget(_app(posts));
    await t.pumpAndSettle();
    expect(find.text('HOME'), findsNothing);
    // The app stays mounted underneath (state kept), only offstage.
    expect(find.text('HOME', skipOffstage: false), findsOneWidget);
    expect(find.text('Để sau'), findsNothing);
    expect(find.text('Đăng xuất'), findsOneWidget);
    await t.tap(find.text('Tôi đã đọc'));
    await t.pumpAndSettle();
    expect(posts, ['g1']);
    expect(find.text('HOME'), findsOneWidget);
    await t.pumpWidget(const SizedBox());
    await t.pumpWidget(_app(posts));
    await t.pumpAndSettle();
    expect(find.text('HOME'), findsOneWidget);
    expect(posts, ['g1']);
    final p = await SharedPreferences.getInstance();
    expect(p.getBool('gate_done_u1_g1'), isTrue);
  });

  testWidgets('above the Navigator: a screen the app pushes never covers the '
      'gate', (t) async {
    _set(_gate());
    final nav = GlobalKey<NavigatorState>();
    await t.pumpWidget(
      MaterialApp(
        navigatorKey: nav,
        builder: (c, child) => GateHost(
          accountId: () => 'u1',
          ack: (_) async {},
          navigatorKey: nav,
          child: child!,
        ),
        home: const Text('HOME'),
      ),
    );
    await t.pumpAndSettle();
    // The app underneath opens a screen by itself (the must-read notice did).
    nav.currentState!.push(
      MaterialPageRoute(builder: (_) => const Text('PUSHED')),
    );
    await t.pumpAndSettle();
    expect(find.text('PUSHED'), findsNothing);
    expect(find.text('Tôi đã đọc'), findsOneWidget);
    await t.tap(find.text('Tôi đã đọc'));
    await t.pumpAndSettle();
    expect(find.text('PUSHED'), findsOneWidget);
  });

  testWidgets('soft gate: Để sau opens the child', (t) async {
    _set(_gate(mode: 'soft', button: 'Đã rõ'));
    await t.pumpWidget(_app([]));
    await t.pumpAndSettle();
    expect(find.text('Đã rõ'), findsOneWidget);
    await t.tap(find.text('Để sau'));
    await t.pumpAndSettle();
    expect(find.text('HOME'), findsOneWidget);
  });

  testWidgets('failing ack still opens', (t) async {
    final posts = <String>[];
    _set(_gate());
    await t.pumpWidget(_app(posts, failAck: true));
    await t.pumpAndSettle();
    await t.tap(find.text('Tôi đã đọc'));
    await t.pumpAndSettle();
    expect(posts, ['g1']);
    expect(find.text('HOME'), findsOneWidget);
  });

  testWidgets('large text does not overflow', (t) async {
    _set(_gate(mode: 'soft'));
    await t.pumpWidget(_app([], scale: 2.5));
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
    expect(find.text('Tôi đã đọc'), findsOneWidget);
  });
}
