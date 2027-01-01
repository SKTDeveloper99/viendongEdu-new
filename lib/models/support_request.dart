// A student support request as its owner reads it (`/api/student-support`,
// crm-clean `lib/students/support-service.js`).

String _str(Object? v) => v?.toString().trim() ?? '';

DateTime? _date(Object? v) => DateTime.tryParse(v?.toString() ?? '')?.toLocal();

/// A row of the list, and the `request` of the detail.
class SupportRequest {
  final String id;
  final String title;
  final String submission;

  /// active | awaiting_student | satisfied
  final String state;

  /// pending | ticket | direct_support
  final String disposition;

  /// A write must name the version it read.
  final int version;
  final String studentName;
  final String studentMssv;
  final String ownerUserId;
  final String ownerName;

  const SupportRequest({
    required this.id,
    this.title = '',
    this.submission = '',
    this.state = 'active',
    this.disposition = 'direct_support',
    this.version = 0,
    this.studentName = '',
    this.studentMssv = '',
    this.ownerUserId = '',
    this.ownerName = '',
  });

  bool get isSatisfied => state == 'satisfied';

  String get stateLabel => switch (state) {
    'satisfied' => 'Sinh viên đã hài lòng',
    'awaiting_student' => 'Chờ sinh viên xác nhận',
    _ => disposition == 'pending' ? 'Chờ phân công' : 'Đang xử lý',
  };

  factory SupportRequest.fromJson(Map<String, dynamic> j) => SupportRequest(
    id: _str(j['id']),
    title: _str(j['title']),
    submission: _str(j['submission']),
    state: _str(j['state']),
    disposition: _str(j['disposition']),
    version: int.tryParse(_str(j['version'])) ?? 0,
    studentName: _str(j['student_name']),
    studentMssv: _str(j['student_mssv']),
    ownerUserId: _str(j['owner_user_id']),
    ownerName: _str(j['owner_name']),
  );
}

/// One message of the student's Hỏi nhà trường conversation.
class SupportMessage {
  final String id;
  final bool fromStudent;
  final String actorName;
  final String body;
  final DateTime? at;

  const SupportMessage({
    required this.id,
    required this.fromStudent,
    required this.body,
    this.actorName = '',
    this.at,
  });

  factory SupportMessage.fromJson(Map<String, dynamic> j) => SupportMessage(
    id: _str(j['id']),
    fromStudent: j['sender_type'] == 'student',
    actorName: _str(j['actor_name']),
    body: j['body']?.toString() ?? '',
    at: _date(j['created_at']),
  );
}

/// `GET /:id`, also what `POST /:id/note` answers.
class SupportDetail {
  final SupportRequest request;
  final List<SupportMessage> messages;

  /// The server's `can_resolve`: the caller is the owner, the only person who
  /// may write to the student.
  final bool isOwner;

  const SupportDetail({
    required this.request,
    this.messages = const [],
    this.isOwner = false,
  });

  bool get canReply => isOwner && !request.isSatisfied;

  factory SupportDetail.fromJson(Map<String, dynamic> j) => SupportDetail(
    request: SupportRequest.fromJson(j['request'] as Map<String, dynamic>),
    messages: (j['messages'] as List)
        .cast<Map<String, dynamic>>()
        .map(SupportMessage.fromJson)
        .toList(),
    isOwner: j['can_resolve'] == true,
  );
}
