import 'package:flutter_test/flutter_test.dart';
import 'package:money_app/accounts/account.dart';
import 'package:money_app/core/dates.dart';
import 'package:money_app/scan/receipt.dart';
import 'package:money_app/transactions/transaction.dart';
import 'package:sqlite3/sqlite3.dart';

import 'helpers.dart';

void main() {
  test('terbaru di atas, yang dicatat belakangan menang di hari yang sama', () {
    final store = newStore()
      ..spend(1, date: DateTime(2026, 11, 5), note: 'Lama')
      ..spend(1, note: 'Pagi')
      ..spend(1, note: 'Siang');
    expect(store.recentTransactions(2).map((t) => t.note), ['Siang', 'Pagi']);
    expect(store.transactions(spanOf(Period.year, today)).map((t) => t.note), [
      'Siang',
      'Pagi',
      'Lama',
    ]);
  });

  test('rincian barang ikut tersimpan, terganti, dan terhapus', () {
    final store = newStore();
    final id = store.saveTransaction(
      Transaction(
        kind: Kind.expense,
        amount: 16000,
        date: today,
        fromId: store.cash,
        categoryId: store.categoryId('shopping'),
        method: Method.qris,
        note: 'Indomaret',
        discount: 300,
        tax: 10,
      ),
      items: const [
        ReceiptItem(name: 'Indomie', qty: 3, price: 3100),
        ReceiptItem(name: 'Telur', qty: 0.532, price: 28000),
      ],
    );
    final saved = store.transaction(id);
    expect((saved.discount, saved.tax, saved.method), (300, 10, Method.qris));
    expect(store.items(id).map((i) => (i.name, i.qty, i.price)), [
      ('Indomie', 3.0, 3100),
      ('Telur', 0.532, 28000),
    ]);

    store.saveTransaction(
      Transaction(
        id: id,
        kind: Kind.expense,
        amount: 9300,
        date: today,
        fromId: store.cash,
        categoryId: store.categoryId('shopping'),
        discount: 5,
        tax: 7,
      ),
      items: const [ReceiptItem(name: 'Indomie', qty: 3, price: 3100)],
    );
    final changed = store.transaction(id);
    expect((changed.amount, changed.discount, changed.tax), (9300, 5, 7));
    expect(store.items(id), hasLength(1));
    expect(store.recentTransactions(9), hasLength(1));

    store.deleteTransaction(id);
    expect(store.recentTransactions(9), isEmpty);
    expect(store.db.select('SELECT * FROM items'), isEmpty);
  });

  test('menyimpan tanpa menyebut barang tidak menghapus rinciannya', () {
    final store = newStore();
    final id = store.saveTransaction(
      Transaction(
        kind: Kind.expense,
        amount: 100,
        date: today,
        fromId: store.cash,
        categoryId: store.categoryId('food'),
      ),
      items: const [ReceiptItem(name: 'Roti', price: 100)],
    );
    store.saveTransaction(store.transaction(id).copyWith(note: 'Toko'));
    expect(store.items(id).single.name, 'Roti');
  });

  test('menghapus atau mengubah transaksi mengembalikan saldo', () {
    final store = newStore()..earn(50000);
    final id = store.spend(30000);
    store.saveTransaction(store.transaction(id).copyWith(amount: 20000));
    expect(store.accounts.single.balance, 30000);
    store.deleteTransaction(id);
    expect(store.accounts.single.balance, 50000);
  });

  test('jumlah sebulan tidak tercampur bulan atau tahun lain', () {
    final store = newStore()
      ..spend(100, date: DateTime(2026, 12, 1))
      ..spend(20, date: DateTime(2026, 12, 31))
      ..spend(3, date: DateTime(2026, 11, 30))
      ..spend(4, date: DateTime(2025, 12, 1))
      ..earn(7, date: DateTime(2026, 12, 2));
    expect(store.totals(spanOf(Period.month, today)), (
      income: 7,
      expense: 120,
    ));
  });

  test('catatan yang tidak masuk akal ditolak penyimpanan', () {
    final store = newStore();
    for (final wrong in [
      Transaction(
        kind: Kind.transfer,
        amount: 10,
        date: today,
        fromId: store.cash,
        toId: store.cash,
      ),
      Transaction(
        kind: Kind.expense,
        amount: 0,
        date: today,
        fromId: store.cash,
        categoryId: store.categoryId('food'),
      ),
      Transaction(kind: Kind.expense, amount: 10, date: today),
    ]) {
      expect(
        () => store.saveTransaction(wrong),
        throwsA(isA<SqliteException>()),
      );
    }
    expect(store.recentTransactions(9), isEmpty);
  });

  test('tabungan yang baru diambil tidak ditawarkan sebagai asal transfer', () {
    final store = newStore();
    final bank = store.bank;
    final goal = store.saveAccount(
      const Account(name: 'Laptop', kind: AccountKind.saving, target: 900000),
    );
    store
      ..move(500000, bank, goal)
      ..move(100000, goal, store.cash);
    expect(store.lastUsed(Kind.transfer).accountId, bank);
  });

  test('akun dan cara bayar terakhir dipakai lagi sebagai pilihan awal', () {
    final store = newStore();
    expect(store.lastUsed(Kind.expense), (
      accountId: store.cash,
      method: Method.cash,
    ));
    final bank = store.bank;
    store.saveTransaction(
      Transaction(
        kind: Kind.expense,
        amount: 10,
        date: DateTime(2020),
        fromId: bank,
        categoryId: store.categoryId('food'),
        method: Method.qris,
      ),
    );
    expect(store.lastUsed(Kind.expense), (
      accountId: bank,
      method: Method.qris,
    ));
    // Pemasukan punya kebiasaannya sendiri.
    expect(store.lastUsed(Kind.income).accountId, store.cash);
  });

  test('cara bayar yang umum menurut akun dan arah uangnya', () {
    Method usual(AccountKind account, Kind kind) =>
        Method.usualFor(account, kind);
    expect(usual(AccountKind.cash, Kind.expense), Method.cash);
    expect(usual(AccountKind.wallet, Kind.expense), Method.wallet);
    expect(usual(AccountKind.bank, Kind.expense), Method.debit);
    expect(usual(AccountKind.bank, Kind.income), Method.transfer);
  });

  test('akun terakhir yang sudah dihapus tidak ditawarkan', () {
    final store = newStore();
    final bank = store.bank;
    store
      ..earn(10, to: bank)
      ..spend(10, from: bank)
      ..deleteAccount(bank);
    expect(store.lastUsed(Kind.expense).accountId, store.cash);
  });
}
