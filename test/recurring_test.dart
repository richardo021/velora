import 'package:flutter_test/flutter_test.dart';
import 'package:money_app/accounts/account.dart';
import 'package:money_app/core/dates.dart';
import 'package:money_app/core/store.dart';
import 'package:money_app/core/preferences.dart';
import 'package:money_app/debts/debt.dart';
import 'package:money_app/recurring/recurring.dart';
import 'package:money_app/recurring/reminders.dart';
import 'package:money_app/transactions/transaction.dart';

import 'helpers.dart';

void main() {
  late Store store;
  setUp(() => store = newStore());

  Recurring bill({
    String name = 'Listrik',
    Period every = Period.month,
    DateTime? start,
  }) => Recurring(
    name: name,
    amount: 350000,
    accountId: store.cash,
    categoryId: store.categoryId('bills'),
    every: every,
    start: start ?? today,
  );

  Transaction from(Recurring r) => r.toTransaction(today);

  test('mencatat satu kali memindahkan jadwal ke bulan berikutnya', () {
    store.saveRecurring(bill(start: DateTime(2026, 12, 18)));
    final listrik = store.recurring.single;
    store.recordRecurring(listrik, from(listrik).copyWith(amount: 400000));
    expect(store.recentTransactions(5).single.amount, 400000);
    expect(store.recentTransactions(5).single.kind, Kind.expense);
    expect(store.recurring.single.next, DateTime(2027, 1, 18));
    expect(store.recurring.single.amount, 350000);
  });

  test('melewati jadwal tidak mencatat apa pun', () {
    store.saveRecurring(bill());
    store.skipRecurring(store.recurring.single);
    expect(store.recentTransactions(5), isEmpty);
    expect(store.recurring.single.next, DateTime(2027, 1, 20));
  });

  test('jadwal yang terlewat terhitung semua, sampai hari ini', () {
    expect(
      bill(every: Period.day, start: DateTime(2026, 12, 17)).missed(today),
      4,
    );
    expect(bill(start: DateTime(2026, 10, 31)).missed(today), 2);
    expect(bill().missed(today), 1);
    expect(bill(start: DateTime(2026, 12, 21)).missed(today), 0);
  });

  test('beberapa jadwal bisa dilewati sekaligus, lalu dibatalkan', () {
    store.saveRecurring(bill(every: Period.day, start: DateTime(2026, 12, 17)));
    final before = store.recurring.single;
    store.skipRecurring(before, before.missed(today));
    expect(store.recurring.single.next, DateTime(2026, 12, 21));
    expect(store.dueRecurring, isEmpty);
    store.saveRecurring(before);
    expect(store.recurring.single.next, DateTime(2026, 12, 17));
  });

  test('tanggal 31 kembali ke 31 setelah bulan yang pendek', () {
    store.saveRecurring(bill(start: DateTime(2026, 10, 31)));
    final dates = <DateTime>[];
    for (var i = 0; i < 5; i++) {
      dates.add(store.recurring.single.next);
      store.skipRecurring(store.recurring.single);
    }
    expect(dates, [
      DateTime(2026, 10, 31),
      DateTime(2026, 11, 30),
      DateTime(2026, 12, 31),
      DateTime(2027, 1, 31),
      DateTime(2027, 2, 28),
    ]);
  });

  test('mengubah jumlah tidak menggeser jadwal', () {
    store.saveRecurring(bill(start: DateTime(2026, 10, 31)));
    store.skipRecurring(store.recurring.single);
    store.saveRecurring(store.recurring.single.copyWith(amount: 1));
    expect(store.recurring.single.next, DateTime(2026, 11, 30));
    store.skipRecurring(store.recurring.single);
    expect(store.recurring.single.next, DateTime(2026, 12, 31));
  });

  test('mengubah tanggal memulai jadwal dari tanggal itu', () {
    store.saveRecurring(bill(start: DateTime(2026, 10, 31)));
    store.skipRecurring(store.recurring.single);
    store.saveRecurring(
      store.recurring.single.copyWith(start: DateTime(2027, 1, 5), count: 0),
    );
    expect(store.recurring.single.next, DateTime(2027, 1, 5));
    store.skipRecurring(store.recurring.single);
    expect(store.recurring.single.next, DateTime(2027, 2, 5));
  });

  test('yang sudah waktunya muncul sampai dicatat, terlama di atas', () {
    store
      ..saveRecurring(bill(name: 'Nanti', start: DateTime(2026, 12, 21)))
      ..saveRecurring(bill(name: 'Hari ini'))
      ..saveRecurring(bill(name: 'Lupa', start: DateTime(2026, 11, 2)));
    expect(store.dueRecurring.map((r) => r.name), ['Lupa', 'Hari ini']);
    store.skipRecurring(store.dueRecurring.first);
    expect(store.dueRecurring.map((r) => r.next), [
      DateTime(2026, 12, 2),
      today,
    ]);
  });

  test('pemasukan rutin masuk ke akunnya', () {
    store.saveRecurring(
      Recurring(
        income: true,
        name: 'Gaji',
        amount: 5000000,
        accountId: store.cash,
        categoryId: store.categoryId('salary', income: true),
        every: Period.month,
        start: today,
      ),
    );
    final salary = store.recurring.single;
    store.recordRecurring(salary, from(salary));
    expect(store.totalBalance, 5000000);
  });

  test('dihapus tanpa menghapus yang sudah dicatat', () {
    store.saveRecurring(bill());
    final listrik = store.recurring.single;
    store
      ..recordRecurring(listrik, from(listrik))
      ..deleteRecurring(listrik.id!);
    expect(store.recurring, isEmpty);
    expect(store.recentTransactions(5), hasLength(1));
  });

  group('pengingat', () {
    test('tiga jadwal berikutnya, jam 9 pagi', () {
      store.saveRecurring(bill(start: DateTime(2026, 12, 25)));
      expect(store.reminders.map((r) => r.at), [
        DateTime(2026, 12, 25, 9),
        DateTime(2027, 1, 25, 9),
        DateTime(2027, 2, 25, 9),
      ]);
      expect(store.reminders.first.title, contains('Listrik'));
      expect(store.reminders.first.body, contains('Rp350.000'));
    });

    test('jam yang sudah lewat tidak dijadwalkan', () {
      store.saveRecurring(bill());
      expect(store.reminders.first.at, DateTime(2027, 1, 20, 9));
    });

    test('utang dan piutang yang belum lunas ikut diingatkan', () {
      final due = DateTime(2026, 12, 28);
      store
        ..saveDebt(Debt(person: 'Budi', amount: 100, date: today, due: due))
        ..saveDebt(
          Debt(lent: true, person: 'Ani', amount: 100, date: today, due: due),
        )
        ..saveDebt(Debt(person: 'Tanpa', amount: 100, date: today));
      expect(
        {for (final r in store.reminders) r.at},
        {DateTime(2026, 12, 28, 9)},
      );
      expect(store.reminders.map((r) => r.title), [
        contains('Budi'),
        contains('Ani'),
      ]);
      for (final debt in store.debts) {
        store.payDebt(
          debt.id!,
          amount: 100,
          date: today,
          accountId: store.cash,
        );
      }
      expect(store.reminders, isEmpty);
    });

    test('ditulis dalam bahasa yang dipilih', () {
      store
        ..saveRecurring(bill(start: DateTime(2026, 12, 25)))
        ..set('language', Language.en.name);
      expect(store.reminders.first.body, contains('Tap to record'));
    });
  });
}
