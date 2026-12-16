import 'dart:convert';
import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Where the saved sign-in lives: the phone's keychain / keystore, never
/// SharedPreferences. Tests replace it with [SavedLoginStore.kv].
abstract class SecureKv {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
  Future<void> delete(String key);
}

class _Keychain implements SecureKv {
  // This device only (no iCloud copy); readable after the first unlock so a
  // background launch does not fail.
  static const _s = FlutterSecureStorage(
    iOptions: IOSOptions(
      accessibility: KeychainAccessibility.first_unlock_this_device,
    ),
  );
  const _Keychain();
  // `flutter test` has no keychain plugin: its platform call would never
  // answer. Tests that care install a fake with [SavedLoginStore.useForTest].
  static bool get _noPlugin => Platform.environment.containsKey('FLUTTER_TEST');

  @override
  Future<String?> read(String key) async =>
      _noPlugin ? null : _s.read(key: key);
  @override
  Future<void> write(String key, String value) async =>
      _noPlugin ? null : _s.write(key: key, value: value);
  @override
  Future<void> delete(String key) async =>
      _noPlugin ? null : _s.delete(key: key);
}

/// "Lưu mật khẩu trên máy này": the login name and password the person chose
/// to keep on this phone, so the login screen fills itself in.
class SavedLogin {
  /// `student` or `staff` (the login screen's two tabs).
  final String role;
  final String login;
  final String password;
  const SavedLogin(this.role, this.login, this.password);
}

abstract final class SavedLoginStore {
  static const _key = 'saved_login_v1';

  /// A keychain that does not answer must not hold the sign-in up.
  static const _wait = Duration(seconds: 3);
  static SecureKv kv = const _Keychain();

  @visibleForTesting
  static void useForTest(SecureKv fake) => kv = fake;

  /// Null when nothing is saved or the keychain cannot be read (never throws:
  /// a keychain problem must not stop a person from signing in by hand).
  static Future<SavedLogin?> load() async {
    try {
      final raw = await kv.read(_key).timeout(_wait);
      if (raw == null || raw.isEmpty) return null;
      final m = jsonDecode(raw);
      if (m is! Map) return null;
      final role = '${m['role'] ?? ''}';
      final login = '${m['login'] ?? ''}';
      final password = '${m['password'] ?? ''}';
      if ((role != 'student' && role != 'staff') ||
          login.isEmpty ||
          password.isEmpty) {
        return null;
      }
      return SavedLogin(role, login, password);
    } catch (_) {
      return null;
    }
  }

  static Future<void> save(SavedLogin s) async {
    try {
      await kv
          .write(
            _key,
            jsonEncode({
              'role': s.role,
              'login': s.login,
              'password': s.password,
            }),
          )
          .timeout(_wait);
    } catch (_) {}
  }

  static Future<void> clear() async {
    try {
      await kv.delete(_key).timeout(_wait);
    } catch (_) {}
  }
}
