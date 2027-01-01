import '../models/support_request.dart';
import 'api/student_support_api.dart';

/// Support request calls; view models receive this through the constructor.
class StudentSupportRepository {
  const StudentSupportRepository();

  Future<List<SupportRequest>> ongoing() => StudentSupportApi.ongoing();
  Future<SupportDetail> detail(String id) => StudentSupportApi.detail(id);
  Future<SupportDetail> reply(String id, String text, int version) =>
      StudentSupportApi.reply(id, text, version);
}
