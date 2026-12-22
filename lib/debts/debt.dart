import 'package:sqlite3/sqlite3.dart';

import '../core/dates.dart';
import '../core/store.dart';
import '../transactions/transaction.dart';

/// Utang (uang yang dipinjam) atau piutang (uang yang dipinjamkan).
class Debt {
  const Debt({
    this.id,
    this.lent = false,
    required this.person,
    required this.amount,
    required this.date,
    this.due,
    this.note = '',
    this.accountId,
    this.paid = 0,
    this.forgiven = 0,
  });

  Debt._(Row row)
    : id = row['id'] as int,
      lent = row['lent'] == 1,
      person = row['person'] as String,
      amount = row['amount'] as int,
      date = DateTime.parse(row['date'] as String),
      due = DateTime.tryParse(row['due'] as String? ?? ''),
      note = row['note'] as String,
      accountId = row['account_id'] as int?,
      paid = row['paid'] as int,
      forgiven = row['forgiven'] as int;

  final int? id;

  /// Benar untuk piutang.
  final bool lent;
  final String person;
  final int amount;
  final DateTime date;
  final DateTime? due;
  final String note;

  /// Akun yang menerima atau mengeluarkan uangnya. Kosong bila saldo tidak
  /// ikut berubah, misalnya untuk utang lama.
  final int? accountId;

  /// Jumlah semua pembayaran, termasuk [forgiven].
  final int paid;

  /// Sisa yang tidak dibayar: piutang yang tidak kembali, atau utang yang
  /// tidak perlu dibayar lagi.
  final int forgiven;

  int get left => amount - paid;

  bool get settled => left <= 0;

  /// Hijau: piutang yang belum atau sudah kembali, atau utang yang sudah
  /// selesai. Selebihnya merah.
  bool get isGood => lent ? forgiven == 0 : settled;

  Debt copyWith({int? amount}) => Debt(
    id: id,
    lent: lent,
    person: person,
    amount: amount ?? this.amount,
    date: date,
    due: due,
    note: note,
    accountId: accountId,
    paid: paid,
    forgiven: forgiven,
  );
}

extension Debts on Store {
  // Pembayaran berlawanan arah dengan uang pinjamannya, jadi arahnya saja
  // sudah cukup untuk membedakan keduanya. Sisa yang tidak dibayar tercatat
  // sebagai pengeluaran atau pemasukan, dan dihitung sebagai pembayaran.
  static const isPaymentSql =
      "(t.kind <> 'debt' OR (t.from_id IS NOT NULL) = (d.lent = 0))";
  static const _homeHidden = 'debtsOffHome';

  List<Debt> _debts(String rest) => [
    for (final row in db.select('''
      SELECT *,
        (SELECT ifnull(sum(amount), 0) FROM transactions t
          WHERE debt_id = d.id AND $isPaymentSql) AS paid,
        (SELECT ifnull(sum(amount), 0) FROM transactions t
          WHERE debt_id = d.id AND t.kind <> 'debt') AS forgiven,
        (SELECT ifnull(from_id, to_id) FROM transactions t
          WHERE debt_id = d.id AND NOT $isPaymentSql) AS account_id
      FROM debts d $rest'''))
      Debt._(row),
  ];

  /// Yang paling cepat jatuh tempo lebih dulu.
  List<Debt> get debts => _debts('ORDER BY due IS NULL, due, id');

  Debt debt(int id) => _debts('WHERE id = $id').single;

  /// Yang masih harus dibayar, dan yang masih akan diterima.
  ({int owe, int owed}) get debtLeft {
    var owe = 0, owed = 0;
    for (final debt in debts) {
      debt.lent ? owed += debt.left : owe += debt.left;
    }
    return (owe: owe, owed: owed);
  }

  bool isPayment(Transaction t, Debt debt) =>
      t.kind != Kind.debt || (t.fromId != null) != debt.lent;

