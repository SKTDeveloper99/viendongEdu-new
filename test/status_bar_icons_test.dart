// The clock and battery stay readable where a page has no AppBar.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:viendongedu2_flutter/components/status_bar_icons.dart';
import 'package:viendongedu2_flutter/theme/vd_theme.dart';

void main() {
  for (final dark in [false, true]) {
    testWidgets('page and header icons (dark: $dark)', (t) async {
      final theme = dark ? VdTheme.dark() : VdTheme.light();
      Future<SystemUiOverlayStyle> style(WidgetBuilder b) async {
        await t.pumpWidget(
          MaterialApp(
            theme: theme,
            home: Builder(builder: b),
          ),
        );
        await t.pumpAndSettle();
        return t
            .widget<AnnotatedRegion<SystemUiOverlayStyle>>(
              find.byType(AnnotatedRegion<SystemUiOverlayStyle>),
            )
            .value;
      }

      final page = await style(
        (c) => StatusBarIcons.onPage(c, child: const SizedBox.expand()),
      );
      expect(
        page.statusBarIconBrightness,
        dark ? Brightness.light : Brightness.dark,
      );
      final header = await style(
        (_) => const StatusBarIcons(onDark: true, child: SizedBox.expand()),
      );
      expect(header.statusBarIconBrightness, Brightness.light);
      expect(
        header.systemNavigationBarColor,
        theme.appBarTheme.systemOverlayStyle!.systemNavigationBarColor,
      );
    });
  }
}
