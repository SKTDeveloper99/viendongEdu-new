import 'package:flutter/foundation.dart';

/// Bumped whenever a Tiếp nhận push arrives in the foreground, so an open
/// staff screen can refresh its list.
final ValueNotifier<int> tiepNhanPushTick = ValueNotifier<int>(0);

/// Ticket named by the push of the latest tick; null when it names none.
String? tiepNhanPushTicketId;

final _routeId = RegExp(r'^[A-Za-z0-9-]{1,64}$');
final _digits = RegExp(r'^\d{1,18}$');

/// [data]'s ticket id when it is safe to put in a route.
String? tiepNhanPushId(Map<String, dynamic> data) {
  final id = data['ticket_id']?.toString() ?? '';
  return _routeId.hasMatch(id) ? id : null;
}

bool isTiepNhanStudentPush(Map<String, dynamic> data) =>
    data['type'] == 'tiep_nhan' || data['route'] == '/student/tiep-nhan';

/// Where a push for a signed-in student opens; null = not one of these.
/// Data fields only: titles such as "phiếu học phí" must not match.
String? studentPushRoute(Map<String, dynamic> data) {
  if (data['route'] == '/student_questions') {
    final id = data['conversation_id']?.toString() ?? '';
    return _digits.hasMatch(id)
        ? '/student_questions/$id'
        : '/student_questions';
  }
  if (!isTiepNhanStudentPush(data)) return null;
  final id = tiepNhanPushId(data);
  return id == null ? '/tiep_nhan' : '/tiep_nhan/$id';
}

/// True for a push the server marks as a staff Tiếp nhận message. Data fields
/// only; titles never decide.
bool isTiepNhanStaffPush(Map<String, dynamic> data) =>
    data['category'] == 'tiep_nhan' || data['route'] == 'tiep-nhan';
