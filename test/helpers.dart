import 'package:money_app/accounts/account.dart';
import 'package:money_app/core/store.dart';
import 'package:money_app/transactions/category.dart';
import 'package:money_app/transactions/transaction.dart';
import 'package:sqlite3/sqlite3.dart';

/// Hari Minggu, jadi minggu ini adalah 14 sampai 20 Desember 2026.
final today = DateTime(2026, 12, 20);

Store newStore({DateTime Function()? now}) => Store(
  sqlite3.openInMemory(),
  now: now ?? () => DateTime(2026, 12, 20, 14, 30),
);

/// Cara singkat mengisi catatan di dalam tes.
extension Quick on Store {
  int get cash => accounts.first.id!;

  /// Saldo [id] menjadi [amount], seperti saat pengguna menyamakannya.
  void setBalance(int id, int amount) =>
      saveAccount(account(id), balance: amount);

  int get bank =>
      accounts.where((a) => a.kind == AccountKind.bank).firstOrNull?.id ??
      saveAccount(const Account(name: 'BCA', kind: AccountKind.bank));

  int categoryId(String icon, {bool income = false}) =>
      categories(income: income).firstWhere((c) => c.icon == icon).id!;

  int spend(
    int amount, {
    DateTime? date,
    String category = 'food',
    int? from,
    String note = '',
  }) => saveTransaction(
    Transaction(
      kind: Kind.expense,
      amount: amount,
      date: date ?? today,
      fromId: from ?? cash,
      categoryId: categoryId(category),
      note: note,
    ),
  );

  int earn(
    int amount, {
    DateTime? date,
    String category = 'salary',
    int? to,
    String note = '',
  }) => saveTransaction(
    Transaction(
      kind: Kind.income,
      amount: amount,
      date: date ?? today,
      toId: to ?? cash,
      categoryId: categoryId(category, income: true),
      note: note,
    ),
  );

  int move(int amount, int from, int to, {DateTime? date}) => saveTransaction(
    Transaction(
      kind: Kind.transfer,
      amount: amount,
      date: date ?? today,
      fromId: from,
      toId: to,
    ),
  );
}

/// Mengembalikan bentuk catatan ke versi 1 aplikasi ini.
void toVersion1(Database db) => db
  ..execute('PRAGMA foreign_keys = OFF')
  ..execute('''
CREATE TABLE old_transactions(
  id INTEGER PRIMARY KEY,
  kind TEXT NOT NULL,
  amount INTEGER NOT NULL CHECK (amount > 0),
  date TEXT NOT NULL CHECK (date LIKE '____-__-__'),
  from_id INTEGER REFERENCES accounts(id),
  to_id INTEGER REFERENCES accounts(id),
  category_id INTEGER REFERENCES categories(id),
  debt_id INTEGER REFERENCES debts(id) ON DELETE CASCADE,
  method TEXT NOT NULL,
  note TEXT NOT NULL,
  discount INTEGER NOT NULL,
  tax INTEGER NOT NULL,
  CHECK (CASE kind
    WHEN 'expense' THEN from_id IS NOT NULL AND to_id IS NULL
      AND category_id IS NOT NULL AND debt_id IS NULL
    WHEN 'income' THEN from_id IS NULL AND to_id IS NOT NULL
      AND category_id IS NOT NULL AND debt_id IS NULL
    WHEN 'transfer' THEN from_id IS NOT NULL AND to_id IS NOT NULL
      AND from_id <> to_id AND category_id IS NULL AND debt_id IS NULL
    WHEN 'debt' THEN (from_id IS NULL) <> (to_id IS NULL)
      AND category_id IS NULL AND debt_id IS NOT NULL
    ELSE 0 END)
) STRICT;
INSERT INTO old_transactions SELECT * FROM transactions;
DROP TABLE transactions;
ALTER TABLE old_transactions RENAME TO transactions;
CREATE INDEX transactions_date ON transactions(date);
''')
  ..execute('ALTER TABLE accounts DROP COLUMN last4')
  ..execute('PRAGMA foreign_keys = ON')
  ..userVersion = 1;
