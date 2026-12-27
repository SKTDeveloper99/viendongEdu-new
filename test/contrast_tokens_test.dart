// WCAG AA contrast of the colour tokens as the app really pairs them, in both
// themes: 4.5:1 for text, 3:1 for icon-only tokens. Plus a source guard so no
// TextStyle goes back to the icon greys and oranges.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:viendongedu2_flutter/theme/vd_theme.dart';
import 'package:viendongedu2_flutter/theme/vd_tokens.dart';

double _ratio(Color a, Color b) {
  final x = a.computeLuminance(), y = b.computeLuminance();
  return (x > y ? x + 0.05 : y + 0.05) / (x > y ? y + 0.05 : x + 0.05);
}

/// [alpha] of [top] painted over opaque [under].
Color _over(Color top, Color under, [double? alpha]) =>
    Color.alphaBlend(top.withValues(alpha: alpha ?? top.a), under);

List<String> _failures(VdTokens t, ThemeData theme) {
  final bad = <String>[];
  void need(String name, Color fg, Color bg, [double min = 4.5]) {
    final r = _ratio(fg, bg);
    if (r < min) bad.add('$name ${r.toStringAsFixed(2)} < $min');
  }

  final grounds = {'bg': t.bg, 'surface': t.surface, 'surfaceAlt': t.surfaceAlt};
  final inks = {
    'ink': t.ink,
    'inkMuted': t.inkMuted,
    'primary': t.primary,
    'success': t.success,
    'warning': t.warning,
    'danger': t.danger,
    'info': t.info,
    'evening': t.evening,
  };
  for (final g in grounds.entries) {
    for (final i in inks.entries) {
      need('${i.key} on ${g.key}', i.value, g.value);
    }
    need('inkFaint icon on ${g.key}', t.inkFaint, g.value, 3);
  }
  // Status chips: the colour as text on a 12% tint of itself.
  for (final name in ['success', 'warning', 'danger', 'info', 'evening']) {
    final c = inks[name]!;
    for (final g in ['bg', 'surface']) {
      need('$name chip on $g', c, _over(c, grounds[g]!, 0.12));
    }
  }
  need('success on successSoft', t.success, t.successSoft);
  need('warning on warningSoft', t.warning, t.warningSoft);
  need('danger on dangerSoft', t.danger, t.dangerSoft);
  need('info on infoSoft', t.info, t.infoSoft);
  for (final c in [t.ink, t.inkMuted, t.primary]) {
    need('text on accentSoft', c, t.accentSoft);
  }
  for (final f in [t.primary, t.success, t.warning, t.danger, t.info]) {
    need('onPrimary on fill $f', t.onPrimary, f);
  }
  // Header gradient and the badges drawn on it.
  for (final (name, g) in [('primary', t.primary), ('glow', t.primaryGlow)]) {
    need('onPrimary on $name', t.onPrimary, g);
    need('onPrimary on veil over $name', t.onPrimary, _over(t.primaryVeil, g));
  }
  for (final h in [t.headerTop, t.headerBottom]) {
    need('onHeader', t.onHeader, h);
    need('dimmed onHeader', _over(t.onHeader, h, 0.85), h);
  }
  // Theme defaults.
  final snack = theme.snackBarTheme;
  need('snack text', snack.contentTextStyle!.color!, snack.backgroundColor!);
  need('snack action', snack.actionTextColor!, snack.backgroundColor!);
  need('input hint', theme.inputDecorationTheme.hintStyle!.color!, t.surface);
  need('hintColor', theme.hintColor, t.surface);
  final s = theme.colorScheme;
  need('onSecondary', s.onSecondary, s.secondary);
  need('onTertiary', s.onTertiary, s.tertiary);
  need('onTertiaryContainer', s.onTertiaryContainer, s.tertiaryContainer);
  for (final name in ['red', 'blue', 'green', 'orange', 'purple', 'pink']) {
    need('announcement $name', t.announcementColor(name)!, t.surface);
  }
  return bad;
}

/// Work files another change owns; counts may only shrink.
const _guardAllowlist = <String, int>{};

int _weakTextStyles(String src) {
  var found = 0;
  for (final m in RegExp(r'\bTextStyle\(').allMatches(src)) {
    var depth = 1, i = m.end;
    while (depth > 0 && i < src.length) {
      if (src[i] == '(') depth++;
      if (src[i] == ')') depth--;
      i++;
    }
    final style = src.substring(m.start, i);
    if (RegExp(r'\.(inkFaint|accent)\b').hasMatch(style)) found++;
  }
  return found;
}

void main() {
  test('light tokens meet AA', () {
    expect(_failures(VdTokens.light, VdTheme.light()), isEmpty);
  });

  test('dark tokens meet AA', () {
    expect(_failures(VdTokens.dark, VdTheme.dark()), isEmpty);
  });

  test('no TextStyle uses inkFaint or accent as its colour', () {
    final problems = <String>[];
    for (final f in Directory('lib').listSync(recursive: true)) {
      if (f is! File || !f.path.endsWith('.dart')) continue;
      final path = f.path.replaceAll('\\', '/');
      final n = _weakTextStyles(f.readAsStringSync());
      if (n > (_guardAllowlist[path] ?? 0)) {
        problems.add('$path: use inkMuted or primary for text ($n)');
      }
    }
    expect(problems, isEmpty, reason: problems.join('\n'));
  });
}
