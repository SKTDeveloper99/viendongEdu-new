// The in-app photo viewer: counter, swipe, lazy loading, retry.
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:viendongedu2_flutter/features/common/photo_viewer.dart';
import 'package:viendongedu2_flutter/theme/vd_theme.dart';

Widget _app(List<ViewerPhoto> photos) => MaterialApp(
  theme: VdTheme.light(),
  home: PhotoViewer(photos: photos),
);

ViewerPhoto _photo(String name, Future<File> Function() load) =>
    ViewerPhoto(name: name, type: 'image/jpeg', load: load);

void main() {
  testWidgets('counter follows the swipe and photos load lazily', (t) async {
    final loaded = <String>[];
    final photos = [
      for (final n in ['a.jpg', 'b.jpg', 'c.jpg'])
        _photo(n, () async {
          loaded.add(n);
          return File('/nonexistent/$n');
        }),
    ];
    await t.pumpWidget(_app(photos));
    await t.pump();
    expect(find.text('1/3'), findsOneWidget);
    expect(find.text('a.jpg'), findsOneWidget);
    expect(loaded, isNot(contains('c.jpg')));
    await t.drag(find.byType(PageView), const Offset(-800, 0));
    await t.pumpAndSettle();
    expect(find.text('2/3'), findsOneWidget);
    expect(find.text('b.jpg'), findsOneWidget);
    expect(find.byTooltip('Mở bằng ứng dụng khác'), findsOneWidget);
  });

  testWidgets('a failing page shows a sentence and Thử lại', (t) async {
    var tries = 0;
    await t.pumpWidget(
      _app([
        _photo('x.jpg', () async {
          tries++;
          throw Exception('offline');
        }),
      ]),
    );
    await t.pumpAndSettle();
    expect(find.text('Không tải được ảnh này.'), findsOneWidget);
    await t.tap(find.text('Thử lại'));
    await t.pumpAndSettle();
    expect(tries, 2);
  });

  testWidgets('a photo the phone cannot decode offers the other app', (
    t,
  ) async {
    final dir = Directory.systemTemp.createTempSync('pv');
    addTearDown(() => dir.deleteSync(recursive: true));
    final f = File('${dir.path}/bad.heic')..writeAsBytesSync([1, 2, 3]);
    await t.pumpWidget(_app([_photo('bad.heic', () async => f)]));
    for (var i = 0; i < 10; i++) {
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await t.pump();
    }
    expect(
      find.text('Máy không hiển thị được ảnh này trong ứng dụng.'),
      findsOneWidget,
    );
  });

  testWidgets('one photo has no counter', (t) async {
    await t.pumpWidget(
      _app([_photo('only.jpg', () async => File('/nonexistent/o'))]),
    );
    await t.pump();
    expect(find.byKey(const ValueKey('photo-counter')), findsNothing);
    expect(find.text('only.jpg'), findsOneWidget);
  });
}
