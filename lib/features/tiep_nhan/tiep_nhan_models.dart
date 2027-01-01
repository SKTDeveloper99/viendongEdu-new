/// Models of the student side of "Tiếp nhận" (handshake tickets). Field names
/// follow the server contract exactly.
library;

import '../tiep_nhan_chat/chat_models.dart';

DateTime? _time(dynamic v) =>
    v == null ? null : DateTime.tryParse(v.toString())?.toLocal();

String? _str(dynamic v) {
  final s = v?.toString().trim();
  return (s == null || s.isEmpty) ? null : s;
}

String? _transferTo(dynamic v) {
  if (v is! Map) return null;
  final to = v['to'];
  return to is Map ? _str(to['name']) : null;
}

class TiepNhanTicket {
  final String id;
  final String ticketNo;
  final String status; // open | closed | cancelled
  final String trust;
  final String? source;
  final DateTime? metAt;
  final DateTime? createdAt;
  final String staffName;
  final String? desk;
  final String? category;
  final String? content;
  final String? closeResult; // resolved | not_resolved | referred
  final String? closeNote;
  final DateTime? closedAt;
  final String? studentVerdict; // done | not_done
  final bool needsConfirmation;
  final bool canRate;

  /// Name of who the ticket is being handed to, or null.
  final String? transferTo;

  /// Null unless the server marks this ticket as chat v2.
  final TiepNhanV2? v2;

  const TiepNhanTicket({
    required this.id,
    required this.ticketNo,
    required this.status,
    required this.trust,
    required this.staffName,
    this.source,
    this.metAt,
    this.createdAt,
    this.desk,
    this.category,
    this.content,
    this.closeResult,
    this.closeNote,
    this.closedAt,
    this.studentVerdict,
    this.needsConfirmation = false,
    this.canRate = false,
    this.transferTo,
    this.v2,
  });

  factory TiepNhanTicket.fromJson(Map<String, dynamic> j) {
    final staff = j['staff'];
    return TiepNhanTicket(
      id: j['id'].toString(),
      ticketNo: _str(j['ticket_no']) ?? '',
      status: _str(j['status']) ?? 'open',
      trust: _str(j['trust']) ?? 'verified',
      source: _str(j['source']),
      metAt: _time(j['met_at']),
      createdAt: _time(j['created_at']),
      staffName: staff is Map ? (_str(staff['name']) ?? '') : '',
      desk: _str(j['desk']),
      category: _str(j['category']),
      content: _str(j['content']),
      closeResult: _str(j['close_result']),
      closeNote: _str(j['close_note']),
      closedAt: _time(j['closed_at']),
      studentVerdict: _str(j['student_verdict']),
      needsConfirmation: j['needs_confirmation'] == true,
      canRate: j['can_rate'] == true,
      transferTo: _transferTo(j['transfer_pending']),
      v2: TiepNhanV2.tryParse(j),
    );
  }

  bool get isClosed => status == 'closed';

  /// When the two people met: `met_at` when the server sends it.
  DateTime? get when => metAt ?? createdAt;

  static List<TiepNhanTicket> listFrom(dynamic rows) {
    if (rows is! List) return const [];
    return rows
        .whereType<Map<String, dynamic>>()
        .map(TiepNhanTicket.fromJson)
        .toList();
  }
}

class TiepNhanMyCode {
  final String code;
  final DateTime expiresAt;
  final int ttlSeconds;
  const TiepNhanMyCode(this.code, this.expiresAt, this.ttlSeconds);

  factory TiepNhanMyCode.fromJson(Map<String, dynamic> j) {
    final ttl = (j['ttl_seconds'] as num?)?.toInt() ?? 60;
    return TiepNhanMyCode(
      j['code'].toString(),
      _time(j['expires_at']) ?? DateTime.now().add(Duration(seconds: ttl)),
      ttl < 1 ? 60 : ttl,
    );
  }

  /// `731058` → `731 058`.
  String get spaced =>
      code.length == 6 ? '${code.substring(0, 3)} ${code.substring(3)}' : code;
}
