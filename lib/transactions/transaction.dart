import 'package:sqlite3/sqlite3.dart';

import '../accounts/account.dart';
import '../core/dates.dart';
import '../core/store.dart';
import '../scan/receipt.dart';

/// Hanya [expense] dan [income] yang dihitung sebagai pengeluaran dan
/// pemasukan. Dua lainnya memindahkan uang.
enum Kind { expense, income, transfer, debt }

enum Method {
  cash,
  qris,
  debit,
  credit,
  transfer,
  wallet;

  /// Cara bayar, atau cara menerima uang, yang paling umum untuk sebuah akun.
  static Method usualFor(AccountKind account, Kind kind) => switch (account) {
    AccountKind.bank => kind == Kind.income ? Method.transfer : Method.debit,
    AccountKind.wallet => Method.wallet,
    _ => Method.cash,
  };
}

typedef Totals = ({int income, int expense});

class Transaction {
  const Transaction({
    this.id,
    required this.kind,
    required this.amount,
    required this.date,
    this.fromId,
    this.toId,
    this.categoryId,
    this.debtId,
    this.method = Method.cash,
    this.note = '',
    this.discount = 0,
    this.tax = 0,
  });

  Transaction._(Row row)
    : id = row['id'] as int,
      kind = Kind.values.byName(row['kind'] as String),
      amount = row['amount'] as int,
      date = DateTime.parse(row['date'] as String),
      fromId = row['from_id'] as int?,
      toId = row['to_id'] as int?,
      categoryId = row['category_id'] as int?,
      debtId = row['debt_id'] as int?,
      method = Method.values.byName(row['method'] as String),
      note = row['note'] as String,
      discount = row['discount'] as int,
      tax = row['tax'] as int;

  final int? id;
  final Kind kind;
  final int amount;
  final DateTime date;

  /// Akun asal dan tujuan uangnya. Kosong bila di luar akun pengguna.
  final int? fromId;
  final int? toId;
  final int? categoryId;
  final int? debtId;
  final Method method;

  /// Keterangan bebas, atau nama toko untuk struk.
  final String note;

  /// Hanya untuk struk. Keduanya sudah terhitung di [amount].
  final int discount;
  final int tax;

  Transaction copyWith({int? amount, DateTime? date, String? note}) =>
      Transaction(
        id: id,
        kind: kind,
        amount: amount ?? this.amount,
        date: date ?? this.date,
        fromId: fromId,
        toId: toId,
        categoryId: categoryId,
        debtId: debtId,
        method: method,
        note: note ?? this.note,
        discount: discount,
        tax: tax,
      );
}

extension Transactions on Store {
  List<Transaction> _transactions(String rest, List<Object?> values) => [
    for (final row in db.select('SELECT * FROM transactions $rest', values))
      Transaction._(row),
  ];

  List<Transaction> transactions(Span span) => _transactions(
    'WHERE date >= ? AND date < ? ORDER BY date DESC, id DESC',
    [dayKey(span.start), dayKey(span.end)],
  );

  List<Transaction> categoryExpenses(int categoryId, Span span) =>
      _transactions(
        "WHERE kind = 'expense' AND category_id = ? AND date >= ? AND date < ? "
        'ORDER BY date DESC, id DESC',
        [categoryId, dayKey(span.start), dayKey(span.end)],
      );

  List<Transaction> recentTransactions(int count) =>
      _transactions('ORDER BY date DESC, id DESC LIMIT ?', [count]);

  Transaction transaction(int id) => _transactions('WHERE id = ?', [id]).single;

  /// Uang yang masuk dan keluar untuk sebuah utang atau piutang.
  List<Transaction> debtTransactions(int debtId) =>
      _transactions('WHERE debt_id = ? ORDER BY date DESC, id DESC', [debtId]);

  List<ReceiptItem> items(int transactionId) => [
    for (final row in db.select(
      'SELECT * FROM items WHERE transaction_id = ? ORDER BY position',
      [transactionId],
    ))
      ReceiptItem(
        name: row['name'] as String,
        qty: row['qty'] as double,
        price: row['price'] as int,
      ),
  ];

  Totals totals(Span span) =>
      _totals(span, "kind = 'income'", "kind = 'expense'");

  /// Semua uang yang masuk ke dan keluar dari akun, termasuk utang piutang.
  /// Yang hanya berpindah antar-akun tidak dihitung, begitu juga sisa utang
  /// atau piutang yang tidak dibayar, karena tidak ada uang yang bergerak.
  Totals moneyFlow(Span span) => _totals(
    span,
    'from_id IS NULL AND to_id IS NOT NULL',
    'to_id IS NULL AND from_id IS NOT NULL',
  );

  Totals _totals(Span span, String income, String expense) {
    final row = db.select(
      'SELECT '
      'ifnull(sum(amount) FILTER (WHERE $income), 0) AS income, '
      'ifnull(sum(amount) FILTER (WHERE $expense), 0) AS expense '
      'FROM transactions WHERE date >= ? AND date < ?',
      [dayKey(span.start), dayKey(span.end)],
    ).single;
    return (income: row['income'] as int, expense: row['expense'] as int);
  }

  /// Tanpa [items], rincian barang yang sudah tersimpan tidak berubah.
  /// Mengembalikan id transaksi.
  int saveTransaction(Transaction transaction, {List<ReceiptItem>? items}) =>
      write(() {
        db.execute(
          'INSERT INTO transactions(id, kind, amount, date, from_id, to_id, '
          'category_id, debt_id, method, note, discount, tax) '
          'VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?) '
          'ON CONFLICT(id) DO UPDATE SET kind = excluded.kind, '
          'amount = excluded.amount, date = excluded.date, '
          'from_id = excluded.from_id, to_id = excluded.to_id, '
          'category_id = excluded.category_id, debt_id = excluded.debt_id, '
          'method = excluded.method, note = excluded.note, '
          'discount = excluded.discount, tax = excluded.tax',
          [
            transaction.id,
            transaction.kind.name,
            transaction.amount,
            dayKey(transaction.date),
            transaction.fromId,
            transaction.toId,
            transaction.categoryId,
            transaction.debtId,
            transaction.method.name,
            transaction.note,
            transaction.discount,
            transaction.tax,
          ],
        );
        final id = transaction.id ?? db.lastInsertRowId;
        if (items != null) {
          db.execute('DELETE FROM items WHERE transaction_id = ?', [id]);
          for (final (i, item) in items.indexed) {
            db.execute('INSERT INTO items VALUES (?, ?, ?, ?, ?)', [
              id,
              i,
              item.name,
              item.qty,
              item.price,
            ]);
          }
        }
        return id;
      });

  void deleteTransaction(int id) =>
      write(() => db.execute('DELETE FROM transactions WHERE id = ?', [id]));

  /// Akun dan cara bayar yang terakhir dipilih, supaya tidak perlu memilih
  /// ulang tiap kali mencatat.
  ({int accountId, Method method}) lastUsed(Kind kind) {
    final rows = db.select(
      'SELECT a.id, t.method FROM transactions t '
      'JOIN accounts a ON a.id = ifnull(t.from_id, t.to_id) '
      "WHERE t.kind = ? AND a.hidden = 0 AND a.kind <> 'saving' "
      'ORDER BY t.id DESC LIMIT 1',
      [kind.name],
    );
    if (rows.isEmpty) {
      final account = accounts.first;
      return (
        accountId: account.id!,
        method: Method.usualFor(account.kind, kind),
      );
    }
    return (
      accountId: rows.single['id'] as int,
      method: Method.values.byName(rows.single['method'] as String),
    );
  }
}
