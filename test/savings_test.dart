import 'package:flutter_test/flutter_test.dart';
import 'package:money_app/accounts/account.dart';
import 'package:money_app/core/dates.dart';
import 'package:money_app/savings/goal.dart';
import 'package:money_app/transactions/transaction.dart';

import 'helpers.dart';

void main() {
  Account laptop({int balance = 0, DateTime? due}) => Account(
    name: 'Laptop',
    kind: AccountKind.saving,
    target: 10000000,
    due: due,
    balance: balance,
  );

  test('menabung memindahkan uang, bukan mengeluarkannya', () {
    final store = newStore()..earn(5000000);
    final goal = store.saveAccount(laptop());
    store.move(2000000, store.cash, goal);
    expect(store.goals.single.balance, 2000000);
    expect(store.goals.single.progress, 0.2);
    // Saldo semua akun tidak memuat uang yang sudah disisihkan.
    expect(store.totalBalance, 3000000);
    expect(store.totals(spanOf(Period.month, today)).expense, 0);
    store.move(500000, goal, store.cash);
    expect(store.goals.single.balance, 1500000);
  });

  test('tabungan tidak ikut di daftar akun', () {
    final store = newStore()..saveAccount(laptop());
    expect(store.accounts, hasLength(1));
    expect(store.goals.single.name, 'Laptop');
  });

  test('uang yang sudah terkumpul sebelumnya bisa langsung diisi', () {
    final store = newStore()..saveAccount(laptop(), balance: 4000000);
    expect(store.goals.single.balance, 4000000);
  });

  test('kemajuan tidak lebih dari penuh dan tidak kurang dari kosong', () {
    expect(laptop(balance: 12000000).progress, 1);
    expect(laptop(balance: 12000000).reached, isTrue);
    expect(laptop(balance: -5).progress, 0);
  });

  test('perlu ditabung tiap bulan supaya tercapai tepat waktu', () {
    int? needed(Account goal) => goal.neededPerMonth(today);
    expect(needed(laptop()), isNull, reason: 'tanpa tanggal');
    expect(needed(laptop(due: DateTime(2027, 4, 1))), 2500000);
    expect(
      needed(laptop(due: DateTime(2027, 3, 1))),
      3333334,
      reason: 'dibulatkan ke atas',
    );
    expect(needed(laptop(due: DateTime(2026, 12, 31))), 10000000);
    expect(needed(laptop(due: today)), 10000000);
    expect(
      needed(laptop(due: DateTime(2026, 12, 19))),
      isNull,
      reason: 'sudah lewat',
    );
    expect(
      needed(laptop(due: DateTime(2027, 4, 1), balance: 10000000)),
      isNull,
      reason: 'sudah tercapai',
    );
  });

  test('tabungan yang masih berisi tidak bisa dihapus', () {
    final store = newStore();
    final goal = store.saveAccount(laptop());
    store.move(100, store.cash, goal);
    expect(store.deleteAccount(goal), AccountProblem.hasMoney);
    store.move(100, goal, store.cash);
    expect(store.deleteAccount(goal), isNull);
    expect(store.goals, isEmpty);
  });
}
