import 'package:flutter_test/flutter_test.dart';
import 'package:viendongedu2_flutter/core/network/ems_exception.dart';
import 'package:viendongedu2_flutter/data/change_password_repository.dart';
import 'package:viendongedu2_flutter/features/change_password/change_password_view_model.dart';

class _FakeRepo extends ChangePasswordRepository {
  Future<void> Function(String, String) onChange;
  int signOuts = 0;
  _FakeRepo(this.onChange);

  @override
  bool get isStudent => true;
  @override
  String? get mssv => 'TEST2600001';
  @override
  String get homeRoute => '/home';

  @override
  Future<void> change({required String current, required String next}) =>
      onChange(current, next);

  @override
  Future<void> signOut() async => signOuts++;
}

void main() {
  test(
    'a successful change passes both passwords on and clears the error',
    () async {
      String? seen;
      final vm = ChangePasswordViewModel(
        _FakeRepo((c, n) async => seen = '$c>$n'),
      );
      expect(await vm.submit(current: 'old', next: 'new'), isTrue);
      expect(seen, 'old>new');
      expect(vm.loading, isFalse);
      expect(vm.error, isNull);
    },
  );

  test('a server refusal keeps its own message', () async {
    final vm = ChangePasswordViewModel(
      _FakeRepo(
        (_, _) async => throw EmsException('Mật khẩu hiện tại không đúng.'),
      ),
    );
    expect(await vm.submit(current: 'x', next: 'y'), isFalse);
    expect(vm.error, 'Mật khẩu hiện tại không đúng.');
    expect(vm.loading, isFalse);
  });

  test('any other failure gets the generic connection message', () async {
    final vm = ChangePasswordViewModel(_FakeRepo((_, _) async => throw 'boom'));
    expect(await vm.submit(current: 'x', next: 'y'), isFalse);
    expect(vm.error, 'Không kết nối được máy chủ. Vui lòng thử lại.');
  });

  test(
    'loading is on while the request runs, and a new try clears the error',
    () async {
      var fail = true;
      final vm = ChangePasswordViewModel(
        _FakeRepo((_, _) async {
          if (fail) throw EmsException('Lỗi');
        }),
      );
      await vm.submit(current: 'a', next: 'b');
      expect(vm.error, 'Lỗi');
      fail = false;
      final states = <bool>[];
      vm.addListener(() => states.add(vm.loading));
      await vm.submit(current: 'a', next: 'b');
      expect(states, [true, false]);
      expect(vm.error, isNull);
    },
  );

  test('sign out leaves the button disabled', () async {
    final repo = _FakeRepo((_, _) async {});
    final vm = ChangePasswordViewModel(repo);
    await vm.signOut();
    expect(repo.signOuts, 1);
    expect(vm.loading, isTrue);
  });

  test('a late answer after dispose does not notify', () async {
    final vm = ChangePasswordViewModel(_FakeRepo((_, _) async {}));
    final f = vm.submit(current: 'a', next: 'b');
    vm.dispose();
    await f;
  });
}
