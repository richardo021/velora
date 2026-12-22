import 'package:sqlite3/sqlite3.dart';

const schemaVersion = 3;

/// Menyusulkan perubahan bentuk tabel ke catatan dari versi aplikasi yang lebih
/// lama.
///
/// Foreign key harus mati selama ini: tabel transaksi dibuat ulang, dan
/// menghapus yang lama akan ikut menghapus barang-barang struknya.
void upgradeTables(Database db) {
  final version = db.userVersion;
  if (version < 2) {
    // Versi 1 belum mengenal nomor rekening. Sekarang tidak dipakai lagi,
    // tetapi kolomnya tetap ada supaya bentuk semua catatan dan cadangan sama.
    db.execute(
      "ALTER TABLE accounts ADD COLUMN last4 TEXT NOT NULL DEFAULT ''",
    );
  }
  if (version < 3) {
    // Sejak versi 3, utang dan piutang yang tidak dibayar menjadi pemasukan
    // atau pengeluaran tanpa akun.
    db.execute('''
${_transactions('new_transactions')}
INSERT INTO new_transactions SELECT * FROM transactions;
DROP TABLE transactions;
ALTER TABLE new_transactions RENAME TO transactions;
$_transactionIndexes''');
    if (db.select('PRAGMA foreign_key_check').isNotEmpty) {
      throw StateError('catatan transaksi tidak cocok setelah naik versi');
    }
  }
  db.userVersion = schemaVersion;
}

/// Pengeluaran dan pemasukan biasa punya akun. Yang tanpa akun hanya sisa
/// utang atau piutang yang tidak dibayar.
String _transactions(String name) =>
    '''
CREATE TABLE $name(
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
    WHEN 'expense' THEN to_id IS NULL AND category_id IS NOT NULL
      AND (from_id IS NULL) = (debt_id IS NOT NULL)
    WHEN 'income' THEN from_id IS NULL AND category_id IS NOT NULL
      AND (to_id IS NULL) = (debt_id IS NOT NULL)
    WHEN 'transfer' THEN from_id IS NOT NULL AND to_id IS NOT NULL
      AND from_id <> to_id AND category_id IS NULL AND debt_id IS NULL
    WHEN 'debt' THEN (from_id IS NULL) <> (to_id IS NULL)
      AND category_id IS NULL AND debt_id IS NOT NULL
    ELSE 0 END)
) STRICT;''';

const _transactionIndexes = '''
CREATE INDEX transactions_date ON transactions(date);
CREATE INDEX transactions_from ON transactions(from_id, amount);
CREATE INDEX transactions_to ON transactions(to_id, amount);
CREATE INDEX transactions_debt ON transactions(debt_id)
  WHERE debt_id IS NOT NULL;''';

/// Uang disimpan sebagai bilangan bulat rupiah, tanggal sebagai teks
/// "YYYY-MM-DD". Saldo tidak disimpan, tetapi selalu dihitung dari transaksi.
///
/// Akun dan kategori bawaan tidak punya nama, supaya tampil dalam bahasa yang
/// dipilih sampai pengguna menamainya sendiri.
void createTables(Database db) => db.execute('''
CREATE TABLE settings(
  key TEXT PRIMARY KEY,
  value TEXT NOT NULL
) STRICT;

CREATE TABLE accounts(
  id INTEGER PRIMARY KEY,
  name TEXT NOT NULL,
  kind TEXT NOT NULL CHECK (kind IN ('cash', 'bank', 'wallet', 'saving')),
  opening INTEGER NOT NULL DEFAULT 0,
  target INTEGER CHECK (target > 0),
  due TEXT,
  hidden INTEGER NOT NULL DEFAULT 0,
  last4 TEXT NOT NULL DEFAULT ''
) STRICT;

CREATE TABLE categories(
  id INTEGER PRIMARY KEY,
  income INTEGER NOT NULL,
  name TEXT NOT NULL,
  icon TEXT NOT NULL,
  hidden INTEGER NOT NULL DEFAULT 0
) STRICT;

CREATE TABLE debts(
  id INTEGER PRIMARY KEY,
  lent INTEGER NOT NULL,
  person TEXT NOT NULL,
  amount INTEGER NOT NULL CHECK (amount > 0),
  date TEXT NOT NULL,
  due TEXT,
  note TEXT NOT NULL
) STRICT;

CREATE TABLE recurring(
  id INTEGER PRIMARY KEY,
  income INTEGER NOT NULL,
  name TEXT NOT NULL,
  amount INTEGER NOT NULL CHECK (amount > 0),
  account_id INTEGER NOT NULL REFERENCES accounts(id),
  category_id INTEGER NOT NULL REFERENCES categories(id),
  method TEXT NOT NULL,
  every TEXT NOT NULL CHECK (every IN ('day', 'week', 'month', 'year')),
  start TEXT NOT NULL,
  count INTEGER NOT NULL
) STRICT;

${_transactions('transactions')}
$_transactionIndexes
CREATE TABLE items(
  transaction_id INTEGER NOT NULL REFERENCES transactions(id) ON DELETE CASCADE,
  position INTEGER NOT NULL,
  name TEXT NOT NULL,
  qty REAL NOT NULL,
  price INTEGER NOT NULL,
  PRIMARY KEY (transaction_id, position)
) STRICT, WITHOUT ROWID;

CREATE TABLE budgets(
  id INTEGER PRIMARY KEY,
  category_id INTEGER REFERENCES categories(id),
  period TEXT NOT NULL CHECK (period IN ('day', 'week', 'month')),
  amount INTEGER NOT NULL CHECK (amount > 0)
) STRICT;
CREATE UNIQUE INDEX budgets_unique ON budgets(ifnull(category_id, 0), period);

INSERT INTO accounts(name, kind) VALUES ('', 'cash');
INSERT INTO categories(income, name, icon) VALUES
  (0, '', 'food'), (0, '', 'transport'), (0, '', 'shopping'), (0, '', 'bills'),
  (0, '', 'fun'), (0, '', 'health'), (0, '', 'school'), (0, '', 'other'),
  (1, '', 'salary'), (1, '', 'bonus'), (1, '', 'gift'), (1, '', 'business'),
  (1, '', 'other');

PRAGMA user_version = $schemaVersion;
''');
