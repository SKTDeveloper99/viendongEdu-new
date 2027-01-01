import '../features/tiep_nhan_chat/chat_models.dart';
import '../features/tiep_nhan_staff/tiep_nhan_staff_models.dart';
import 'api/tiep_nhan_staff_api.dart';

/// Staff "Tiếp nhận" calls; view models receive this through the constructor.
class TiepNhanStaffRepository {
  const TiepNhanStaffRepository();

  Future<StaffCode> newCode() => TiepNhanStaffApi.newCode();
  Future<StaffCodeStatus> codeStatus(String code) =>
      TiepNhanStaffApi.codeStatus(code);
  Future<StaffTicket> studentCode(String code) =>
      TiepNhanStaffApi.studentCode(code);
  Future<List<StaffTicket>> mine(String status) =>
      TiepNhanStaffApi.mine(status);
  Future<StaffTicketDetail> detail(String id) => TiepNhanStaffApi.detail(id);
  Future<void> update(String id, {String? category, String? content}) =>
      TiepNhanStaffApi.update(id, category: category, content: content);
  Future<void> close(String id, String result, String note) =>
      TiepNhanStaffApi.close(id, result, note);
  Future<void> notThisStudent(String id) => TiepNhanStaffApi.notThisStudent(id);
  Future<void> acceptTransfer(String id) => TiepNhanStaffApi.acceptTransfer(id);
  Future<void> returnTransfer(String id, String reason) =>
      TiepNhanStaffApi.returnTransfer(id, reason);
  Future<(StaffTicket, ChatMessage)> send(
    String id,
    String text,
    String clientId,
  ) => TiepNhanStaffApi.send(id, text, clientId);
  Future<void> move(String id, String text) => TiepNhanStaffApi.move(id, text);
  Future<List<StaffPerson>> people(String q) => TiepNhanStaffApi.people(q);
  Future<void> adminReassign(String id, String toUserId, String reason) =>
      TiepNhanStaffApi.adminReassign(id, toUserId, reason);
  Future<void> adminClose(String id, String reason) =>
      TiepNhanStaffApi.adminClose(id, reason);
  Future<void> adminReopen(String id, String reason) =>
      TiepNhanStaffApi.adminReopen(id, reason);
}
