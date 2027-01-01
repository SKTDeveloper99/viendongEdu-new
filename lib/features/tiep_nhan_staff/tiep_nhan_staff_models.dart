/// Models of the staff / teacher side of "Tiếp nhận". Field names follow the
/// server contract exactly.
library;

import '../tiep_nhan_chat/chat_models.dart';

DateTime? _time(dynamic v) =>
    v == null ? null : DateTime.tryParse(v.toString())?.toLocal();

String? _str(dynamic v) {
  final s = v?.toString().trim();
  return (s == null || s.isEmpty) ? null : s;
}

/// Category keys the server stores → the label staff read.
const staffCategoryLabels = <String, String>{
  'giay_to': 'Giấy tờ',
  'hoc_phi': 'Học phí',
  'diem': 'Điểm',
  'chuyen_lop': 'Chuyển lớp/ngành',
  'ho_so_nhap_hoc': 'Hồ sơ nhập học',
  'khieu_nai': 'Khiếu nại',
  'hoi_dap': 'Hỏi đáp',
  'khac': 'Khác',
};

/// Close results the server accepts, in the order shown.
const staffCloseResults = <String, String>{
  'resolved': 'Đã giải quyết',
  'not_resolved': 'Không giải quyết được',
  'referred': 'Đã hướng dẫn nơi khác',
};

const staffCloseNoteMin = 30;

class StaffCode {
  final String code;
  final String qr;
  final DateTime expiresAt;
  final int ttlSeconds;
  const StaffCode(this.code, this.qr, this.expiresAt, this.ttlSeconds);

  factory StaffCode.fromJson(Map<String, dynamic> j) {
    final ttl = (j['ttl_seconds'] as num?)?.toInt() ?? 60;
    final code = j['code'].toString();
    return StaffCode(
      code,
      _str(j['qr']) ?? 'VDTN:$code',
      _time(j['expires_at']) ?? DateTime.now().add(Duration(seconds: ttl)),
      ttl < 1 ? 60 : ttl,
    );
  }

  /// `482913` → `482 913`.
  String get spaced =>
      code.length == 6 ? '${code.substring(0, 3)} ${code.substring(3)}' : code;
}

class StaffTicket {
  final String id;
  final String ticketNo;
  final String status; // open | closed | cancelled
  final String trust; // verified | manual_pending | manual_confirmed | disputed
  final DateTime? metAt;
  final DateTime? createdAt;
  final String studentName;
  final String mssv;
  final String classCode;
  final String? category;
  final String? content;
  final String? closeResult;
  final String? closeNote;
  final bool canClose;
  final bool canAnswerTransfer;

  /// Who the ticket is being handed to, with the note, or null.
  final String? transferTo;
  final String? transferNote;

  final String staffName;

  /// The current owner's user id.
  final String? staffId;

  /// Null unless the server marks this ticket as chat v2.
  final TiepNhanV2? v2;

  const StaffTicket({
    required this.id,
    required this.ticketNo,
    required this.status,
    required this.trust,
    required this.studentName,
    required this.mssv,
    required this.classCode,
    this.metAt,
    this.createdAt,
    this.category,
    this.content,
    this.closeResult,
    this.closeNote,
    this.canClose = false,
    this.canAnswerTransfer = false,
    this.transferTo,
    this.transferNote,
    this.staffName = '',
    this.staffId,
    this.v2,
  });

  factory StaffTicket.fromJson(Map<String, dynamic> j) {
    final s = j['student'];
    final t = j['transfer_pending'];
    final to = t is Map ? t['to'] : null;
    return StaffTicket(
      id: j['id'].toString(),
      ticketNo: _str(j['ticket_no']) ?? '',
      status: _str(j['status']) ?? 'open',
      trust: _str(j['trust']) ?? 'verified',
      metAt: _time(j['met_at']),
      createdAt: _time(j['created_at']),
      studentName: s is Map ? (_str(s['name']) ?? '') : '',
      mssv: s is Map ? (_str(s['mssv']) ?? '') : '',
      classCode: s is Map ? (_str(s['class_code']) ?? '') : '',
      category: _str(j['category']),
      content: _str(j['content']),
      closeResult: _str(j['close_result']),
      closeNote: _str(j['close_note']),
      canClose: j['can_close'] == true,
      canAnswerTransfer: j['can_answer_transfer'] == true,
      transferTo: to is Map ? _str(to['name']) : null,
      transferNote: t is Map ? _str(t['note']) : null,
      staffName: j['staff'] is Map ? (_str(j['staff']['name']) ?? '') : '',
      staffId: j['staff'] is Map ? _str(j['staff']['id']) : null,
      v2: TiepNhanV2.tryParse(j),
    );
  }

