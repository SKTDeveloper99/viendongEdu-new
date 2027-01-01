import 'package:flutter/material.dart';

import '../../components/rolling_count.dart';
import '../../components/vd_pressable.dart';
import '../../theme/vd_tokens.dart';
import '../work/work_api.dart';

part 'home_widgets_parts_1.dart';

/// The home tiles' comfortable height (three across / two across).
const double homeTileHeight = 112;
const double homeTileHeightWide = 96;
const double homeTileHeightTall = 136; // tallest, on a tall phone with room

/// One place the home offers: icon, one word, a badge only for what waits.
class HomeTileSpec {
  final IconData icon;
  final String label;
  final int badge;
  final VoidCallback onTap;

  /// 2 for a name too long for one line of a tile.
  final int labelLines;
  const HomeTileSpec(
    this.icon,
    this.label, {
    this.badge = 0,
    required this.onTap,
    this.labelLines = 1,
  });
}

/// The tile grid. Rule: 5 or 6 places go three across (a fifth and sixth sit
/// centred under the first row, same width); 4 or fewer go two across. So a
/// short set reads as intended, never as a hole.
class HomeTileGrid extends StatelessWidget {
  final List<HomeTileSpec> tiles;

  /// Tallest a tile may be (default: the comfortable height).
  final double? maxTileHeight;
  const HomeTileGrid({super.key, required this.tiles, this.maxTileHeight});

  @override
  Widget build(BuildContext context) {
    final cols = tiles.length >= 5 ? 3 : 2;
    final rows = (tiles.length / cols).ceil();
    return LayoutBuilder(
      builder: (context, c) {
        const gap = 12.0;
        final w = (c.maxWidth - gap * (cols - 1)) / cols;
        // Owner 2026-11-17: tiles keep one comfortable height and never
        // stretch on an empty home; they shrink only when a small phone has
        // less room than that.
        final comfortable =
            maxTileHeight ?? (cols == 3 ? homeTileHeight : homeTileHeightWide);
        final h = c.maxHeight.isFinite
            ? ((c.maxHeight - gap * (rows - 1)) / rows).clamp(64.0, comfortable)
            : comfortable;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          alignment: WrapAlignment.center,
          children: [
            for (final t in tiles)
              SizedBox(
                width: w,
                height: h,
                child: HomeTile(
                  spec: t,
                  wide: cols == 2,
                  compact: h < 92,
                  scale: (h / 112).clamp(0.8, 1.6),
                ),
              ),
          ],
        );
      },
    );
  }
}

class HomeTile extends StatelessWidget {
  final HomeTileSpec spec;
  final bool wide;
  final bool compact;
  final double scale;
  const HomeTile({
    super.key,
    required this.spec,
    this.wide = false,
    this.compact = false,
    this.scale = 1,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.vd;
    final d = (compact ? 36.0 : 44.0) * (scale > 1 ? scale : 1);
    final icon = Container(
      width: d,
      height: d,
      decoration: BoxDecoration(color: t.accentSoft, shape: BoxShape.circle),
      child: Icon(
        spec.icon,
        color: t.primary,
        size: (compact ? 20.0 : 24.0) * (scale > 1 ? scale : 1),
      ),
    );
    final label = Text(
      spec.label,
      maxLines: spec.labelLines,
      overflow: TextOverflow.ellipsis,
      textAlign: TextAlign.center,
      style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: t.ink),
    );
    return VdPressable(
      child: Semantics(
        button: true,
        label: spec.badge > 0
            ? '${spec.label}, ${spec.badge} đang chờ'
            : spec.label,
        child: Material(
          color: t.surface,
          borderRadius: BorderRadius.circular(18),
          child: InkWell(
            borderRadius: BorderRadius.circular(18),
            onTap: spec.onTap,
            child: Ink(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: t.hairline),
              ),
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned.fill(
                    child: wide
                        ? Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              icon,
                              const SizedBox(width: 12),
                              Flexible(child: label),
                            ],
                          )
                        // Large phone text (×1.3, ×1.5) made icon + label
                        // taller than the fixed tile and painted past it.
                        // The tile keeps its height (owner 2026-11-17); the
                        // content shrinks to fit instead. At the default
                        // size nothing changes: the label still ellipsizes
                        // at the tile's width.
                        : LayoutBuilder(
                            builder: (context, box) => Center(
                              child: FittedBox(
                                fit: BoxFit.scaleDown,
                                child: SizedBox(
                                  width: box.maxWidth,
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 4,
                                    ),
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        icon,
                                        const SizedBox(height: 10),
                                        label,
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                  ),
                  if (spec.badge > 0)
                    Positioned(
                      top: 8,
                      right: 8,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2,
                        ),
                        constraints: const BoxConstraints(minWidth: 22),
                        decoration: BoxDecoration(
                          color: t.primary,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: RollingCount(
                          spec.badge > 99 ? '99+' : '${spec.badge}',
                          style: TextStyle(
                            color: t.onPrimary,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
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
}

/// A round header button (Tin nhắn, account initials) matching the bell.
class HeaderRoundButton extends StatelessWidget {
  final IconData? icon;
  final String? initials;
  final int badge;
  final String label;
  final VoidCallback onTap;
  const HeaderRoundButton({
    super.key,
    this.icon,
    this.initials,
    this.badge = 0,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.vd;
    return VdPressable(
      child: Semantics(
        button: true,
        label: badge > 0 ? '$label, $badge chưa đọc' : label,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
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
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: t.onHeader.withValues(alpha: 0.2),
                      shape: BoxShape.circle,
                    ),
                    child: icon != null
                        ? Icon(icon, color: t.onHeader, size: 22)
                        : Text(
                            initials ?? '',
                            style: TextStyle(
                              color: t.onHeader,
                              fontWeight: FontWeight.w700,
                              fontSize: 15,
                            ),
                          ),
                  ),
                  if (badge > 0)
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
                            badge > 99 ? '99+' : '$badge',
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
}

/// A row on a hub screen (Lịch, Lớp, Văn phòng, Thêm).
class HubRow extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback onTap;
  const HubRow({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final t = context.vd;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: VdPressable(
        child: Material(
          color: t.surface,
          borderRadius: BorderRadius.circular(14),
          child: ListTile(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: BorderSide(color: t.hairline),
            ),
            leading: CircleAvatar(
              backgroundColor: t.accentSoft,
              child: Icon(icon, color: t.primary),
            ),
            title: Text(
              title,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            subtitle: subtitle == null ? null : Text(subtitle!),
            trailing: const Icon(Icons.chevron_right),
            onTap: onTap,
          ),
        ),
      ),
    );
  }
}

String initialsOf(String name) {
  final parts = name
      .trim()
      .split(RegExp(r'\s+'))
      .where((p) => p.isNotEmpty)
      .toList();
  if (parts.isEmpty) return '?';
  if (parts.length == 1) return parts.first.characters.first.toUpperCase();
  return (parts[parts.length - 2].characters.first +
          parts.last.characters.first)
      .toUpperCase();
}

/// Placeholder while today's classes load (static; no shimmer).
class FocusSkeleton extends StatelessWidget {
  const FocusSkeleton({super.key});

  @override
  Widget build(BuildContext context) => Container(
    height: 96,
    margin: const EdgeInsets.fromLTRB(16, 14, 16, 0),
    decoration: BoxDecoration(
      color: context.vd.surfaceAlt,
      borderRadius: BorderRadius.circular(18),
    ),
  );
}
