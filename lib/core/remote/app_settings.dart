import 'package:flutter/foundation.dart';

import '../../features/season/season.dart';

/// What the school can change on every phone without a store build: the
/// server's `GET /app/settings` answer for the signed-in person (CRM
/// `lib/app/settings.js`, file `config/app_settings.json` on the server).
///
/// Every value has a built-in default, so a phone that never reached the
/// server, an older server, or an answer this build does not understand
/// behaves exactly as the build was shipped. Nothing here can lock a person
/// out by failing: an unreadable answer is the defaults.
class AppSettings {
  /// `full` (as built), `calm` (fades only) or `off`.
  final String motion;

  /// `crest` (the school's loader) or `plain` (the platform spinner).
  final String loader;

  /// Feature switches by key; a key the server left out is on.
  final Map<String, bool> features;

  /// The student home's tiles in order (`{id, label, icon, open}`), or null
  /// for the build's own.
  final List<Map<String, dynamic>>? studentTiles;

  /// The one thing this person must do before the app opens (`{id, title,
  /// body, button, mode: hard|soft, kind, until}`), or null.
  final Map<String, dynamic>? gate;

  /// The season (greeting, opening artwork), or null. It may not have started or may be over:
  /// ask [Season.isLive].
  final Season? season;

  const AppSettings({
    this.motion = 'full',
    this.loader = 'crest',
    this.features = const {},
    this.studentTiles,
    this.gate,
    this.season,
  });

  static const defaults = AppSettings();

  /// The settings in force. Replaced by [apply]; never null.
  static AppSettings current = defaults;

  /// Bumps when [current] changes, so open screens can rebuild.
  static final changes = ValueNotifier<int>(0);

  bool feature(String key, {bool fallback = true}) => features[key] ?? fallback;

  /// Reads the server's answer; anything odd keeps its default.
  factory AppSettings.parse(Object? raw) {
    if (raw is! Map) return defaults;
    String pick(Object? v, Set<String> ok, String d) =>
        v is String && ok.contains(v) ? v : d;
    final f = raw['features'];
    final tiles = (raw['student_home'] is Map)
        ? (raw['student_home'] as Map)['tiles']
        : null;
    final g = raw['gate'];
    return AppSettings(
      motion: pick(raw['motion'], const {'full', 'calm', 'off'}, 'full'),
      loader: pick(raw['loader'], const {'crest', 'plain'}, 'crest'),
      features: f is Map
          ? {
              for (final e in f.entries)
                if (e.value is bool) '${e.key}': e.value as bool,
            }
          : const {},
      studentTiles: tiles is List && tiles.isNotEmpty
          ? [
              for (final t in tiles)
                if (t is Map) t.cast<String, dynamic>(),
            ]
          : null,
      gate: g is Map && '${g['id'] ?? ''}'.isNotEmpty
          ? g.cast<String, dynamic>()
          : null,
      season: Season.parse(raw['season']),
    );
  }

  static void apply(AppSettings next) {
    current = next;
    changes.value++;
  }
}
