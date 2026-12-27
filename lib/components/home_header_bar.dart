import 'rolling_count.dart';
import 'package:flutter/material.dart';

import '../core/greeting.dart';
import '../core/remote/app_settings.dart';
import '../features/season/season_scene_host.dart';
import '../theme/vd_tokens.dart';
import 'greeting_doodle.dart';
import 'status_bar_icons.dart';
import 'vd_pressable.dart';

/// Compact home header on the header gradient: greeting by device time, name,
/// identity chips (MSSV / teacher code / Cơ hữu) and the bell with its badge.
/// A faint chalk [GreetingDoodle] sits behind the text, left of the bell.
class HomeHeaderBar extends StatelessWidget {
  final DateTime now;
  final String name;
  final List<String> chips;
  final int unreadCount;
  final VoidCallback onBell;

  /// Round buttons placed before the bell (Overlord home: Tin nhắn for a
  /// teacher, the account initials when the home has no bottom bar).
  final List<Widget> actions;

  /// One plain status line under the chips (Overlord home).
  final String? status;
  const HomeHeaderBar({
    super.key,
    required this.now,
    required this.name,
    required this.chips,
    required this.unreadCount,
    required this.onBell,
    this.actions = const [],
    this.status,
  });

  // The doodle beside the greeting only when the name fits beside it (a
  // shorter limit with one more round button; never with two). The name wins.
  bool _doodleFits(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 400;
    final n = name.characters.length;
    if (actions.isEmpty) return n <= (wide ? 24 : 20);
    return actions.length == 1 && wide && n <= 18;
  }

  @override
  Widget build(BuildContext context) {
    final t = context.vd;
    final top = MediaQuery.paddingOf(context).top;
    // Every home has this header, so the season's opening starts here.
    // The clock and battery sit on the dark header in both themes.
    return StatusBarIcons(
      onDark: true,
      child: SeasonSceneHost(child: _bar(context, t, top)),
    );
  }

  Widget _bar(BuildContext context, VdTokens t, double top) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(20, (top < 24 ? 24 : top) + 8, 16, 16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [t.headerTop, t.headerBottom],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(24)),
      ),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          // With two or more extra round buttons the doodle would squeeze the
          // name; the name wins.
          if (_doodleFits(context))
            Positioned(
              // Clear of the bell and of any extra round buttons beside it.
              right: 52 + 54.0 * actions.length,
              top: -6,
              child: GreetingDoodle(
                now: now,
                color: t.onHeader.withValues(alpha: 0.55),
              ),
            ),
          _content(t, _doodleFits(context)),
        ],
      ),
    );
  }

  Widget _content(VdTokens t, bool fits) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _greeting(t, fits),
            const SizedBox(height: 2),
            // A long name ellipsizes before reaching the doodle.
            Padding(
              padding: EdgeInsets.only(right: fits ? 64 : 0),
              child: Text(
                name,
                // A long name wraps instead of being cut with "…".
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: t.onHeader,
                ),
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [for (final c in chips) _chip(t, c)],
            ),
            if (status != null && status!.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                status!,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 13,
                  color: t.onHeader.withValues(alpha: 0.9),
                ),
              ),
            ],
          ],
        ),
      ),
      const SizedBox(width: 8),
      for (final a in actions) ...[a, const SizedBox(width: 6)],
      _bell(t),
    ],
  );

  /// The season's greeting while it runs, else the time of day.
  Widget _greeting(VdTokens t, bool fits) => ValueListenableBuilder<int>(
    valueListenable: AppSettings.changes,
    builder: (_, _, _) {
      final season = AppSettings.current.season;
      final own = season != null && season.isLive(now) ? season.greeting : null;
      final text = Text(
        own ?? greetingFor(now),
        maxLines: own == null ? null : 1,
        overflow: own == null ? null : TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 13,
          color: t.onHeader.withValues(alpha: 0.85),
        ),
      );
      // A long greeting ellipsizes before reaching the doodle.
      return own == null
          ? text
          : Padding(
              padding: EdgeInsets.only(right: fits ? 64 : 0),
              child: text,
            );
    },
  );

  Widget _chip(VdTokens t, String text) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
    decoration: BoxDecoration(
      color: t.onHeader.withValues(alpha: 0.2),
      borderRadius: BorderRadius.circular(20),
    ),
    child: Text(
      text,
      style: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w600,
        color: t.onHeader,
      ),
    ),
  );

  Widget _bell(VdTokens t) => VdPressable(
    child: Semantics(
      button: true,
      label: unreadCount > 0 ? 'Thông báo, $unreadCount chưa đọc' : 'Thông báo',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onBell,
          customBorder: const CircleBorder(),
          child: SizedBox(
            width: 48,
            height: 48,
            child: Stack(
              alignment: Alignment.center,
              clipBehavior: Clip.none,
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: t.onHeader.withValues(alpha: 0.2),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.notifications_outlined,
                    color: t.onHeader,
                    size: 24,
                  ),
                ),
                if (unreadCount > 0)
                  Positioned(
                    top: 0,
                    right: 0,
                    child: Container(
                      padding: const EdgeInsets.all(3),
                      constraints: const BoxConstraints(
                        minWidth: 18,
                        minHeight: 18,
                      ),
                      decoration: BoxDecoration(
                        color: t.danger,
                        shape: BoxShape.circle,
                      ),
                      child: ExcludeSemantics(
                        child: RollingCount(
                          unreadCount > 99 ? '99+' : '$unreadCount',
                          style: TextStyle(
                            color: t.onHeader,
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
