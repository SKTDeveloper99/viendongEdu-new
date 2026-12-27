import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:viendongedu2_flutter/components/home_header_bar.dart';
import 'package:viendongedu2_flutter/core/remote/app_settings.dart';
import 'package:viendongedu2_flutter/features/gate/gate_host.dart';
import 'package:viendongedu2_flutter/features/season/season.dart';
import 'package:viendongedu2_flutter/features/season/season_html.dart';
import 'package:viendongedu2_flutter/features/season/season_scene_host.dart';
import 'package:viendongedu2_flutter/features/season/season_scene_store.dart';
import 'package:viendongedu2_flutter/features/season/season_strip.dart';
import 'package:viendongedu2_flutter/features/student_home/student_home_screen.dart';
import 'package:viendongedu2_flutter/features/work_home/work_home_screen.dart';
import 'package:viendongedu2_flutter/features/season/season_webview_surface.dart';
import 'package:viendongedu2_flutter/models/crm_identity.dart';
import 'package:viendongedu2_flutter/services/app_session.dart';
import 'package:viendongedu2_flutter/services/crm_api_service.dart';
import 'package:viendongedu2_flutter/theme/vd_theme.dart';

const _art =
    '<!DOCTYPE html><html lang="vi"><head></head><body>x</body></html>';

String _sha(String s) => sha256.convert(utf8.encode(s)).toString();

Map<String, dynamic> _raw([Map<String, dynamic> over = const {}]) => {
  'id': 'ny-2027',
  'greeting': 'Chúc mừng năm mới,',
  'show': 'once',
  'from': '2027-01-01T00:00:00',
  'until': '2027-01-08T00:00:00',
  'scene': {'sha256': _sha(_art), 'size': _art.length},
  ...over,
};

final _now = DateTime(2027, 1, 2, 9);
var _clock = _now;
late Directory _dir;
late int _fetches;
late int _built;
SeasonSurfaceArgs? _args;

void _apply([Map<String, dynamic> over = const {}]) =>
    AppSettings.apply(AppSettings(season: Season.parse(_raw(over))));

void _serve(Future<http.Response> Function(http.Request) handler) =>
    CrmApiService.client = MockClient((r) {
      _fetches++;
      return handler(r);
    });

/// The copy a previous run left on the phone.
void _store([String content = _art]) {
  _dir.createSync(recursive: true);
  File('${_dir.path}/${_sha(_art)}').writeAsStringSync(content);
}

bool get _stored => File('${_dir.path}/${_sha(_art)}').existsSync();

Future<bool> _marked() async => (await SharedPreferences.getInstance())
    .getKeys()
    .any((k) => k.startsWith('season_shown'));

Widget _app({
  String? account = 'u1',
  Widget? home,
  bool gated = false,
  ThemeData? theme,
  bool still = false,
  GlobalKey<NavigatorState>? nav,
}) => MaterialApp(
  navigatorKey: nav,
  theme: theme ?? VdTheme.light(),
  builder: (context, child) {
    final app = gated
        ? GateHost(accountId: () => 'u1', ack: (_) async {}, child: child!)
        : child!;
    return MediaQuery(
      data: MediaQuery.of(context).copyWith(disableAnimations: still),
      child: app,
    );
  },
  home:
      home ??
      SeasonSceneHost(
        accountId: () => account,
        child: const Scaffold(body: Text('HOME')),
      ),
);

final _scene = find.text('SCENE');
final _close = find.byTooltip('Đóng');

/// Opens a fresh app and lets the artwork report ready.
Future<void> _open(WidgetTester tester, Widget app) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pumpWidget(app);
  await tester.pumpAndSettle();
}

