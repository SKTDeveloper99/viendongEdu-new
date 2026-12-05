import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:viendongedu2_flutter/components/vd_loader.dart';
import 'package:viendongedu2_flutter/core/remote/app_settings.dart';
import 'package:viendongedu2_flutter/theme/vd_theme.dart';

Widget _host(Widget child, {ThemeData? theme, bool reduced = false}) {
  return MaterialApp(
    theme: theme ?? VdTheme.light(),
    builder: (context, c) => MediaQuery(
      data: MediaQuery.of(context).copyWith(disableAnimations: reduced),
      child: c!,
    ),
    home: Scaffold(body: Center(child: child)),
  );
}

void main() {
  tearDown(() {
    AppSettings.current = AppSettings.defaults;
    VdLoader.animate = false;
  });

  testWidgets('renders at three sizes in both themes without overflow', (
    tester,
  ) async {
    for (final theme in [VdTheme.light(), VdTheme.dark()]) {
      for (final s in [24.0, 44.0, 72.0]) {
        await tester.pumpWidget(
          _host(
            VdLoader(size: s, label: 'Chờ chút'),
            theme: theme,
          ),
        );
        expect(tester.takeException(), isNull);
        expect(find.byType(Image), findsOneWidget);
        expect(find.text('Chờ chút'), findsOneWidget);
      }
      await tester.pumpWidget(_host(const VdLoader.small(), theme: theme));
      expect(tester.takeException(), isNull);
      expect(find.byType(Image), findsNothing);
    }
  });

  testWidgets('has the Đang tải semantics label', (tester) async {
    final h = tester.ensureSemantics();
    await tester.pumpWidget(_host(const VdLoader()));
    expect(find.bySemanticsLabel('Đang tải'), findsOneWidget);
    h.dispose();
  });

  testWidgets('plain mode shows the platform spinner', (tester) async {
    AppSettings.current = const AppSettings(loader: 'plain');
    await tester.pumpWidget(_host(const VdLoader(size: 44)));
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.byType(Image), findsNothing);
  });

  testWidgets('pumpAndSettle completes by default in tests', (tester) async {
    expect(VdLoader.animate, isFalse);
    await tester.pumpWidget(_host(const VdLoader()));
    await tester.pumpAndSettle();
    expect(find.byType(Image), findsOneWidget);
  });

  testWidgets('reduced motion and motion off run no ticker', (tester) async {
    VdLoader.animate = true;
    await tester.pumpWidget(_host(const VdLoader(), reduced: true));
    await tester.pumpAndSettle();
    AppSettings.current = const AppSettings(motion: 'off');
    await tester.pumpWidget(_host(const VdLoader()));
    await tester.pumpAndSettle();
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('animates when enabled and disposes its controller', (
    tester,
  ) async {
    VdLoader.animate = true;
    await tester.pumpWidget(_host(const VdLoader()));
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.hasRunningAnimations, isTrue);
    await tester.pumpWidget(_host(const SizedBox()));
    // Settles only when the repeating controller is gone.
    await tester.pumpAndSettle();
  });
}
