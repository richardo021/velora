import 'package:money_app/accounts/account.dart';
import 'package:money_app/budgets/budget.dart';
import 'package:money_app/core/dates.dart';
import 'package:money_app/core/store.dart';
import 'package:money_app/debts/debt.dart';
import 'package:money_app/recurring/recurring.dart';
import 'package:money_app/scan/receipt.dart';
import 'package:money_app/transactions/transaction.dart';

import 'helpers.dart';

/// Mengisi semua halaman, dengan nama yang panjang dan semua keadaan yang punya
/// tampilan sendiri. [times] memperbesar semua uangnya.
void fillApp(Store store, {int times = 1}) {
  final today = store.today;
  DateTime day(int offset) => later(Period.day, today, offset);
  int account(String name, AccountKind kind, {int? target, DateTime? due}) =>
      store.saveAccount(
        Account(
          name: name,
          kind: kind,
          target: target == null ? null : target * times,
          due: due,
        ),
      );
  final bank = account('Bank Central Asia', AccountKind.bank);
  final wallet = account('GoPay', AccountKind.wallet);
  final laptop = account(
    'Laptop',
    AccountKind.saving,
    target: 18000000,
    due: DateTime(2027, 6),
  );
  final emergency = account(
    'Dana darurat',
    AccountKind.saving,
    target: 3000000,
  );
  // Satu kartu dari tiap bank yang punya gambar sendiri.
  for (final (name, balance) in [
    ('Bank Jago', 1480000),
    ('Mandiri', 7050000),
    ('SeaBank', 950000),
    ('BRI Simpedes', 4210000),
  ]) {
    store.saveAccount(
      Account(name: name, kind: AccountKind.bank),
      balance: balance * times,
    );
  }
  for (var back = 6; back >= 0; back--) {
    final first = later(Period.month, DateTime(today.year, today.month), -back);
    store
      ..earn(15200000 * times, date: first, to: bank)
      ..move(1500000 * times, bank, laptop, date: first)
      ..move(1000000 * times, bank, wallet, date: first)
      ..spend(
        2650000 * times,
        date: first,
        category: 'bills',
        from: bank,
        note: 'Cicilan motor',
      )
      ..spend(1375000 * times, date: first);
  }
  store
    ..move(3000000 * times, bank, emergency, date: day(-2))
    ..move(400000 * times, laptop, wallet, date: day(-1))
    ..spend(220000 * times, category: 'transport', from: wallet)
    ..saveTransaction(
      Transaction(
        kind: Kind.expense,
        amount: 185000 * times,
        date: today,
        fromId: bank,
        categoryId: store.categoryId('shopping'),
        method: Method.debit,
        note: 'Toko Serba Ada Makmur Sentosa',
        discount: 5000 * times,
        tax: 18000 * times,
      ),
      items: [
        ReceiptItem(
          name: 'Minyak Goreng Sawit Pouch 2 Liter',
          qty: 2.5,
          price: 60000 * times,
        ),
        ReceiptItem(name: 'Gula', price: 22000 * times),
      ],
    );

  // Masih aman, hampir habis, dan terlewati.
  for (final (period, amount, icon) in [
    (Period.month, 9000000, null),
    (Period.month, 1500000, 'food'),
    (Period.week, 120000, 'transport'),
  ]) {
    store.saveBudget(
      Budget(
        period: period,
        amount: amount * times,
        categoryId: icon == null ? null : store.categoryId(icon),
      ),
    );
  }

  final budi = store.saveDebt(
    Debt(
      person: 'Budi Santoso',
      amount: 5000000 * times,
      date: day(-40),
      due: day(2),
      note: 'Untuk biaya sekolah anak',
      accountId: store.cash,
    ),
  );
  store
    ..payDebt(
      budi,
      amount: 1250000 * times,
      date: day(-10),
      accountId: store.cash,
    )
    ..saveDebt(
      Debt(
        lent: true,
        person: 'Siti',
        amount: 750000 * times,
        date: day(-20),
        due: day(-3),
      ),
    );
  final paidOff = store.saveDebt(
    Debt(person: 'Andi', amount: 100000 * times, date: day(-30)),
  );
  store.payDebt(
    paidOff,
    amount: 100000 * times,
    date: day(-5),
    accountId: store.cash,
  );

  for (final (income, name, amount, icon, every, start) in [
    (false, 'Listrik', 1350000, 'bills', Period.month, today),
    (false, 'Uang jajan', 20000, 'other', Period.day, day(-3)),
    (true, 'Gaji', 15200000, 'salary', Period.month, DateTime(2027)),
  ]) {
    store.saveRecurring(
      Recurring(
        income: income,
        name: name,
        amount: amount * times,
        accountId: bank,
        categoryId: store.categoryId(icon, income: income),
        method: Method.transfer,
        every: every,
        start: start,
      ),
    );
  }
}
