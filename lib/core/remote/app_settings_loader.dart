import 'dart:async';
import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../services/app_session.dart';
import '../../services/crm_api_service.dart';
import 'app_settings.dart';

/// Fetches `GET /app/settings` for the signed-in person and keeps the last
/// good answer per account, so the app opens with it before the network
/// replies. Nothing here throws: any failure keeps what is in force.
class AppSettingsLoader {
  AppSettingsLoader._();

  static const Duration timeout = Duration(seconds: 4);
  static const Duration splashWait = Duration(milliseconds: 1500);
  static const _prefix = 'app_settings_v1_';
  static bool _hooked = false;

  /// Cache key of the current account, or null when nobody is signed in.
  static String? cacheKey() {
    final s = AppSession.instance;
    final id = s.userId?.isNotEmpty == true
        ? 'u${s.userId}'
        : s.mssv?.isNotEmpty == true
        ? 's${s.mssv}'
        : s.teacherId?.isNotEmpty == true
        ? 't${s.teacherId}'
        : null;
    return id == null ? null : '$_prefix$id';
  }

  /// Sign-out puts the build's own defaults back.
  static void _ensureHook() {
    if (_hooked) return;
    _hooked = true;
    AppSession.clearHooks.add(() => AppSettings.apply(AppSettings.defaults));
  }

  /// Applies the cached answer of the current account, if any.
  static Future<void> applyCached() async {
    _ensureHook();
    try {
      final key = cacheKey();
      if (key == null) return;
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(key);
      if (raw == null) return;
      AppSettings.apply(AppSettings.parse(jsonDecode(raw)));
    } catch (_) {}
  }

  /// Asks the server and applies the answer. Never throws.
  static Future<void> refresh() async {
    _ensureHook();
    final token = AppSession.instance.emsToken;
    final key = cacheKey();
    if (token == null || token.isEmpty) return;
    try {
      final body = await CrmApiService.sendMap(
        'GET',
        '/app/settings',
        // gate=2: this build can draw a gate that carries a form. Older
        // builds send nothing and are shown the plain notice.
        query: const {'gate': '2'},
      ).timeout(timeout);
      // Signed out or switched account while waiting: drop the answer.
      if (AppSession.instance.emsToken != token) return;
      AppSettings.apply(AppSettings.parse(body));
      if (key != null) {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(key, jsonEncode(body));
      }
    } on EmsException catch (e) {
      // An older server has no route: the build's defaults.
      if (e.statusCode == 404 && AppSession.instance.emsToken == token) {
        AppSettings.apply(AppSettings.defaults);
      }
    } catch (_) {}
  }

  /// Splash: cached answer first, then the network for at most [splashWait]
  /// so a gate is known before home shows. The request keeps running after.
  static Future<void> startup() async {
    await applyCached();
    try {
      await refresh().timeout(splashWait);
    } catch (_) {}
  }
}
