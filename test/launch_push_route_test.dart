// A push tapped while the app was killed: the splash replaces itself with
// home, then waits up to 2 s for getInitialMessage. The splash is gone long
// before a slow answer, so the route must be opened on the navigator, not
// behind a `mounted` check of the splash (lane 106, item 8).
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:viendongedu2_flutter/models/crm_identity.dart';
import 'package:viendongedu2_flutter/screens/splash_screen.dart';
import 'package:viendongedu2_flutter/services/app_session.dart';

class _FakeSplash extends StatefulWidget {
  const _FakeSplash(this.ready, this.seen);
  final Future<void> ready;
  final void Function(bool splashMounted, NavigatorState nav) seen;
  @override
  State<_FakeSplash> createState() => _FakeSplashState();
}

class _FakeSplashState extends State<_FakeSplash> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final nav = Navigator.of(context);
      nav.pushReplacementNamed('/home');
      await widget.ready;
      widget.seen(mounted, nav);
    });
  }

  @override
  Widget build(BuildContext context) => const Text('splash');
}

void main() {
  setUp(() {
    AppSession.instance
      ..emsToken = 'tok'
      ..role = CrmRole.teacher;
  });
  tearDown(() {
    AppSession.instance
      ..emsToken = null
      ..role = null;
  });

  testWidgets('a slow initial message still opens its screen', (t) async {
    final ready = Completer<void>();
    var splashMounted = true;
    NavigatorState? nav;
    await t.pumpWidget(
      MaterialApp(
        home: _FakeSplash(ready.future, (m, n) {
          splashMounted = m;
          nav = n;
        }),
        routes: {
          '/home': (_) => const Text('home'),
          '/bell': (_) => const Text('bell'),
        },
      ),
    );
    await t.pumpAndSettle();
    // getInitialMessage answers after the home transition is over.
    await t.pump(const Duration(milliseconds: 900));
    ready.complete();
    await t.pump();
    // The old code returned here: the splash is no longer mounted.
    expect(splashMounted, isFalse);
    // The new path opens the route on the navigator.
    await openLaunchPush(nav!, Future.value(), () => '/bell');
    await t.pumpAndSettle();
    expect(find.text('bell'), findsOneWidget);
  });

  testWidgets('signed out meanwhile: the pushed screen is not opened', (
    t,
  ) async {
    final key = GlobalKey<NavigatorState>();
    await t.pumpWidget(
      MaterialApp(
        navigatorKey: key,
        home: const Text('home'),
        routes: {'/bell': (_) => const Text('bell')},
      ),
    );
    AppSession.instance.emsToken = null;
    var consumed = false;
    await openLaunchPush(key.currentState!, Future.value(), () {
      consumed = true;
      return '/bell';
    });
    await t.pumpAndSettle();
    expect(consumed, isFalse);
    expect(find.text('bell'), findsNothing);
  });
}
