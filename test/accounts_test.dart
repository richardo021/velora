import 'package:flutter_test/flutter_test.dart';
import 'package:money_app/accounts/account.dart';
import 'package:money_app/accounts/brand.dart';
import 'package:money_app/core/dates.dart';
import 'package:money_app/core/preferences.dart';
import 'package:money_app/core/store.dart';
import 'package:money_app/recurring/recurring.dart';
import 'package:money_app/transactions/transaction.dart';

import 'helpers.dart';

void main() {
  test('pengguna baru langsung punya akun Uang Tunai', () {
    final store = newStore();
    expect(store.accountName(store.accounts.single), 'Uang Tunai');
    store.set('language', Language.en.name);
    expect(store.accountName(store.accounts.single), 'Cash');
  });

  test('saldo dihitung dari saldo awal, uang masuk, dan uang keluar', () {
    final store = newStore();
    final bank = store.saveAccount(
      const Account(name: 'BCA', kind: AccountKind.bank),
      balance: 1000000,
    );
    store
      ..earn(500000, to: bank)
      ..spend(200000, from: bank)
      ..move(300000, bank, store.cash)
      ..spend(50000);
    expect(store.account(bank).balance, 1000000);
    expect(store.account(store.cash).balance, 250000);
    expect(store.totalBalance, 1250000);
  });

  test('transfer tidak dihitung sebagai pemasukan atau pengeluaran', () {
    final store = newStore();
    final bank = store.bank;
    store.saveAccount(store.account(bank), balance: 500000);
    store.move(300000, bank, store.cash);
    expect(store.totalBalance, 500000);
    expect(store.totals(spanOf(Period.month, today)), (income: 0, expense: 0));
  });

  test('mengubah saldo sekarang tidak menyentuh riwayat', () {
    final store = newStore()..spend(50000);
    final cash = store.accounts.single;
    // Yang keluar lebih banyak dari yang tercatat: tidak pernah minus.
    expect(cash.balance, 0);
    expect(store.totalBalance, 0);
    store.saveAccount(cash.copyWith(name: 'Dompet'), balance: 125000);
    expect(store.accounts.single.balance, 125000);
    expect(store.accounts.single.name, 'Dompet');
    expect(store.recentTransactions(5).single.amount, 50000);
    store.spend(25000);
    expect(store.accounts.single.balance, 100000);
  });

  test('saldo yang kurang tidak disembunyikan, jadi uang yang masuk '
      'sesudahnya selalu menambah saldo', () {
    final store = newStore()..spend(50000);
    expect(store.totalBalance, 0);
    store.earn(30000);
    expect(store.account(store.cash).balance, 30000);
    expect(store.totalBalance, 30000);
  });

  test('saldo minus dari versi sebelumnya dibereskan saat dibuka', () {
    final old = newStore();
    // Tanpa Store.write, seperti catatan dari versi sebelumnya.
    old.db.execute(
      'INSERT INTO transactions(kind, amount, date, from_id, category_id, '
      "method, note, discount, tax) VALUES ('expense', 50000, '2026-12-20', "
      "?, ?, 'cash', '', 0, 0)",
      [old.cash, old.categoryId('food')],
    );
    final store = Store(old.db, now: old.now)..earn(30000);
    expect(store.totalBalance, 30000);
  });

  test('uang yang bisa dipakai, termasuk dari catatan yang sedang diubah', () {
    final store = newStore();
    final bank = store.bank;
    store.earn(300000, to: bank);
    final spent = store.spend(100000, from: bank);
    expect(store.moneyIn(bank), 200000);
    expect(store.moneyIn(bank, except: spent), 300000);
    expect(store.moneyIn(store.cash), 0);
  });

  test('gambar kartu dikenali dari nama akunnya', () {
    Brand? brand(String name, [AccountKind kind = AccountKind.bank]) =>
        Brand.of(Account(name: name, kind: kind));
    expect(brand('GoPay', AccountKind.wallet), Brand.gopay);
    expect(brand('go-pay belanja', AccountKind.wallet), Brand.gopay);
    expect(brand('Bank Jago'), Brand.jago);
    expect(brand('Tabungan MANDIRI'), Brand.mandiri);
    expect(brand('Sea Bank'), Brand.seabank);
    expect(brand('BRI'), Brand.bri);
    for (final brand in Brand.values) {
      expect(Brand.of(Account(name: brand.title, kind: brand.kind)), brand);
    }
    // Kata lain yang kebetulan mirip, dan uang tunai untuk usaha sendiri.
    expect(brand('Briket'), isNull);
    expect(brand('Jagoan'), isNull);
    expect(brand('BCA'), isNull);
    expect(brand('Usaha mandiri', AccountKind.cash), isNull);
  });

  group('menghapus akun', () {
    test('yang belum pernah dipakai langsung hilang', () {
      final store = newStore();
      final bank = store.bank;
      expect(store.deleteAccount(bank), isNull);
      expect(store.accounts, hasLength(1));
      expect(store.allAccounts.containsKey(bank), isFalse);
    });

    test('yang sudah dipakai tetap punya nama di riwayat', () {
      final store = newStore();
      final bank = store.bank;
      store
        ..earn(5000, to: bank)
        ..spend(5000, from: bank);
      expect(store.deleteAccount(bank), isNull);
      expect(store.accounts.map((a) => a.id), isNot(contains(bank)));
      expect(store.allAccounts[bank]!.name, 'BCA');
      expect(store.totals(spanOf(Period.month, today)), (
        income: 5000,
        expense: 5000,
      ));
    });

    test('yang hanya pernah dipakai membayar juga tetap punya nama', () {
      final store = newStore();
      final bank = store.saveAccount(
        const Account(name: 'BCA', kind: AccountKind.bank),
        balance: 5000,
      );
      store.spend(5000, from: bank);
      expect(store.deleteAccount(bank), isNull);
      expect(store.allAccounts[bank]!.name, 'BCA');
    });

    test('muncul lagi bila transaksi lamanya diubah dan ada uang di sana', () {
      final store = newStore();
      final bank = store.bank;
      store.earn(5000, to: bank);
      final spent = store.spend(5000, from: bank);
      store
        ..deleteAccount(bank)
        ..deleteTransaction(spent);
      expect(store.accounts.map((a) => a.id), contains(bank));
      expect(store.totalBalance, 5000);
    });

    test('ditolak selama masih ada uangnya', () {
      final store = newStore();
      final bank = store.bank;
      store.earn(5000, to: bank);
      expect(store.deleteAccount(bank), AccountProblem.hasMoney);
      expect(store.accounts, hasLength(2));
    });

    test('uangnya pindah', () {
      final store = newStore();
      final bank = store.saveAccount(
        const Account(name: 'BCA', kind: AccountKind.bank),
        balance: 5000,
      );
      expect(store.deleteAccount(bank, moveTo: store.cash), isNull);
      expect(store.accounts.single.balance, 5000);
      expect(store.totalBalance, 5000);
      // Berpindah, bukan pemasukan atau pengeluaran.
      final moved = store.recentTransactions(5).single;
      expect((moved.kind, moved.amount), (Kind.transfer, 5000));
    });

    test('yang catatannya kurang langsung bisa dihapus, tanpa mengurangi akun '
        'lain', () {
      final store = newStore()..earn(1000);
      final bank = store.bank;
      store.spend(5000, from: bank);
      expect(store.needsNewHome(bank), isFalse);
      expect(store.deleteAccount(bank), isNull);
      expect(store.accounts.single.id, store.cash);
      expect(store.totalBalance, 1000);
    });

    test('ditolak selama dipakai transaksi rutin', () {
      final store = newStore();
      final bank = store.bank;
      store.saveRecurring(
        Recurring(
          name: 'Listrik',
          amount: 100,
          accountId: bank,
          categoryId: store.categoryId('bills'),
          every: Period.month,
          start: today,
        ),
      );
      expect(store.deleteAccount(bank), AccountProblem.usedByRecurring);
    });

    test('ditolak bila itu satu-satunya akun', () {
      final store = newStore();
      expect(store.deleteAccount(store.cash), AccountProblem.lastOne);
    });
  });
}
