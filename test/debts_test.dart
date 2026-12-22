import 'package:flutter_test/flutter_test.dart';
import 'package:money_app/accounts/account.dart';
import 'package:money_app/core/dates.dart';
import 'package:money_app/core/preferences.dart';
import 'package:money_app/debts/debt.dart';
import 'package:money_app/debts/debts_page.dart';
import 'package:money_app/reports/report.dart';
import 'package:money_app/transactions/transaction.dart';

import 'helpers.dart';

void main() {
  Debt debt({bool lent = false, int amount = 100000, int? accountId}) => Debt(
    lent: lent,
    person: 'Budi',
    amount: amount,
    date: today,
    due: DateTime(2027, 1, 10),
    accountId: accountId,
  );

  test('meminjam menambah saldo, membayar menguranginya', () {
    final store = newStore();
    final id = store.saveDebt(debt(accountId: store.cash));
    expect(store.totalBalance, 100000);
    store.payDebt(id, amount: 30000, date: today, accountId: store.cash);
    expect(store.totalBalance, 70000);
    final left = store.debt(id);
    expect((left.paid, left.left, left.settled), (30000, 70000, false));
    store.payDebt(id, amount: 70000, date: today, accountId: store.cash);
    expect(store.debt(id).settled, isTrue);
    expect(store.totalBalance, 0);
  });

  group('yang tidak dibayar', () {
    final month = (start: DateTime(2026, 12), end: DateTime(2027));

    test('piutang yang tidak kembali menjadi pengeluaran, saldo tetap', () {
      final store = newStore()..earn(500000);
      final id = store.saveDebt(debt(lent: true, accountId: store.cash));
      store.payDebt(id, amount: 30000, date: today, accountId: store.cash);
      final worth = store.worthBefore(later(Period.day, today, 1));
      store.writeOffDebt(id);
      expect(store.totalBalance, 430000);
      expect(store.debt(id).settled, isTrue);
      expect(store.debt(id).forgiven, 70000);
      expect(store.totals(month), (income: 500000, expense: 70000));
      expect(store.worthBefore(later(Period.day, today, 1)), worth - 70000);
      expect(store.debtLeft, (owe: 0, owed: 0));
    });

    test('utang yang tidak perlu dibayar menjadi pemasukan, saldo tetap', () {
      final store = newStore();
      final id = store.saveDebt(debt(accountId: store.cash));
      store.writeOffDebt(id);
      expect(store.totalBalance, 100000);
      expect(store.debt(id).settled, isTrue);
      expect(store.totals(month), (income: 100000, expense: 0));
      expect(store.debt(id).accountId, store.cash);
    });

    test('dibatalkan dengan menghapus catatannya', () {
      final store = newStore();
      final id = store.saveDebt(debt(accountId: store.cash));
      store.writeOffDebt(id);
      store.deleteTransaction(store.debtPayments(id).single.id!);
      expect(store.debt(id).left, 100000);
      expect(store.totals(month), (income: 0, expense: 0));
    });
  });

  test('bisa disembunyikan dari beranda, dan pilihannya ikut terhapus', () {
    final store = newStore();
    final id = store.saveDebt(debt());
    expect(store.showsOnHome(id), isTrue);
    store.showOnHome(id, false);
    expect(store.showsOnHome(id), isFalse);
    store.deleteDebt(id);
    expect(store.showsOnHome(store.saveDebt(debt())), isTrue);
  });

  test('meminjamkan mengurangi saldo, dibayar kembali menambahnya', () {
    final store = newStore()..earn(500000);
    final id = store.saveDebt(debt(lent: true, accountId: store.cash));
    expect(store.totalBalance, 400000);
    store.payDebt(id, amount: 25000, date: today, accountId: store.cash);
    expect(store.totalBalance, 425000);
    expect(store.debt(id).left, 75000);
  });

  test('utang piutang tidak dihitung sebagai pemasukan atau pengeluaran', () {
    final store = newStore();
    for (final lent in [true, false]) {
      final id = store.saveDebt(debt(lent: lent, accountId: store.cash));
      store.payDebt(id, amount: 5000, date: today, accountId: store.cash);
    }
    final month = spanOf(Period.month, today);
    expect(store.totals(month), (income: 0, expense: 0));
    // Uangnya tetap keluar masuk: dipinjam atau dibayar kembali, dan
    // dipinjamkan atau dibayar.
    expect(store.moneyFlow(month), (income: 105000, expense: 105000));
  });

  test('utang lama bisa dicatat tanpa mengubah saldo', () {
    final store = newStore();
    final id = store.saveDebt(debt());
    expect(store.totalBalance, 0);
    expect(store.debt(id).accountId, isNull);
    expect(store.debtPayments(id), isEmpty);
  });

  test('mengubah jumlah atau akun utang ikut memperbaiki saldo', () {
    final store = newStore()..earn(50000);
    final id = store.saveDebt(debt(accountId: store.cash));
    store
      ..payDebt(id, amount: 20000, date: today, accountId: store.cash)
      ..saveDebt(store.debt(id).copyWith(amount: 150000));
    expect(store.totalBalance, 180000);
    expect(store.debt(id).left, 130000);
    store.saveDebt(
      Debt(
        id: id,
        person: 'Budi',
        amount: 150000,
        date: today,
        accountId: store.bank,
      ),
    );
    expect(store.account(store.cash).balance, 30000);
    expect(store.account(store.bank).balance, 150000);
    expect(store.debtPayments(id), hasLength(1));
  });

  test('utang yang ternyata tidak mengubah saldo bisa diperbaiki', () {
    final store = newStore();
    final id = store.saveDebt(debt(accountId: store.cash));
    store.saveDebt(Debt(id: id, person: 'Budi', amount: 100000, date: today));
    expect(store.totalBalance, 0);
    expect(store.debt(id).accountId, isNull);
  });

  test('tidak bisa membayar lebih dari sisanya', () {
    final store = newStore();
    final id = store.saveDebt(debt());
    expect(
      () =>
          store.payDebt(id, amount: 100001, date: today, accountId: store.cash),
      throwsArgumentError,
    );
    store.payDebt(id, amount: 60000, date: today, accountId: store.cash);
    expect(
      () =>
          store.payDebt(id, amount: 40001, date: today, accountId: store.cash),
      throwsArgumentError,
      reason: 'sisanya tinggal 40.000',
    );
    expect(
      () => store.saveDebt(store.debt(id).copyWith(amount: 50000)),
      throwsArgumentError,
      reason: 'sudah dibayar lebih banyak dari itu',
    );
    expect(store.debt(id).amount, 100000);
  });

  test('pembayaran yang salah catat bisa dihapus', () {
    final store = newStore();
    final id = store.saveDebt(debt());
    store.setBalance(store.cash, 60000);
    store.payDebt(id, amount: 60000, date: today, accountId: store.cash);
    expect(store.totalBalance, 0);
    store.deleteTransaction(store.debtPayments(id).single.id!);
    expect(store.debt(id).left, 100000);
    expect(store.totalBalance, 60000);
  });

  test('menghapus utang ikut menghapus catatan uangnya', () {
    final store = newStore();
    final id = store.saveDebt(debt(accountId: store.cash));
    store
      ..payDebt(id, amount: 60000, date: today, accountId: store.cash)
      ..deleteDebt(id);
    expect(store.debts, isEmpty);
    expect(store.totalBalance, 0);
    expect(store.recentTransactions(9), isEmpty);
  });

  test('paling cepat jatuh tempo di atas, yang tanpa tanggal di bawah', () {
    final store = newStore();
    for (final (person, due) in [
      ('Tanpa tanggal', null),
      ('Februari', DateTime(2027, 2, 1)),
      ('Lewat', DateTime(2026, 12, 1)),
    ]) {
      store.saveDebt(Debt(person: person, amount: 1, date: today, due: due));
    }
    expect(store.debts.map((d) => d.person), [
      'Lewat',
      'Februari',
      'Tanpa tanggal',
    ]);
  });

  test('jumlah yang masih harus dibayar dan diterima', () {
    final store = newStore()
      ..saveDebt(debt())
      ..saveDebt(debt(amount: 5000));
    final lent = store.saveDebt(debt(lent: true));
    store.payDebt(lent, amount: 1000, date: today, accountId: store.cash);
    expect(store.debtLeft, (owe: 105000, owed: 99000));
  });

  test('batas bayar disebut dengan kata, dalam dua bahasa', () {
    final store = newStore();
    List<String> words() => [
      for (final due in [null, 18, 19, 20, 21, 22])
        store.debtDue(
          Debt(
            person: 'Budi',
            amount: 1,
            date: today,
            due: due == null ? null : DateTime(2026, 12, due),
          ),
        ),
    ];
    expect(words(), [
      'Tanpa batas waktu',
      'Lewat 2 hari',
      'Lewat 1 hari',
      'Jatuh tempo hari ini',
      'Jatuh tempo besok',
      'Jatuh tempo 22 Des',
    ]);
    store.set('language', Language.en.name);
    expect(words(), [
      'No due date',
      '2 days overdue',
      '1 day overdue',
      'Due today',
      'Due tomorrow',
      'Due 22 Dec',
    ]);
  });
}
