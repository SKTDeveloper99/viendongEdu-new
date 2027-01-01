import '../services/app_session.dart';
import '../services/crm_api_service.dart';
import 'api/admissions_test_api.dart';

typedef AdmissionsRow = Map<String, dynamic>;

class AdmissionsSnapshot {
  const AdmissionsSnapshot({
    required this.season,
    required this.leads,
    required this.journeys,
    required this.advisers,
    this.latestRun,
  });
  final AdmissionsRow season;
  final List<AdmissionsRow> leads, journeys, advisers;
  final AdmissionsRow? latestRun;
}

class AdmissionsTestRepository {
  AdmissionsTestRepository() : _token = AppSession.instance.emsToken;
  final String? _token;

  void _checkSession() {
    if (_token == null ||
        _token.isEmpty ||
        _token != AppSession.instance.emsToken) {
      throw EmsException.sessionChanged();
    }
  }

  Future<AdmissionsSnapshot> load() async {
    _checkSession();
    final data = await Future.wait([
      AdmissionsTestApi.read('season'),
      AdmissionsTestApi.read('feed'),
      AdmissionsTestApi.read('journeys'),
    ]);
    _checkSession();
    final feed = data[1], flow = data[2];
    final journeys = CrmApiService.rows(flow['journeys']);
    final advisers = CrmApiService.rows(flow['counsellors']);
    final leads = CrmApiService.rows(feed['leads']);
    final runs = CrmApiService.rows(feed['runs']);
    final id = RegExp(r'^[1-9][0-9]{0,29}$');
    if (journeys.any(
          (r) =>
              !id.hasMatch('${r['id']}') ||
              !id.hasMatch('${r['cloudgo_lead_id']}'),
        ) ||
        leads.any((r) => !id.hasMatch('${r['external_id']}')) ||
        advisers.any((r) => r['id'] is! String || r['full_name'] is! String)) {
      throw EmsException('Dữ liệu tuyển sinh chưa hợp lệ.');
    }
    return AdmissionsSnapshot(
      season: data[0],
      leads: leads
          .where(
            (r) =>
                r['journey_id'] == null &&
                !journeys.any(
                  (j) => '${j['cloudgo_lead_id']}' == '${r['external_id']}',
                ),
          )
          .toList(),
      journeys: journeys,
      advisers: advisers,
      latestRun: runs.firstOrNull,
    );
  }

  Future<void> claim(String id) {
    _checkSession();
    return AdmissionsTestApi.claim(id);
  }

  Future<void> admit(String id, String system) {
    _checkSession();
    return AdmissionsTestApi.admit(id, system);
  }

  Future<void> credit(String id, String adviser) {
    _checkSession();
    return AdmissionsTestApi.credit(id, adviser);
  }
}
