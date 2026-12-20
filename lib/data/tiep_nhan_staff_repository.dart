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
}