  bool get isClosed => status == 'closed';
  DateTime? get when => metAt ?? createdAt;

  /// Label of the category, or "Chưa ghi việc".
  String get categoryLabel {
    final c = category;
    if (c == null) return 'Chưa ghi việc';
    return staffCategoryLabels[c] ?? c;
  }

  /// Short trust label shown as a chip.
  String get trustLabel => switch (trust) {
    'verified' => 'Đã xác thực',
    'manual_confirmed' => 'SV xác nhận sau',
    'disputed' => 'SV báo sai',
    _ => 'Chưa xác thực',
  };

  static List<StaffTicket> listFrom(dynamic rows) {
    if (rows is! List) return const [];
    return rows
        .whereType<Map<String, dynamic>>()
        .map(StaffTicket.fromJson)
        .toList();
  }
}

class StaffTicketEvent {
  final DateTime? at;
  final String actor;
  final String kind;
  const StaffTicketEvent(this.at, this.actor, this.kind);

  /// Plain Vietnamese for the event kinds the server writes; others show raw.
  String get label => switch (kind) {
    'created' || 'opened' => 'Mở phiếu',
    'student_confirmed' => 'SV xác nhận',
    'student_verdict' => 'SV đánh giá',
    'updated' || 'update' => 'Cập nhật phiếu',
    'closed' || 'close' => 'Đóng phiếu',
    'reopened' || 'reopen' => 'Mở lại phiếu',
    'transfer_requested' || 'transfer' => 'Chuyển phiếu',
    'transfer_accepted' => 'Nhận phiếu chuyển',
    'transfer_returned' => 'Trả lại phiếu',
    'cancelled' || 'not_this_student' => 'Hủy: không phải SV này',
    _ => kind,
  };

  static List<StaffTicketEvent> listFrom(dynamic rows) {
    if (rows is! List) return const [];
    return [
      for (final e in rows.whereType<Map<String, dynamic>>())
        StaffTicketEvent(
          _time(e['at']),
          _actorName(e['actor']),
          _str(e['kind']) ?? '',
        ),
    ];
  }

  static String _actorName(dynamic a) {
    if (a is Map) return _str(a['name']) ?? '';
    return _str(a) ?? '';
  }
}

class StaffTicketDetail {
  final StaffTicket ticket;
  final List<StaffTicketEvent> events;
  final List<ChatMessage> messages;
  const StaffTicketDetail(this.ticket, this.events, [this.messages = const []]);
}

/// A person a ticket can be given to.
class StaffPerson {
  final String id;
  final String name;
  final String role;
  const StaffPerson(this.id, this.name, this.role);

  static List<StaffPerson> listFrom(dynamic rows) {
    if (rows is! List) return const [];
    return [
      for (final p in rows.whereType<Map<String, dynamic>>())
        StaffPerson(p['id'].toString(), _str(p['name']) ?? '', _str(p['role']) ?? ''),
    ];
  }
}

/// Result of polling a code: still waiting, or used by a student.
class StaffCodeStatus {
  final bool used;
  final bool expired;
  final StaffTicket? ticket;
  const StaffCodeStatus({this.used = false, this.expired = false, this.ticket});

  factory StaffCodeStatus.fromJson(Map<String, dynamic> j) {
    final t = j['ticket'];
    return StaffCodeStatus(
      used: j['used'] == true,
      expired: j['expired'] == true,
      ticket: t is Map<String, dynamic> ? StaffTicket.fromJson(t) : null,
    );
  }
}
