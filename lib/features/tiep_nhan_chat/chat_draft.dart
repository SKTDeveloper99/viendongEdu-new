import 'dart:math';

import '../../services/offline_snapshot.dart';

final _random = Random.secure();

/// A uuid v4 without a package.
String newClientId() {
  final b = List<int>.generate(16, (_) => _random.nextInt(256));
  b[6] = (b[6] & 0x0f) | 0x40;
  b[8] = (b[8] & 0x3f) | 0x80;
  final h = b.map((x) => x.toRadixString(16).padLeft(2, '0')).join();
  return '${h.substring(0, 8)}-${h.substring(8, 12)}-${h.substring(12, 16)}-'
      '${h.substring(16, 20)}-${h.substring(20)}';
}

/// Typed text that survives leaving the screen, and the client_id of a send
/// that was not confirmed, so that a retry of the same text reuses it.
class ChatDraft {
  final String key;
  ChatDraft(this.key);

  String _text = '';
  String? _sentBody;
  String? _clientId;
  bool _typed = false;
  Future<void> _writes = Future.value();

  /// The stored text; what was typed while it loaded wins.
  Future<String> load() async {
    final value = await OfflineSnapshot.loadDraft(key);
    final data = value?.data;
    if (data is Map && !_typed) {
      _text = data['text']?.toString() ?? '';
      _sentBody = data['sent_body']?.toString();
      _clientId = data['client_id']?.toString();
    }
    return _text;
  }

  Future<void> save(String text) {
    _typed = true;
    _text = text;
    return _write();
  }

  String clientIdFor(String body) {
    if (_clientId == null || _sentBody != body) {
      _sentBody = body;
      _clientId = newClientId();
      _write();
    }
    return _clientId!;
  }

  /// The server confirmed the send. Keeps text typed since then.
  Future<void> sent(String body) {
    if (_text.trim() == body) _text = '';
    _sentBody = null;
    _clientId = null;
    return _write();
  }

  Future<void> _write() {
    final data = <String, dynamic>{
      'text': _text,
      'sent_body': ?_sentBody,
      'client_id': ?_clientId,
    };
    return _writes = _writes.then((_) => OfflineSnapshot.saveDraft(key, data));
  }
}