  /// Sisa [id] tidak akan dibayar. Saldo akun tidak berubah, tetapi sisanya
  /// menjadi pengeluaran untuk piutang, dan pemasukan untuk utang.
  void writeOffDebt(int id) => write(() {
    final debt = this.debt(id);
    if (debt.settled) throw StateError('sudah selesai');
    final income = !debt.lent;
    final category =
        db.select(
              "SELECT id FROM categories WHERE income = ? ORDER BY icon <> 'other', "
              'hidden, id LIMIT 1',
              [income ? 1 : 0],
            ).single['id']
            as int;
    saveTransaction(
      Transaction(
        kind: income ? Kind.income : Kind.expense,
        amount: debt.left,
        date: today,
        categoryId: category,
        debtId: id,
      ),
    );
  });

  List<String> get _offHome =>
      (setting(_homeHidden) ?? '').split(',')..remove('');

  /// Benar bila [id] ikut tampil di Jangan lupa di beranda.
  bool showsOnHome(int id) => !_offHome.contains('$id');

  void showOnHome(int id, bool show) {
    final ids = _offHome..remove('$id');
    if (!show) ids.add('$id');
    set(_homeHidden, ids.isEmpty ? null : ids.join(','));
  }

  /// Uang yang dipinjam atau dipinjamkan, bila saldo akun ikut diubah.
  Transaction? debtMoney(Debt debt) =>
      debtTransactions(debt.id!).where((t) => !isPayment(t, debt)).firstOrNull;

  List<Transaction> debtPayments(int id) {
    final debt = this.debt(id);
    return [
      for (final t in debtTransactions(id))
        if (isPayment(t, debt)) t,
    ];
  }

  /// Mengembalikan id utang.
  int saveDebt(Debt debt) => write(() {
    final old = debt.id == null ? null : this.debt(debt.id!);
    if (debt.amount < (old?.paid ?? 0)) {
      throw ArgumentError.value(debt.amount, 'amount', 'sudah dibayar lebih');
    }
    final values = [
      debt.person,
      debt.amount,
      dayKey(debt.date),
      if (debt.due case final due?) dayKey(due) else null,
      debt.note,
    ];
    if (old == null) {
      db.execute(
        'INSERT INTO debts(person, amount, date, due, note, lent) '
        'VALUES (?, ?, ?, ?, ?, ?)',
        [...values, debt.lent ? 1 : 0],
      );
    } else {
      db.execute(
        'UPDATE debts SET person = ?, amount = ?, date = ?, due = ?, note = ? '
        'WHERE id = ?',
        [...values, old.id],
      );
    }
    final id = old?.id ?? db.lastInsertRowId;
    final money = old == null ? null : debtMoney(old);
    final accountId = debt.accountId;
    if (accountId != null) {
      saveTransaction(
        Transaction(
          id: money?.id,
          kind: Kind.debt,
          amount: debt.amount,
          date: debt.date,
          fromId: debt.lent ? accountId : null,
          toId: debt.lent ? null : accountId,
          debtId: id,
        ),
      );
    } else if (money != null) {
      deleteTransaction(money.id!);
    }
    return id;
  });

  void payDebt(
    int id, {
    required int amount,
    required DateTime date,
    required int accountId,
  }) {
    final debt = this.debt(id);
    if (amount > debt.left) {
      throw ArgumentError.value(amount, 'amount', 'lebih dari sisanya');
    }
    saveTransaction(
      Transaction(
        kind: Kind.debt,
        amount: amount,
        date: date,
        fromId: debt.lent ? null : accountId,
        toId: debt.lent ? accountId : null,
        debtId: id,
      ),
    );
  }

  void deleteDebt(int id) => write(() {
    db.execute('DELETE FROM debts WHERE id = ?', [id]);
    // Nomornya bisa dipakai lagi oleh utang baru.
    showOnHome(id, true);
  });
}
