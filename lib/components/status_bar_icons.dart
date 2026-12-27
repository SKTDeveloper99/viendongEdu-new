import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Colours the phone's clock and battery for a page without an AppBar: light
/// [onDark], else dark. The navigation bar stays as the theme sets it.
class StatusBarIcons extends StatelessWidget {
  final bool onDark;
  final Widget child;
  const StatusBarIcons({super.key, required this.onDark, required this.child});

  /// Over a page of the theme's own background.
  StatusBarIcons.onPage(BuildContext context, {super.key, required this.child})
    : onDark = Theme.of(context).brightness == Brightness.dark;

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
    value:
        (Theme.of(context).appBarTheme.systemOverlayStyle ??
                SystemUiOverlayStyle.light)
            .copyWith(
              statusBarIconBrightness: onDark
                  ? Brightness.light
                  : Brightness.dark,
              // iOS: the brightness of what is behind the icons.
              statusBarBrightness: onDark ? Brightness.dark : Brightness.light,
            ),
    child: child,
  );
}
