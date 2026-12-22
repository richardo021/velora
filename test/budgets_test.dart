import 'package:flutter_test/flutter_test.dart';
import 'package:money_app/budgets/budget.dart';
import 'package:money_app/core/dates.dart';

import 'helpers.dart';

void main() {
  test('pemakaian dihitung untuk hari, minggu, dan bulan ini saja', () {
    final store = newStore()
      ..spend(1, date: DateTime(2026, 11, 30))
      ..spend(10, date: DateTime(2026, 12, 13))
      ..spend(100, date: DateTime(2026, 12, 14))
      ..spend(1000)
      ..earn(50000);
    for (final period in [Period.day, Period.week, Period.month]) {
      store.saveBudget(Budget(period: period, amount: 5000));
    }
    expect(
      {for (final b in store.budgets) b.period: b.used},
      {Period.month: 1110, Period.week: 1100, Period.day: 1000},
    );
  });

  test('anggaran kategori hanya menghitung kategorinya', () {
    final store = newStore();
    store
      ..saveBudget(
        Budget(
          categoryId: store.categoryId('food'),
          period: Period.month,
          amount: 100000,
        ),
      )
      ..spend(30000)
      ..spend(99000, category: 'transport');
    final budget = store.budgets.single;
    expect((budget.used, budget.left), (30000, 70000));
  });

  test('yang dipindahkan antar akun tidak memakai anggaran', () {
    final store = newStore();
    store
      ..saveBudget(const Budget(period: Period.month, amount: 100))
      ..move(100, store.cash, store.bank);
    expect(store.budgets.single.used, 0);
  });

  test('tingkat pemakaian berubah di 80% dan setelah melewati batas', () {
    BudgetLevel level(int used) =>
        Budget(period: Period.month, amount: 1000, used: used).level;
    expect(level(799), BudgetLevel.ok);
    expect(level(800), BudgetLevel.near);
    expect(level(1000), BudgetLevel.near);
    expect(level(1001), BudgetLevel.over);
  });

  test('peringatan hanya muncul saat batasnya terlewati', () {
    final store = newStore()
      ..saveBudget(const Budget(period: Period.month, amount: 100000));
    List<BudgetLevel> after(int amount) => [
      for (final b in store.budgetsCrossedBy(() => store.spend(amount)))
        b.level,
    ];
    expect(after(70000), isEmpty);
    expect(after(15000), [BudgetLevel.near]);
    expect(after(5000), isEmpty);
    expect(after(20000), [BudgetLevel.over]);
    expect(after(20000), isEmpty);
  });

  test('menyimpan anggaran yang sama menggantinya, bukan menambah', () {
    final store = newStore()
      ..saveBudget(const Budget(period: Period.month, amount: 1000))
      ..saveBudget(const Budget(period: Period.month, amount: 2000));
    expect(store.budgets.single.amount, 2000);

    store.saveBudget(const Budget(period: Period.week, amount: 50));
    final week = store.budgets.last;
    store.saveBudget(Budget(id: week.id, period: Period.month, amount: 3000));
    expect(store.budgets.single.amount, 3000);
    store.deleteBudget(store.budgets.single.id!);
    expect(store.budgets, isEmpty);
  });

  test('sisa dibagi rata untuk hari yang tersisa, termasuk hari ini', () {
    // 20 sampai 31 Desember adalah 12 hari.
    final store = newStore()
      ..saveBudget(const Budget(period: Period.month, amount: 130000))
      ..spend(10000);
    expect(store.budgets.single.perDay, 10000);
    store.spend(500000);
    expect(store.budgets.single.perDay, 0);
  });

  group('sisa anggaran di Beranda', () {
    test('memakai anggaran semua pengeluaran bila ada', () {
      final store = newStore();
      store
        ..saveBudget(const Budget(period: Period.week, amount: 7))
        ..saveBudget(
          Budget(
            categoryId: store.categoryId('food'),
            period: Period.month,
            amount: 100,
          ),
        )
        ..saveBudget(const Budget(period: Period.month, amount: 1000));
      expect(store.mainBudget!.amount, 1000);
    });

    test('bila tidak, menjumlahkan anggaran tiap kategori', () {
      final store = newStore();
      for (final category in ['food', 'transport']) {
        store.saveBudget(
          Budget(
            categoryId: store.categoryId(category),
            period: Period.month,
            amount: 100,
          ),
        );
      }
      store
        ..spend(30)
        ..spend(99, category: 'bills');
      final main = store.mainBudget!;
      expect((main.amount, main.used, main.period), (200, 30, Period.month));
    });

    test('kosong bila belum ada anggaran', () {
      expect(newStore().mainBudget, isNull);
    });
  });
}
