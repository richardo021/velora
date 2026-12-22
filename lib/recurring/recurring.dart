import 'package:sqlite3/sqlite3.dart';

import '../core/dates.dart';
import '../core/store.dart';
import '../transactions/transaction.dart';

/// Pemasukan atau pengeluaran yang berulang. Tidak pernah dicatat sendiri:
/// aplikasi mengingatkan, lalu pengguna yang mencatatnya.
class Recurring {
  const Recurring({
    this.id,
    this.income = false,
    required this.name,
    required this.amount,
    required this.accountId,
    required this.categoryId,
    this.method = Method.cash,
    required this.every,
    required this.start,
    this.count = 0,
  });

  Recurring._(Row row)
    : id = row['id'] as int,
      income = row['income'] == 1,
      name = row['name'] as String,
      amount = row['amount'] as int,
      accountId = row['account_id'] as int,
      categoryId = row['category_id'] as int,
      method = Method.values.byName(row['method'] as String),
      every = Period.values.byName(row['every'] as String),
      start = DateTime.parse(row['start'] as String),
      count = row['count'] as int;

  final int? id;
  final bool income;
  final String name;
  final int amount;
  final int accountId;
  final int categoryId;
  final Method method;
  final Period every;

  /// Jadwal pertama, dan berapa jadwal yang sudah dicatat atau dilewati.
  /// Jadwal selalu dihitung dari [start], supaya tanggal 31 tidak bergeser
  /// setelah melewati bulan yang pendek.
  final DateTime start;
  final int count;

  DateTime get next => occurrence(0);

  /// Jadwal ke-[index] setelah [next].
  DateTime occurrence(int index) => later(every, start, count + index);

  /// Berapa jadwal yang sudah tiba tetapi belum dicatat atau dilewati.
  int missed(DateTime today) {
    var missed = 0;
    while (!occurrence(missed).isAfter(today)) {
      missed++;
    }
    return missed;
  }

  Recurring copyWith({int? amount, DateTime? start, int? count}) => Recurring(
    id: id,
    income: income,
    name: name,
    amount: amount ?? this.amount,
    accountId: accountId,
    categoryId: categoryId,
    method: method,
    every: every,
    start: start ?? this.start,
    count: count ?? this.count,
  );

  Transaction toTransaction(DateTime date) => Transaction(
    kind: income ? Kind.income : Kind.expense,
    amount: amount,
    date: date,
    fromId: income ? null : accountId,
    toId: income ? accountId : null,
    categoryId: categoryId,
    method: method,
    note: name,
  );
}

extension Recurrings on Store {
  /// Yang paling dekat jadwalnya lebih dulu.
  List<Recurring> get recurring =>
      [
        for (final row in db.select('SELECT * FROM recurring ORDER BY id'))
          Recurring._(row),
      ]..sort((a, b) {
        final byDate = a.next.compareTo(b.next);
        return byDate != 0 ? byDate : a.id!.compareTo(b.id!);
      });

  List<Recurring> get dueRecurring => [
    for (final r in recurring)
      if (!r.next.isAfter(today)) r,
  ];

  void saveRecurring(Recurring recurring) => write(
    () => db.execute(
      'REPLACE INTO recurring VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?)',
      [
        recurring.id,
        recurring.income ? 1 : 0,
        recurring.name,
        recurring.amount,
        recurring.accountId,
        recurring.categoryId,
        recurring.method.name,
        recurring.every.name,
        dayKey(recurring.start),
        recurring.count,
      ],
    ),
  );

  void deleteRecurring(int id) =>
      write(() => db.execute('DELETE FROM recurring WHERE id = ?', [id]));

  void recordRecurring(Recurring recurring, Transaction transaction) =>
      write(() {
        saveTransaction(transaction);
        skipRecurring(recurring);
      });

  /// Beralih ke jadwal berikutnya, atau [count] jadwal sekaligus.
  void skipRecurring(Recurring recurring, [int count = 1]) =>
      saveRecurring(recurring.copyWith(count: recurring.count + count));

  /// Melewati semua jadwal [items] sampai hari ini.
  void skipAllRecurring(List<Recurring> items) => write(() {
    for (final item in items) {
      skipRecurring(item, item.missed(today));
    }
  });
}