Future<void> _ready(WidgetTester tester, [String message = 'ready']) async {
  _args!.onMessage(message);
  await tester.pumpAndSettle();
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    GateHost.resetSession();
    SeasonSceneHost.reset();
    SeasonSceneStore.reset();
    _dir = Directory.systemTemp.createTempSync('season_test');
    _dir.deleteSync();
    _clock = _now;
    SeasonSceneStore.directory = () => _dir;
    SeasonSceneStore.now = () => _clock;
    _fetches = 0;
    _built = 0;
    _args = null;
    _serve((_) async => http.Response('no', 500));
    AppSession.instance.emsToken = 'tok';
    SeasonSceneHost.surface = (context, args) {
      _built++;
      _args = args;
      return const Center(child: Text('SCENE'));
    };
    _apply();
  });
  tearDown(() {
    AppSettings.apply(AppSettings.defaults);
    CrmApiService.client = http.Client();
    AppSession.instance
      ..emsToken = null
      ..userId = null
      ..role = null;
    if (_dir.existsSync()) _dir.deleteSync(recursive: true);
  });

  group('parsing', () {
    test('a good answer', () {
      final s = AppSettings.parse({'season': _raw()}).season!;
      expect(s.id, 'ny-2027');
      expect(s.greeting, 'Chúc mừng năm mới,');
      expect(s.daily, isFalse);
      expect(s.scene!.sha256, _sha(_art));
    });

    test('missing or unusable season is none', () {
      expect(AppSettings.parse({}).season, isNull);
      for (final bad in <Object?>[null, 5, 'x', [], <String, dynamic>{}]) {
        expect(AppSettings.parse({'season': bad}).season, isNull);
      }
      for (final bad in <Map<String, dynamic>>[
        {'id': ''},
        {'id': 'has space'},
        {'id': 'a' * 65},
        {'id': 7},
        {'until': null},
        {'until': 'soon'},
        {'from': 'soon'},
        {'from': 12},
      ]) {
        expect(Season.parse(_raw(bad)), isNull, reason: '$bad');
      }
    });

    test('a wrong value falls back alone', () {
      final s = Season.parse(
        _raw({'greeting': 'g' * 80, 'show': 4, 'from': null}),
      )!;
      expect(s.greeting!.length, 40);
      expect(s.daily, isFalse);
      expect(s.from, isNull);
      for (final bad in <Object?>[
        null,
        'x',
        {'sha256': 'ab', 'size': 3},
        {'sha256': 'g' * 64, 'size': 3},
        {'sha256': _sha(_art), 'size': '3'},
        {'sha256': _sha(_art), 'size': 0},
        {'sha256': _sha(_art), 'size': SeasonFile.sceneMax + 1},
      ]) {
        final parsed = Season.parse(_raw({'scene': bad}))!;
        expect(parsed.scene, isNull, reason: '$bad');
        expect(parsed.greeting, isNotNull);
      }
    });

    test('the time window is from <= now < until', () {
      final s = Season.parse(_raw())!;
      expect(s.isLive(DateTime(2026, 12, 31, 23, 59, 59)), isFalse);
      expect(s.isLive(DateTime(2027, 1, 1)), isTrue);
      expect(s.isLive(DateTime(2027, 1, 8)), isFalse);
    });
  });

  group('stored copy', () {
    SeasonFile scene() => AppSettings.current.season!.scene!;

    test('downloads with the session, keeps only the current file', () async {
      _dir.createSync();
      File('${_dir.path}/old.html').writeAsStringSync('old');
      _serve((r) async {
        expect(r.url.path, endsWith('/app/scene/${_sha(_art)}'));
        expect(r.headers['Authorization'], 'Bearer tok');
        return http.Response(_art, 200);
      });
      await SeasonSceneStore.download(scene());
      SeasonSceneStore.sync();
      expect(_dir.listSync().length, 1);
      expect(SeasonSceneStore.read(scene()), _art);
      expect(SeasonSceneStore.held, contains(_sha(_art)));
    });

    test('a wrong hash, an oversize file or a refusal is not kept', () async {
      for (final res in [
        http.Response('other', 200),
        http.Response('a' * (SeasonFile.sceneMax + 1), 200),
        http.Response(_art, 401),
      ]) {
        _serve((_) async => res);
        await SeasonSceneStore.download(scene());
        expect(_stored, isFalse);
      }
      _serve((_) async => throw Exception('offline'));
      await SeasonSceneStore.download(scene());
      expect(_stored, isFalse);
    });

    test('a changed file fails the hash on reading and is removed', () {
      _store('tampered');
      expect(SeasonSceneStore.read(scene()), isNull);
      expect(_stored, isFalse);
    });

    test('none, expired or scene-less deletes the file', () {
      for (final next in <void Function()>[
        () => AppSettings.apply(AppSettings.defaults),
        () => _apply({'until': '2027-01-02T00:00:00'}),
        () => _apply({'scene': null}),
      ]) {
        _store();
        next();
        SeasonSceneStore.sync();
        expect(_stored, isFalse);
      }
    });
  });

  group('opening', () {
    testWidgets('offline shows the stored copy; once per account', (
      tester,
    ) async {
      _store();
      await _open(tester, _app());
      expect(_fetches, 0);
      expect(await _marked(), isFalse, reason: 'not visible yet');
      await _ready(tester);
      expect(await _marked(), isTrue);
      await tester.tap(_close);
      await tester.pumpAndSettle();
      expect(_scene, findsNothing);
      _apply();
      await tester.pumpAndSettle();
      expect(_scene, findsNothing);
      await _open(tester, _app());
      expect(_scene, findsNothing);
      await _open(tester, _app(account: 'u2'));
      expect(_scene, findsOneWidget);
    });

    testWidgets('daily shows again the next day only', (tester) async {
      _apply({'show': 'daily'});
      _store();
      await _open(tester, _app());
      await _ready(tester);
      await _ready(tester, 'close');
      _clock = DateTime(2027, 1, 2, 23);
      await _open(tester, _app());
      expect(_scene, findsNothing);
      _clock = DateTime(2027, 1, 3, 7);
      await _open(tester, _app());
      expect(_scene, findsOneWidget);
    });

    testWidgets('appears when `from` arrives, not outside the window', (
      tester,
    ) async {
      _store();
      _clock = DateTime(2026, 12, 31, 23, 59);
      await _open(tester, _app());
      expect(_scene, findsNothing);
      _clock = DateTime(2027, 1, 1);
      await tester.pump(const Duration(minutes: 1));
      await tester.pumpAndSettle();
      expect(_scene, findsOneWidget);
    });

    testWidgets('a late download waits for a resume', (tester) async {
      _serve((_) async => http.Response(_art, 200));
      await _open(tester, _app());
      expect(_stored, isTrue);
      expect(_scene, findsNothing);
      _apply();
      await tester.pumpAndSettle();
      expect(_scene, findsNothing);
      for (final state in [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
      await tester.pumpAndSettle();
      expect(_scene, findsOneWidget);
    });

    testWidgets('3 seconds without ready drops it, unmarked', (tester) async {
      _store();
      await _open(tester, _app());
      // The home is still usable underneath.
      expect(tester.takeException(), isNull);
      expect(find.text('HOME').hitTestable(), findsOneWidget);
      expect(_close.hitTestable(), findsNothing);
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
      expect(_scene, findsNothing);
      expect(await _marked(), isFalse);
      await _open(tester, _app());
      expect(_scene, findsNothing, reason: 'not retried until a restart');
      SeasonSceneHost.reset();
      SeasonSceneHost.surface = (_, a) {
        _args = a;
        return const Text('SCENE');
      };
      await _open(tester, _app());
      expect(_scene, findsOneWidget);
    });

    testWidgets('page finished reveals; unknown messages do nothing', (
      tester,
    ) async {
      _store();
      await _open(tester, _app());
      await _ready(tester, 'hello');
      expect(await _marked(), isFalse);
      _args!.onLoaded();
      await tester.pumpAndSettle();
      expect(await _marked(), isTrue);
      await _ready(tester, 'CLOSE');
      await tester.pump(const Duration(seconds: 5));
      expect(_scene, findsOneWidget);
      await _ready(tester, 'close');
      expect(_scene, findsNothing);
      expect(find.text('HOME'), findsOneWidget);
    });

    testWidgets('native close is 48x48; the system back closes', (
      tester,
    ) async {
      _store();
      await _open(tester, _app());
      await _ready(tester);
      expect(tester.getSize(find.byType(IconButton)), const Size(48, 48));
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(_scene, findsNothing);
      expect(find.text('HOME'), findsOneWidget);
    });

    testWidgets('waits for a pushed screen to be left', (tester) async {
      final nav = GlobalKey<NavigatorState>();
      AppSettings.apply(AppSettings.defaults);
      await tester.pumpWidget(_app(nav: nav));
      nav.currentState!.push(
        MaterialPageRoute<void>(
          builder: (_) => const Scaffold(body: Text('ABOVE')),
        ),
      );
      await tester.pumpAndSettle();
      _store();
      _apply();
      await tester.pumpAndSettle();
      expect(_scene, findsNothing);
      nav.currentState!.pop();
      await tester.pumpAndSettle();
      expect(_scene, findsOneWidget);
    });

    testWidgets('a screen pushed while loading: dropped, shown later', (
      tester,
    ) async {
      _store();
      final nav = GlobalKey<NavigatorState>();
      await _open(tester, _app(nav: nav));
      nav.currentState!.push(
        MaterialPageRoute<void>(
          builder: (_) => const Scaffold(body: Text('ABOVE')),
        ),
      );
      await tester.pumpAndSettle();
      await _ready(tester);
      expect(await _marked(), isFalse);
      nav.currentState!.pop();
      await tester.pumpAndSettle();
      expect(_scene, findsOneWidget);
    });

    testWidgets('waits for the gate to go', (tester) async {
      _store();
      AppSettings.apply(
        AppSettings(
          season: Season.parse(_raw()),
          gate: const {'id': 'g1', 'title': 'Việc', 'button': 'Đã hiểu'},
        ),
      );
      await _open(tester, _app(gated: true));
      expect(_built, 0);
      await tester.tap(find.text('Đã hiểu'));
      await tester.pumpAndSettle();
      expect(_scene, findsOneWidget);
    });

    testWidgets('never two at once; sign-out disposes it', (tester) async {
      _store();
      Widget host(String a) =>
          SeasonSceneHost(accountId: () => a, child: Text(a));
      await _open(
        tester,
        _app(
          home: Scaffold(body: Column(children: [host('a'), host('b')])),
        ),
      );
      expect(_scene, findsOneWidget);
      for (final hook in List.of(AppSession.clearHooks)) {
        hook();
      }
      await tester.pump();
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(_scene, findsNothing);
    });

    testWidgets('a kill leaves the open one, shows nothing new', (
      tester,
    ) async {
      _store();
      await _open(tester, _app());
      await _ready(tester);
      AppSettings.apply(AppSettings.defaults);
      await tester.pumpAndSettle();
      expect(_scene, findsOneWidget);
      expect(_stored, isFalse);
      await _open(tester, _app(account: 'u2'));
      expect(_scene, findsNothing);
    });

    testWidgets('season null builds no web view and fetches nothing', (
      tester,
    ) async {
      AppSettings.apply(AppSettings.defaults);
      await _open(tester, _app());
      expect(_built, 0);
      expect(_fetches, 0);
      expect(_dir.existsSync(), isFalse);
    });

    testWidgets('the artwork gets the app theme, motion and kind only', (
      tester,
    ) async {
      _store();
      AppSession.instance.role = CrmRole.teacher;
      await _open(tester, _app(theme: VdTheme.dark(), still: true));
      expect(_args!.html, contains('data-theme="dark" data-motion="off"'));
      expect(_args!.html, contains('data-who="teacher"'));
      expect(_args!.html, contains('<head><meta http-equiv='));
      AppSettings.apply(
        AppSettings(motion: 'calm', season: Season.parse(_raw())),
      );
      await _open(tester, _app(account: 'u2'));
      expect(_args!.html, contains('data-theme="light" data-motion="off"'));
    });
  });

  test('html: policy first in head, attributes on html', () {
    String run(String s) =>
        prepareSeasonHtml(s, dark: false, still: false, who: 'staff');
    const meta = '<meta http-equiv="Content-Security-Policy" content="';
    const data = 'data-theme="light" data-motion="full" data-who="staff"';
    expect(seasonCsp, startsWith("default-src 'none';"));
    final full = run(_art);
    expect(
      full,
      startsWith('<!DOCTYPE html><html $data lang="vi"><head>$meta'),
    );
    expect(
      run('<!-- <head> --><HTML><HEAD class="a"><header></header>'),
      contains('<HEAD class="a">$meta'),
    );
    expect(run('<html><body>'), startsWith('<html $data><head>$meta'));
    expect(
      run('<!doctype html><p>x'),
      startsWith('<!doctype html><html $data><head>$meta'),
    );
  });

  test('only the initial load may navigate', () {
    expect(seasonNavigationAllowed('about:blank', loaded: false), isTrue);
    expect(seasonNavigationAllowed('about:blank', loaded: true), isFalse);
    for (final url in ['https://x.test', 'file:///etc', 'tel:1', 'data:,x']) {
      expect(seasonNavigationAllowed(url, loaded: false), isFalse);
    }
  });

  group('home strip', () {
    final light = base64Decode(
      'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhWpQ'
      'PAAAAABJRU5ErkJggg==',
    );
    final dark = Uint8List.fromList([...light, 0]);
    final webp = base64Decode(
      'UklGRhoAAABXRUJQVlA4TA0AAAAvAAAAEAcQERGIiP4HAA==',
    );
    String sha(List<int> b) => sha256.convert(b).toString();
    Map<String, dynamic> file(List<int> b) => {
      'sha256': sha(b),
      'size': b.length,
    };
    Map<String, dynamic> banner({List<int>? l, Object? d, Object? ratio}) => {
      'light': file(l ?? light),
      'dark': d,
      'alt': 'Chúc mừng 2027',
      'ratio': ratio ?? 3,
    };
    void put(List<int> b) {
      _dir.createSync(recursive: true);
      File('${_dir.path}/${sha(b)}').writeAsBytesSync(b);
    }

    Widget strip({ThemeData? theme}) => _app(
      theme: theme,
      home: const Scaffold(
        body: Column(children: [SeasonStrip(), Text('NEXT')]),
      ),
    );
    final image = find.byType(Image);
    double height(WidgetTester t) => t.getSize(find.byType(SeasonStrip)).height;
    List<int> shown(WidgetTester t) =>
        ((t.widget<Image>(image).image as ResizeImage).imageProvider
                as MemoryImage)
            .bytes;

    setUp(() => AppSession.instance.userId = 'u1');

    test('parsing', () {
      final b = Season.parse(_raw({'banner': banner(d: file(dark))}))!.banner!;
      expect(b.ratio, 3);
      expect(b.dark!.sha256, sha(dark));
      for (final bad in <Object?>[
        null,
        'x',
        banner(ratio: 1.9),
        banner(ratio: 6.1),
        banner(ratio: '3'),
        {'ratio': 3},
        banner()..['light'] = {'sha256': sha(light), 'size': 400 * 1024 + 1},
      ]) {
        expect(Season.parse(_raw({'banner': bad}))!.banner, isNull);
      }
      final odd = Season.parse(
        _raw({'banner': banner(d: 5)..['alt'] = 'a' * 200}),
      )!.banner!;
      expect(odd.dark, isNull);
      expect(odd.alt.length, 120);
    });

    test('downloads and keeps only what the season names', () async {
      put(utf8.encode('old'));
      _serve(
        (r) async => http.Response.bytes(
          r.url.path.endsWith(sha(dark)) ? dark : light,
          200,
        ),
      );
      _apply({'scene': null, 'banner': banner(d: file(dark))});
      SeasonSceneStore.sync();
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(_dir.listSync().map((f) => f.uri.pathSegments.last).toSet(), {
        sha(light),
        sha(dark),
      });
    });

    testWidgets('none sent takes no space on each home', (tester) async {
      CrmApiService.client = MockClient((_) async => http.Response('{}', 200));
      AppSettings.apply(AppSettings.defaults);
      for (final home in const [HomeScreen(), WorkHomeScreen()]) {
        AppSession.instance.role = home is HomeScreen
            ? CrmRole.student
            : CrmRole.staff;
        await tester.pumpWidget(const SizedBox());
        await tester.pumpWidget(_app(home: home));
        await tester.pump(const Duration(seconds: 1));
        final strips = find.byType(SeasonStrip, skipOffstage: false);
        expect(strips, findsOneWidget, reason: '$home');
        expect(tester.renderObject<RenderBox>(strips).size.height, 0);
      }
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 30));
    });

    testWidgets('light and dark choose their image; WebP accepted', (
      tester,
    ) async {
      put(light);
      put(dark);
      _apply({'scene': null, 'banner': banner(d: file(dark))});
      await _open(tester, strip());
      expect(tester.takeException(), isNull);
      expect(_dir.listSync(), hasLength(2), reason: 'both kept');
      expect(image, findsOneWidget, reason: 'light');
      expect(shown(tester), light);
      expect(
        tester.getSize(find.byType(AspectRatio)),
        const Size(800 - 24, (800 - 24) / 3),
      );
      await _open(tester, strip(theme: VdTheme.dark()));
      expect(image, findsOneWidget, reason: 'dark');
      expect(shown(tester), dark);
      put(webp);
      _apply({'scene': null, 'banner': banner(l: webp)});
      await _open(tester, strip(theme: VdTheme.dark()));
      expect(shown(tester), webp);
    });

    testWidgets('missing, wrong hash or not an image shows nothing', (
      tester,
    ) async {
      _apply({'scene': null, 'banner': banner()});
      await _open(tester, strip());
      expect(height(tester), 0);
      _dir.createSync(recursive: true);
      File('${_dir.path}/${sha(light)}').writeAsStringSync('tampered');
      await _open(tester, strip());
      expect(height(tester), 0);
      final text = utf8.encode('not an image');
      put(text);
      _apply({'scene': null, 'banner': banner(l: text)});
      await _open(tester, strip());
      expect(height(tester), 0);
      final corrupt = light.sublist(0, 12);
      put(corrupt);
      _apply({'scene': null, 'banner': banner(l: corrupt)});
      await _open(tester, strip());
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 100)),
      );
      await tester.pumpAndSettle();
      expect(height(tester), 0);
    });

    testWidgets('tap opens the stored artwork again', (tester) async {
      put(light);
      _store();
      _apply({'banner': banner()});
      SharedPreferences.setMockInitialValues({
        'season_shown_v1_app_settings_v1_uu1_ny-2027': '2027-1-2',
      });
      await _open(tester, strip());
      expect(_scene, findsNothing);
      expect(find.bySemanticsLabel(RegExp('Xem lại lời chào')), findsOneWidget);
      await tester.tap(image);
      await tester.pumpAndSettle();
      await _ready(tester);
      expect(_scene, findsOneWidget);
      await tester.tap(_close);
      await tester.pumpAndSettle();
      await tester.tap(image);
      await tester.pumpAndSettle();
      expect(_scene, findsOneWidget);
      await _ready(tester, 'close');
    });

    testWidgets('not tappable without a scene; gone when the season ends', (
      tester,
    ) async {
      put(light);
      _apply({'scene': null, 'banner': banner()});
      await _open(tester, strip());
      expect(image, findsOneWidget);
      expect(find.byType(GestureDetector), findsNothing);
      expect(find.bySemanticsLabel('Chúc mừng 2027'), findsOneWidget);
      _apply({'until': '2027-01-02T00:00:00', 'banner': banner()});
      await tester.pumpAndSettle();
      expect(height(tester), 0);
      AppSettings.apply(AppSettings.defaults);
      await tester.pumpAndSettle();
      expect(height(tester), 0);
      expect(_dir.existsSync(), isFalse);
    });

    testWidgets('320 px with large text', (tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearAllTestValues);
      put(light);
      _apply({'scene': null, 'banner': banner(ratio: 2)});
      await _open(tester, strip());
      expect(tester.takeException(), isNull);
      expect(tester.getSize(image), const Size(296, 148));
    });
  });

  group('header greeting', () {
    Widget header() => _app(
      home: Scaffold(
        body: HomeHeaderBar(
          now: _now,
          name: 'Học Viên Thử Nghiệm',
          chips: const ['MSSV: TEST26001'],
          unreadCount: 0,
          onBell: () {},
        ),
      ),
    );

    testWidgets('season greeting while live, else the hour', (tester) async {
      _apply({'scene': null});
      await tester.pumpWidget(header());
      await tester.pumpAndSettle();
      expect(find.text('Chúc mừng năm mới,'), findsOneWidget);
      expect(_built, 0);
      _apply({'until': '2027-01-02T00:00:00'});
      await tester.pumpAndSettle();
      expect(find.text('Chào buổi sáng,'), findsOneWidget);
      AppSettings.apply(AppSettings.defaults);
      await tester.pumpAndSettle();
      expect(find.text('Chào buổi sáng,'), findsOneWidget);
    });

    testWidgets('a long greeting fits a narrow phone', (tester) async {
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      _apply({'greeting': 'W' * 40, 'scene': null});
      await tester.pumpWidget(header());
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(tester.widget<Text>(find.text('W' * 40)).maxLines, 1);
    });

    testWidgets('the header opens it for the signed-in account', (
      tester,
    ) async {
      AppSession.instance.userId = 'u9';
      _store();
      await tester.pumpWidget(header());
      await tester.pumpAndSettle();
      expect(_scene, findsOneWidget);
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
    });
  });
}
