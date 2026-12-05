/// The student home's menu as the server sends it
/// (`AppSettings.current.studentTiles`: `{id, label, icon, open}`). Pure
/// parsing, no widgets. The server may reorder, rename and hide tiles; it can
/// never add a route this build does not have. Unknown entries are dropped;
/// when nothing usable is left the built-in tiles show as before.
library;

import '../../core/remote/app_settings.dart';
import '../../models/mock_data.dart';

class StudentTile {
  /// Route name without the leading slash, e.g. `schedule` for `/schedule`
  /// (built-in tiles) or the server's own id (server tiles).
  final String id;
  final String label;

  /// An icon name from [studentTileIcons], or null for the route's own icon.
  final String? icon;
  final String route;
  const StudentTile({
    required this.id,
    required this.label,
    required this.icon,
    required this.route,
  });
}

/// Icon names the server may send (see `mapStringToIcon` in menu_grid.dart).
const studentTileIcons = {
  'calendar_today',
  'assignment',
  'account_balance',
  'add_circle',
  'bar_chart',
  'fact_check',
  'people',
  'payments',
  'receipt_long',
  'campaign',
  'help',
  'games',
};

const maxStudentTiles = 16;
const maxStudentTileLabel = 24;

String _routeName(String route) =>
    route.startsWith('/') ? route.substring(1) : route;

/// The tiles this build has, in its own order.
List<StudentTile> builtInStudentTiles() => [
  for (final m in MockData.menuItems)
    StudentTile(
      id: _routeName(m['route']!),
      label: m['label']!,
      icon: m['icon'],
      route: m['route']!,
    ),
];

/// Route names the server may open with `route:<name>`.
Set<String> studentTileRoutes() => {
  for (final m in MockData.menuItems) _routeName(m['route']!),
};

/// Server tiles this build can show, or null when none are usable.
List<StudentTile>? parseStudentTiles(List<Map<String, dynamic>>? raw) {
  if (raw == null) return null;
  final routes = studentTileRoutes();
  final out = <StudentTile>[];
  final seen = <String>{};
  for (final t in raw) {
    final open = t['open'];
    if (open is! String || !open.startsWith('route:')) continue;
    final name = open.substring(6);
    if (!routes.contains(name) || seen.contains(name)) continue;
    final label = t['label'];
    final text = label is String ? label.trim() : '';
    if (text.isEmpty ||
        text.length > maxStudentTileLabel ||
        RegExp(r'[\u0000-\u001f\u007f]').hasMatch(text)) {
      continue;
    }
    final id = t['id'];
    final icon = t['icon'];
    seen.add(name);
    out.add(
      StudentTile(
        id: id is String && RegExp(r'^[a-z_]{1,24}$').hasMatch(id) ? id : name,
        label: text,
        icon: icon is String && studentTileIcons.contains(icon) ? icon : null,
        route: '/$name',
      ),
    );
    if (out.length >= maxStudentTiles) break;
  }
  return out.isEmpty ? null : out;
}

/// What the grid shows: the server's tiles (or the built-in ones), minus any
/// tile whose `student.<id>` or `student.<route name>` switch is off.
List<StudentTile> resolveStudentTiles(AppSettings settings) {
  final tiles =
      parseStudentTiles(settings.studentTiles) ?? builtInStudentTiles();
  return [
    for (final t in tiles)
      if (settings.feature('student.${t.id}') &&
          settings.feature('student.${_routeName(t.route)}'))
        t,
  ];
}
