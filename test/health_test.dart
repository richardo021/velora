import 'package:flutter_test/flutter_test.dart';
import 'package:money_app/accounts/account.dart';
import 'package:money_app/budgets/budget.dart';
import 'package:money_app/core/dates.dart';
import 'package:money_app/core/store.dart';
import 'package:money_app/debts/debt.dart';
import 'package:money_app/health/health.dart';

import 'helpers.dart';

void main() {
  late Store store;
  setUp(() => store = newStore());
  tearDown(() => store.db.close());

  DateTime day(int offset) => later(Period.day, today, offset);
  HealthCheck check(HealthTopic topic) =>
      store.healthChecks.singleWhere((c) => c.topic == topic);
  void setCash(int balance) =>
      store.saveAccount(store.account(store.cash), balance: balance);

  group('pengeluaran dibanding pemasukan bulan ini', () {
    for (final (expense, level, reason) in [
      (800000, Health.good, '80%'),
      (800001, Health.watch, '80%'),
      (1000000, Health.watch, '100%'),
      (1250000, Health.problem, 'Rp250.000 lebih banyak'),
    ]) {
      test('$expense dari 1.000.000 berarti ${level.name}', () {
        store
          ..earn(1000000)
          ..spend(expense);
        expect(check(HealthTopic.spending).level, level);
        expect(check(HealthTopic.spending).reason, contains(reason));
      });
    }

    test('belum dinilai sebelum ada pemasukan', () {
      store.spend(50000);
      expect(check(HealthTopic.spending).level, isNull);
    });

    test('dihitung dari tanggal 1 bulan ini, bukan 30 hari', () {
      store
        ..earn(1000000, date: DateTime(2026, 11, 25))
        ..spend(2000000, date: DateTime(2026, 11, 30))
        ..earn(1000000, date: DateTime(2026, 12, 1))
        ..spend(100000);
      expect(check(HealthTopic.spending).level, Health.good);
      expect(
        check(HealthTopic.spending).reason,
        'Bulan ini Anda memakai 10% dari pemasukan.',
      );
    });
  });

  group('uang cadangan', () {
    /// Rata-rata satu juta per 30 hari selama 90 hari terakhir.
    void spendMonthly() {
      for (final offset in [-89, -59, -29]) {
        store.spend(1000000, date: day(offset));
      }
    }

    for (final (balance, level, reason) in [
      (3000000, Health.good, 'sekitar 3 bulan'),
      (2999999, Health.watch, 'sekitar 2 bulan'),
      (900000, Health.watch, 'kurang dari sebulan'),
      (0, Health.problem, 'habis'),
      (12500000, Health.good, 'lebih dari setahun'),
    ]) {
      test('$balance berarti ${level.name}', () {
        spendMonthly();
        setCash(balance);
        expect(check(HealthTopic.reserve).level, level);
        expect(check(HealthTopic.reserve).reason, contains(reason));
      });
    }

    test('tabungan ikut dihitung', () {
      spendMonthly();
      setCash(1000000);
      store.saveAccount(
        const Account(
          name: 'Dana darurat',
          kind: AccountKind.saving,
          target: 5000000,
        ),
        balance: 2000000,
      );
      expect(check(HealthTopic.reserve).level, Health.good);
    });

    test('pengeluaran lebih dari 90 hari yang lalu tidak dihitung', () {
      store.spend(90000000, date: day(-90));
      spendMonthly();
      setCash(3000000);
      expect(check(HealthTopic.reserve).level, Health.good);
    });

    test('dinilai setelah ada catatan selama 30 hari', () {
      store.spend(1000000, date: day(-28));
      setCash(5000000);
      expect(check(HealthTopic.reserve).level, isNull);
      store.spend(1000000, date: day(-29));
      expect(check(HealthTopic.reserve).level, isNotNull);
    });

    test('belum dinilai tanpa pengeluaran', () {
      store.earn(1000000, date: day(-60));
      expect(check(HealthTopic.reserve).level, isNull);
    });
  });

  test('anggaran: yang paling parah yang menentukan', () {
    expect(check(HealthTopic.budgets).level, isNull);
    store
      ..saveBudget(const Budget(period: Period.month, amount: 1000000))
      ..saveBudget(
        Budget(
          period: Period.month,
          amount: 100000,
          categoryId: store.categoryId('food'),
        ),
      )
      ..spend(50000);
    expect(check(HealthTopic.budgets).level, Health.good);
    store.spend(40000);
    expect(check(HealthTopic.budgets).level, Health.watch);
    expect(check(HealthTopic.budgets).reason, contains('1 anggaran'));
    store.spend(20000);
    expect(check(HealthTopic.budgets).level, Health.problem);
  });

  test('utang: lewat jatuh tempo, lebih besar dari uangnya, atau aman', () {
    Debt debt(int amount, {DateTime? due, bool lent = false}) => Debt(
      person: 'Budi',
      amount: amount,
      date: day(-9),
      due: due,
      lent: lent,
    );
    expect(check(HealthTopic.debts).level, isNull);
    store.saveDebt(debt(500000, due: day(-1), lent: true));
    expect(check(HealthTopic.debts).level, isNull, reason: 'piutang');
    setCash(1000000);
    final small = store.saveDebt(debt(1000000, due: today));
    expect(check(HealthTopic.debts).level, Health.good);
    final big = store.saveDebt(debt(1));
    expect(check(HealthTopic.debts).level, Health.watch);
    store
      ..deleteDebt(big)
      ..deleteDebt(small)
      ..saveDebt(debt(1000, due: day(-1)));
    expect(check(HealthTopic.debts).level, Health.problem);
    expect(check(HealthTopic.debts).reason, contains('1 utang'));
  });

  group('kesimpulan', () {
    test('kosong untuk pengguna baru dan yang baru punya satu penilaian', () {
      expect(store.health, isNull);
      store
        ..earn(1000000)
        ..spend(100000);
      expect(store.health, isNull);
    });

    test('kosong bila arus uangnya belum diketahui', () {
      store
        ..saveBudget(const Budget(period: Period.month, amount: 1000000))
        ..saveDebt(Debt(person: 'Budi', amount: 1, date: today));
      setCash(5);
      expect(store.health, isNull);
    });

    test('mengikuti pemeriksaan yang paling parah', () {
      store
        ..earn(1000000)
        ..spend(100000)
        ..saveBudget(const Budget(period: Period.month, amount: 1000000));
      expect(store.health, Health.good);
      store.saveBudget(const Budget(period: Period.month, amount: 110000));
      expect(store.health, Health.watch);
      store.saveBudget(const Budget(period: Period.month, amount: 90000));
      expect(store.health, Health.problem);
    });
  });
}
