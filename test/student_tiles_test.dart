import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:viendongedu2_flutter/components/menu_item.dart';
import 'package:viendongedu2_flutter/core/lantern_gate.dart';
import 'package:viendongedu2_flutter/core/remote/app_settings.dart';
import 'package:viendongedu2_flutter/features/student_home/student_tiles.dart';
import 'package:viendongedu2_flutter/features/student_home/widgets/menu_grid.dart';
import 'package:viendongedu2_flutter/models/mock_data.dart';
import 'package:viendongedu2_flutter/services/app_session.dart';

Map<String, dynamic> tile(
  String id,
  String label,
  String open, [
  String? icon,
]) => {'id': id, 'label': label, 'open': open, 'icon': icon ?? 'help'};

List<String> labels(WidgetTester t) => t
    .widgetList<MenuItemWidget>(find.byType(MenuItemWidget))
    .map((w) => w.label)
    .toList();

Future<void> pump(
  WidgetTester t,
  GlobalKey<NavigatorState> nav,
  List<String> visited,
) => t.pumpWidget(
  MaterialApp(
    navigatorKey: nav,
    home: const Scaffold(body: MenuGrid()),
    onGenerateRoute: (s) {
      visited.add(s.name!);
      return MaterialPageRoute<void>(
        builder: (_) => const Scaffold(body: Text('Trang thử nghiệm')),
      );
    },
  ),
);

void main() {
  final builtIn = MockData.menuItems.map((m) => m['label']).toList();
  tearDown(() {
    AppSettings.apply(AppSettings.defaults);
    AppSession.instance
      ..mssv = null
      ..dataOpen = null;
  });

  test('null tiles give the built-in tiles', () {
    expect(parseStudentTiles(null), isNull);
    expect(
      resolveStudentTiles(AppSettings.defaults).map((t) => t.label),
      builtIn,
    );
  });

  test(
    'unknown route, bad open, long label are dropped; all dropped = built-in',
    () {
      final parsed = parseStudentTiles([
        tile('a', 'Lạ', 'route:infinite'),
        tile('b', 'Lạ', 'web:/x'),
        tile('c', 'x' * 25, 'route:grades'),
        tile('d', 'Điểm', 'route:grades', 'khong_co'),
      ]);
      expect(parsed!.map((t) => t.route), ['/grades']);
      expect(parsed.single.icon, isNull);
      final none = AppSettings(
        studentTiles: [tile('a', 'Lạ', 'route:infinite')],
      );
      expect(resolveStudentTiles(none).map((t) => t.label), builtIn);
    },
  );

  testWidgets('server reorders, renames and hides', (t) async {
    AppSettings.apply(
      AppSettings(
        studentTiles: [
          tile('hp', 'Tiền học', 'route:tuition', 'payments'),
          tile('ds', 'Điểm số', 'route:grades'),
        ],
      ),
    );
    await pump(t, GlobalKey<NavigatorState>(), []);
    expect(labels(t), ['Tiền học', 'Điểm số']);
    // Rebuilds on AppSettings.changes.
    AppSettings.apply(
      AppSettings(studentTiles: [tile('ds', 'Điểm', 'route:grades')]),
    );
    await t.pump();
    expect(labels(t), ['Điểm']);
  });

  testWidgets('a closed data route stays closed for server tiles', (t) async {
    AppSession.instance
      ..mssv = '26TEST'
      ..dataOpen = false;
    AppSettings.apply(
      AppSettings(
        studentTiles: [
          tile('hp', 'Tiền học', 'route:tuition'),
          tile('bt', 'Tin', 'route:student_board'),
        ],
      ),
    );
    final visited = <String>[];
    await pump(t, GlobalKey<NavigatorState>(), visited);
    final w = t
        .widgetList<MenuItemWidget>(find.byType(MenuItemWidget))
        .toList();
    w[0].onTap();
    await t.pumpAndSettle();
    expect(visited, isEmpty);
    expect(find.text(noDataText), findsOneWidget);
    w[1].onTap();
    await t.pumpAndSettle();
    expect(visited, ['/student_board']);
  });

  testWidgets('feature key student.<id> hides one built-in tile', (t) async {
    AppSettings.apply(const AppSettings(features: {'student.lephi': false}));
    await pump(t, GlobalKey<NavigatorState>(), []);
    expect(labels(t), builtIn.where((l) => l != 'Lệ phí').toList());
  });
}
