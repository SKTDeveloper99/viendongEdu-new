/// "Tiếp nhận" chat v2: the fields the server adds to a v2 ticket. A ticket
/// without `phase` is not v2 and keeps the old screens.
library;

DateTime? _time(dynamic v) =>
    v == null ? null : DateTime.tryParse(v.toString())?.toLocal();

String? _str(dynamic v) {
  final s = v?.toString().trim();
  return (s == null || s.isEmpty) ? null : s;
}

int _int(dynamic v, [int fallback = 0]) =>
    v is num ? v.toInt() : int.tryParse(v?.toString() ?? '') ?? fallback;

const chatMaxChars = 500;
const chatLimit = 20;
const chatCounterFrom = 15;

class TiepNhanLastMessage {
  final bool fromStudent;
  final String body;
  final DateTime? at;
  const TiepNhanLastMessage(this.fromStudent, this.body, this.at);
}

class TiepNhanChatInfo {
  final bool canSend;

  /// limit | expired | waiting_student | done | moved | cancelled |
  /// admin_closed, or null.
  final String? blocked;
  final int used;
  final int limit;
  final int maxChars;
  final int unread;
  final TiepNhanLastMessage? last;
  const TiepNhanChatInfo({
    this.canSend = false,
    this.blocked,
    this.used = 0,
    this.limit = chatLimit,
    this.maxChars = chatMaxChars,
    this.unread = 0,
    this.last,
  });

  TiepNhanChatInfo get readOnly => TiepNhanChatInfo(
    used: used,
    limit: limit,
    maxChars: maxChars,
    unread: unread,
    last: last,
  );

  static TiepNhanChatInfo? tryParse(dynamic j) {
    if (j is! Map) return null;
    final l = j['last'];
    return TiepNhanChatInfo(
      canSend: j['can_send'] == true,
      blocked: _str(j['blocked']),
      used: _int(j['used']),
      limit: _int(j['limit'], chatLimit),
      maxChars: _int(j['max_chars'], chatMaxChars),
      unread: _int(j['unread']),
      last: l is Map
          ? TiepNhanLastMessage(
              l['from'] == 'student',
              l['body']?.toString() ?? '',
              _time(l['at']),
            )
          : null,
    );
  }
}

class TiepNhanV2 {
  /// open | waiting_student | done | moved | cancelled | admin_closed. A
  /// phase this app does not know is shown read-only.
  final String phase;

  static const _known = {
    'open',
    'waiting_student',
    'done',
    'moved',
    'cancelled',
    'admin_closed',
  };

  /// Null for a ticket that never gets a chat (manual tickets).
  final TiepNhanChatInfo? chat;
  final bool canMove;
  final String? movedConversationId;
  final bool canReopen;
  final DateTime? reopenUntil;
  final bool overdue;

  /// Only a ticket admin receives these: reply | report_done | move |
  /// reassign | close | reopen | edit.
  final Set<String> adminActions;

  const TiepNhanV2({
    required this.phase,
    this.chat,
    this.canMove = false,
    this.movedConversationId,
    this.canReopen = false,
    this.reopenUntil,
    this.overdue = false,
    this.adminActions = const {},
  });

  static TiepNhanV2? tryParse(Map<String, dynamic> j) {
    final phase = _str(j['phase']);
    if (phase == null) return null;
    final known = _known.contains(phase);
    final chat = TiepNhanChatInfo.tryParse(j['chat']);
    final actions = j['admin_actions'];
    return TiepNhanV2(
      phase: phase,
      chat: known ? chat : chat?.readOnly,
      canMove: known && j['can_move'] == true,
      movedConversationId: _str(j['moved_conversation_id']),
      canReopen: known && j['can_reopen'] == true,
      reopenUntil: _time(j['reopen_until']),
      overdue: j['overdue'] == true,
      adminActions: known && actions is List
          ? actions.map((a) => '$a').toSet()
          : const {},
    );
  }

  bool get isKnown => _known.contains(phase);

  bool get isOpen => phase == 'open';
  bool get isWaiting => phase == 'waiting_student';
}

class ChatMessage {
  final String id;
  final bool fromStudent;
  final String name;

  /// text | not_done_reason
  final String kind;
  final String body;
  final DateTime? at;
  final bool mine;

  const ChatMessage({
    required this.id,
    required this.fromStudent,
    required this.body,
    this.name = '',
    this.kind = 'text',
    this.at,
    this.mine = false,
  });

  factory ChatMessage.fromJson(Map<String, dynamic> j) => ChatMessage(
    id: j['id'].toString(),
    fromStudent: j['from'] == 'student',
    name: _str(j['name']) ?? '',
    kind: _str(j['kind']) ?? 'text',
    body: j['body']?.toString() ?? '',
    at: _time(j['at']),
    mine: j['mine'] == true,
  );

  static List<ChatMessage> listFrom(dynamic rows) {
    if (rows is! List) return const [];
    return rows
        .whereType<Map<String, dynamic>>()
        .map(ChatMessage.fromJson)
        .toList();
  }

  /// [messages] with [m] added once (a retry returns the first message).
  static List<ChatMessage> appended(
    List<ChatMessage> messages,
    ChatMessage m,
  ) => messages.any((x) => x.id == m.id) ? messages : [...messages, m];
}
