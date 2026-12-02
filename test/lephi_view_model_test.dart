import 'package:flutter_test/flutter_test.dart';
import 'package:viendongedu2_flutter/core/network/ems_exception.dart';
import 'package:viendongedu2_flutter/data/lephi_repository.dart';
import 'package:viendongedu2_flutter/features/lephi/lephi_view_model.dart';
import 'package:viendongedu2_flutter/models/crm_money_fees.dart';

class _FakeRepo extends LePhiRepository {
  Future<CrmFeesResponse> Function() onFees;
  _FakeRepo(this.onFees);

  @override
  Future<CrmFeesResponse> fees() => onFees();
}

void main() {
  test('loads the fees exactly as the repository returns them', () async {
    final vm = LePhiViewModel(
      _FakeRepo(
        () async => const CrmFeesResponse(
          totals: CrmFeeTotals(lePhiKhac: -125000),
          items: [CrmFeeItem(soTien: -125000, loaiPhieuThu: 'Thử')],
        ),
      ),
    );
    expect(vm.loading, isTrue);
    await vm.load();
    expect(vm.loading, isFalse);
    expect(vm.error, isNull);
    expect(vm.data!.totals.lePhiKhac, -125000);
    expect(vm.data!.items.single.soTien, -125000);
  });

  test('a failure becomes a message; reload clears it', () async {
    var fail = true;
    final vm = LePhiViewModel(
      _FakeRepo(() async {
        if (fail) throw EmsException('Lỗi thử nghiệm');
        return const CrmFeesResponse(totals: CrmFeeTotals());
      }),
    );
    await vm.load();
    expect(vm.error, 'Lỗi thử nghiệm');
    expect(vm.loading, isFalse);
    fail = false;
    await vm.load();
    expect(vm.error, isNull);
    expect(vm.data, isNotNull);
  });

  test('an unexpected exception gets the generic message', () async {
    final vm = LePhiViewModel(_FakeRepo(() async => throw 'boom'));
    await vm.load();
    expect(vm.error, 'Không đọc được dữ liệu. Vui lòng thử lại.');
  });

  test('a 401 sets the auth flag and keeps loading on, no message', () async {
    final vm = LePhiViewModel(
      _FakeRepo(() async => throw EmsException('x', statusCode: 401)),
    );
    await vm.load();
    expect(vm.authError, isNotNull);
    expect(vm.loading, isTrue);
    expect(vm.error, isNull);
  });

  test('an answer after dispose does not notify', () async {
    final vm = LePhiViewModel(
      _FakeRepo(() async => const CrmFeesResponse(totals: CrmFeeTotals())),
    );
    final f = vm.load();
    vm.dispose();
    await f;
  });
}
