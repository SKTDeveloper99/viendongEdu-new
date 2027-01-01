// Pushes that open one item for a teacher or office account. Ids are checked
// before they become part of a route.

final _safeId = RegExp(r'^[A-Za-z0-9-]{1,64}$');

/// The conversation of a chat dashboard bell or push; null if it is not one
/// or its id is not safe.
String? chatBoardPushId(Map data) {
  if (data['route'] != 'chat-board' && data['category'] != 'chat_board') {
    return null;
  }
  final id = data['conversation_id']?.toString();
  return id != null && _safeId.hasMatch(id) ? id : null;
}

/// Null when the push names no item this app opens natively.
String? workItemPushRoute(Map<String, dynamic> data) {
  String? id(String key) {
    final v = data[key]?.toString();
    return v != null && _safeId.hasMatch(v) ? v : null;
  }

  // Never falls through: its conversation_id is not a teacher conversation.
  if (data['route'] == 'chat-board' || data['category'] == 'chat_board') {
    final chat = chatBoardPushId(data);
    return chat == null ? '/bell' : '/chat_board/$chat';
  }
  if (id('task_id') case final task?) return '/piece/$task';
  if (id('space_id') case final space?) return '/group/$space';
  if (id('notice_id') case final notice?) return '/notice/$notice';
  if (data['route'] == 'student-support') {
    if (id('request_id') case final request?) {
      return '/student_support/$request';
    }
  }
  return null;
}
