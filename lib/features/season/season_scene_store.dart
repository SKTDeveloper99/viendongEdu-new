import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter/widgets.dart';
import 'package:http/http.dart' as http;

import '../../core/remote/app_settings.dart';
import '../../services/app_session.dart';
import '../../services/crm_api_service.dart';
import 'season.dart';

/// The files the current season names, kept on the phone. Every failure is silent and tried
/// again at the next settings refresh. File work is synchronous: the file is
/// small and there are at most three.
class SeasonSceneStore {
  SeasonSceneStore._();

  static const Duration timeout = Duration(seconds: 30);

  /// Test seams.
  static Directory Function() directory = _defaultDirectory;
  static DateTime Function() now = DateTime.now;

  static Directory _defaultDirectory() =>
      Directory('${Directory.systemTemp.path}/vd_season');

  /// Downloaded while the app was in use: waits for the next start or resume.
  static final Set<String> held = {};

  /// Bumps when a download lands.
  static final revision = ValueNotifier<int>(0);

  /// Bumps on a return from the background.
  static final wake = ValueNotifier<int>(0);

  static final Map<String, Future<void>> _inflight = {};
  static bool _started = false;
  static final _resume = _Resume();

  static File _file(String sha) => File('${directory().path}/$sha');

  /// Follows the settings from now on, and looks at those in force.
  static void start() {
    if (!_started) {
      _started = true;
      AppSettings.changes.addListener(sync);
      WidgetsBinding.instance.addObserver(_resume);
    }
    sync();
  }

  static List<SeasonFile> _named(Season? s) => [
    ?s?.scene,
    ?s?.banner?.light,
    ?s?.banner?.dark,
  ];

  /// Deletes what the season no longer names (everything once it is gone) and
  /// fetches what is missing.
  static void sync() {
    final s = AppSettings.current.season;
    final wanted = s != null && now().isBefore(s.until)
        ? _named(s)
        : const <SeasonFile>[];
    if (wanted.isEmpty) return clear();
    _keep({for (final f in wanted) f.sha256});
    for (final f in wanted) {
      if (readBytes(f) == null) unawaited(download(f));
    }
  }

  static void clear() {
    try {
      final d = directory();
      if (d.existsSync()) d.deleteSync(recursive: true);
    } catch (_) {}
  }

  static void _keep(Set<String> names) {
    try {
      final d = directory();
      if (!d.existsSync()) return;
      for (final f in d.listSync().whereType<File>()) {
        if (!names.contains(f.uri.pathSegments.last)) f.deleteSync();
      }
    } catch (_) {}
  }

  /// The stored file, only if it still matches its hash.
  static Uint8List? readBytes(SeasonFile file) {
    try {
      final f = _file(file.sha256);
      if (!f.existsSync()) return null;
      if (f.lengthSync() <= file.maxBytes) {
        final bytes = f.readAsBytesSync();
        if (sha256.convert(bytes).toString() == file.sha256) return bytes;
      }
      f.deleteSync();
    } catch (_) {}
    return null;
  }

  /// The stored artwork as text.
  static String? read(SeasonFile scene) {
    final bytes = readBytes(scene);
    try {
      return bytes == null ? null : utf8.decode(bytes);
    } catch (_) {
      return null;
    }
  }

  static Future<void> download(SeasonFile file) {
    final sha = file.sha256;
    return _inflight[sha] ??= _download(file).whenComplete(() {
      _inflight.remove(sha);
    });
  }

  static Future<void> _download(SeasonFile file) async {
    final sha = file.sha256;
    try {
      if (AppSession.instance.emsToken?.isNotEmpty != true) return;
      final bytes = await _fetch(file).timeout(timeout);
      if (bytes == null || sha256.convert(bytes).toString() != sha) return;
      // The school may have changed or stopped it while we were waiting.
      final season = AppSettings.current.season;
      if (!_named(season).any((f) => f.sha256 == sha)) return;
      final dir = directory()..createSync(recursive: true);
      final part = File('${dir.path}/$sha.part')
        ..writeAsBytesSync(bytes, flush: true);
      held.add(sha);
      part.renameSync(_file(sha).path);
      revision.value++;
    } catch (_) {}
  }

  /// The raw file, or null when refused or larger than the limit.
  static Future<List<int>?> _fetch(SeasonFile file) async {
    final request = http.Request(
      'GET',
      Uri.parse('${CrmApiService.baseUrl}/app/scene/${file.sha256}'),
    )..followRedirects = false;
    request.headers.addAll(CrmApiService.authHeaders);
    final res = await CrmApiService.client.send(request);
    if (res.statusCode != 200 || (res.contentLength ?? 0) > file.maxBytes) {
      return null;
    }
    final bytes = <int>[];
    await for (final chunk in res.stream) {
      bytes.addAll(chunk);
      if (bytes.length > file.maxBytes) return null;
    }
    return bytes;
  }

  @visibleForTesting
  static void reset() {
    AppSettings.changes.removeListener(sync);
    WidgetsBinding.instance.removeObserver(_resume);
    _started = false;
    held.clear();
    _inflight.clear();
    _resume.away = false;
    directory = _defaultDirectory;
    now = DateTime.now;
  }
}

class _Resume with WidgetsBindingObserver {
  bool away = false;

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      away = true;
    } else if (state == AppLifecycleState.resumed && away) {
      away = false;
      SeasonSceneStore.held.clear();
      SeasonSceneStore.wake.value++;
    }
  }
}
