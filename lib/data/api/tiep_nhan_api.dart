import '../../features/tiep_nhan/tiep_nhan_models.dart';
import '../../services/crm_api_service.dart';

/// Student side of "Tiếp nhận": `/api/v1/student/tiep-nhan`. The MSSV comes
/// from the token, never from the body.
abstract final class TiepNhanApi {
  static const _base = '/v1/student/tiep-nhan';

  static Future<TiepNhanTicket> claim(String code) async {
    final body = await CrmApiService.sendMap(
      'POST',
      '$_base/claim',
      body: {'code': code},
    );
    return CrmApiService.parse(
      () => TiepNhanTicket.fromJson(body['ticket'] as Map<String, dynamic>),
    );
  }

  static Future<TiepNhanMyCode> myCode() async {
    final body = await CrmApiService.sendMap('POST', '$_base/my-code');
    return CrmApiService.parse(() => TiepNhanMyCode.fromJson(body));
  }

  static Future<List<TiepNhanTicket>> list() async {
    final body = await CrmApiService.sendMap('GET', '$_base/');
    return CrmApiService.parse(() => TiepNhanTicket.listFrom(body['tickets']));
  }

  static Future<void> confirm(String id, {required bool yes}) async {
    await CrmApiService.sendMap(
      'POST',
      '$_base/$id/confirm',
      body: {'answer': yes ? 'yes' : 'no'},
    );
  }

  static Future<void> verdict(
    String id, {
    required bool done,
    required int rating,
    required List<String> tags,
    String? comment,
  }) async {
    await CrmApiService.sendMap(
      'POST',
      '$_base/$id/verdict',
      body: {
        'verdict': done ? 'done' : 'not_done',
        'rating': rating,
        if (tags.isNotEmpty) 'tags': tags,
        if (comment != null && comment.isNotEmpty) 'comment': comment,
      },
    );
  }
}
