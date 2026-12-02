import '../models/crm_money_fees.dart';
import '../services/crm_money_api.dart';

/// Wraps `GET /api/student/me/fees` (lệ phí, miễn giảm, hoàn phí — not tuition).
/// Any failure surfaces as the original exception.
class LePhiRepository {
  const LePhiRepository();

  Future<CrmFeesResponse> fees() => CrmMoneyApi.getFees();
}
