// The "Trao đổi của sinh viên" dashboard (`/api/chat-board`). Read only: the
// server decides who sees which conversation.

String _str(Object? v) => v?.toString().trim() ?? '';

DateTime? _date(Object? v) => DateTime.tryParse(v?.toString() ?? '')?.toLocal();

int? _int(Object? v) => int.tryParse(v?.toString() ?? '');

List<Map<String, dynamic>> _maps(Object? v) =>
    (v as List).cast<Map<String, dynamic>>().toList();

/// A row of the list, and the `conversation` of the detail.
class ChatBoardRow {
  final String id;
  final String subject;
  final String studentName;
  final String studentMssv;

  /// pdt | general | khoa | ketoan | teacher
  final String targetType;
  final String targetLabel;
  final String status;
  final String responsibleName;
  final DateTime? lastMessageAt;
  final String lastMessagePreview;

  /// Sent to admins only.
  final int? viewerCount;

  const ChatBoardRow({
    required this.id,
    this.subject = '',
    this.studentName = '',
    this.studentMssv = '',
    this.targetType = '',
    this.targetLabel = '',
    this.status = '',
    this.responsibleName = '',
    this.lastMessageAt,
    this.lastMessagePreview = '',
    this.viewerCount,
  });

  factory ChatBoardRow.fromJson(Map<String, dynamic> j) => ChatBoardRow(
    id: _str(j['id']),
    subject: _str(j['subject']),
    studentName: _str(j['student_name']),
    studentMssv: _str(j['student_mssv']),
    targetType: _str(j['target_type']),
    targetLabel: _str(j['target_label']),
    status: _str(j['status']),
    responsibleName: _str(j['responsible_name']),
    lastMessageAt: _date(j['last_message_at']),
    lastMessagePreview: _str(j['last_message_preview']),
    viewerCount: _int(j['viewer_count']),
  );
}

class ChatBoardPage {
  final List<ChatBoardRow> conversations;
  final bool canShare;

  /// all | shared
  final String scope;
  final int total;
  final int page;
  final int pageSize;

  const ChatBoardPage({
    this.conversations = const [],
    this.canShare = false,
    this.scope = 'shared',
    this.total = 0,
    this.page = 1,
    this.pageSize = 30,
  });

  factory ChatBoardPage.fromJson(Map<String, dynamic> j) => ChatBoardPage(
    conversations: _maps(
      j['conversations'],
    ).map(ChatBoardRow.fromJson).toList(),
    canShare: j['can_share'] == true,
    scope: j['scope'] == 'all' ? 'all' : 'shared',
    total: _int(j['total']) ?? 0,
    page: _int(j['page']) ?? 1,
    pageSize: _int(j['page_size']) ?? 30,
  );
}

class ChatBoardMessage {
  final String id;
  final bool fromStudent;
  final String actorName;
  final String body;
  final DateTime? at;

  const ChatBoardMessage({
    required this.id,
    required this.fromStudent,
    required this.body,
    this.actorName = '',
    this.at,
  });

  factory ChatBoardMessage.fromJson(Map<String, dynamic> j) => ChatBoardMessage(
    id: _str(j['id']),
    fromStudent: j['sender_type'] == 'student',
    actorName: _str(j['actor_name']),
    body: j['body']?.toString() ?? '',
    at: _date(j['created_at']),
  );
}

/// A person a conversation is shared with.
class ChatBoardViewer {
  final String userId;
  final String fullName;
  final String roleLabel;
  final String reason;
  final String grantedByName;
  final DateTime? grantedAt;

  const ChatBoardViewer({
    required this.userId,
    this.fullName = '',
    this.roleLabel = '',
    this.reason = '',
    this.grantedByName = '',
    this.grantedAt,
  });

  factory ChatBoardViewer.fromJson(Map<String, dynamic> j) => ChatBoardViewer(
    userId: _str(j['user_id']),
    fullName: _str(j['full_name']),
    roleLabel: _str(j['role_label']),
    reason: _str(j['reason']),
    grantedByName: _str(j['granted_by_name']),
    grantedAt: _date(j['granted_at']),
  );
}

/// `GET /:id`, also what adding and removing a viewer answer.
class ChatBoardDetail {
  final ChatBoardRow conversation;
  final List<ChatBoardMessage> messages;
  final bool canShare;
  final List<ChatBoardViewer> viewers;

  const ChatBoardDetail({
    required this.conversation,
    this.messages = const [],
    this.canShare = false,
    this.viewers = const [],
  });

  factory ChatBoardDetail.fromJson(Map<String, dynamic> j) => ChatBoardDetail(
    conversation: ChatBoardRow.fromJson(
      j['conversation'] as Map<String, dynamic>,
    ),
    messages: _maps(j['messages']).map(ChatBoardMessage.fromJson).toList(),
    canShare: j['can_share'] == true,
    viewers: _maps(
      j['viewers'] ?? const [],
    ).map(ChatBoardViewer.fromJson).toList(),
  );
}

/// A result of `GET /people`.
class ChatBoardPerson {
  final String userId;
  final String fullName;
  final String roleLabel;
  final String unit;

  const ChatBoardPerson({
    required this.userId,
    this.fullName = '',
    this.roleLabel = '',
    this.unit = '',
  });

  factory ChatBoardPerson.fromJson(Map<String, dynamic> j) => ChatBoardPerson(
    userId: _str(j['user_id']),
    fullName: _str(j['full_name']),
    roleLabel: _str(j['role_label']),
    unit: _str(j['unit']),
  );
}
