import '../debts/debt.dart';
import '../core/dates.dart';
import '../core/store.dart';
import '../transactions/category.dart';
import '../transactions/transaction.dart';

typedef PeriodFlow = ({Span span, int income, int expense});
typedef CategoryTotal = ({Category category, int amount});

/// Bagian dari keseluruhannya, misalnya "42%".
String percentOf(double share) =>
    share < 0.01 ? '<1%' : '${(share * 100).round()}%';

extension Reports on Store {
  /// Hari pertama yang punya catatan. Kosong bila belum ada sama sekali.
  DateTime? get firstDay => DateTime.tryParse(
    db.select('''
          SELECT min(date) AS day FROM (
            SELECT date FROM transactions UNION ALL SELECT date FROM debts
          )''').single['day']
            as String? ??
        '',
  );

  /// Uang masuk dan keluar di [count] periode sampai [last], dari yang terlama.
  List<PeriodFlow> flows(Period period, DateTime last, int count) => [
    for (var i = count - 1; i >= 0; i--)
      if (spanOf(period, later(period, spanOf(period, last).start, -i))
          case final span)
        if (totals(span) case (:final income, :final expense))
          (span: span, income: income, expense: expense),
  ];

  /// Arus uang di [count] periode yang memuat periode ke-[back] sebelum
  /// sekarang. Rentangnya berpindah utuh, jadi memilih periode lain di
  /// dalamnya tidak menggeser grafik.
  ({List<PeriodFlow> flows, int selected}) flowWindow(
    Period period,
    int back,
    int count,
  ) {
    final place = back % count;
    final last = later(period, spanOf(period, today).start, place - back);
    return (flows: flows(period, last, count), selected: count - 1 - place);
  }

  /// Pengeluaran di [span] dikurangi pengeluaran di periode sebelumnya.
  /// Periode yang belum selesai dibandingkan dengan bagian yang sama panjang.
  /// Kosong bila sebelumnya belum ada catatan.
  int? expenseChange(Period period, Span span) {
    final tomorrow = later(Period.day, today, 1);
    final unfinished = span.end.isAfter(tomorrow);
    final end = unfinished ? tomorrow : span.end;
    final start = later(period, span.start, -1);
    final same = later(Period.day, start, daysBetween(span.start, end));
    final until = unfinished && same.isBefore(span.start) ? same : span.start;
    if (!(firstDay?.isBefore(until) ?? false)) return null;
    return totals((start: span.start, end: end)).expense -
        totals((start: start, end: until)).expense;
  }

  /// Yang terbesar lebih dulu.
  List<CategoryTotal> expensesByCategory(Span span) {
    final categories = allCategories;
    return [
      for (final row in db.select(
        'SELECT category_id, sum(amount) AS amount FROM transactions '
        "WHERE kind = 'expense' AND date >= ? AND date < ? "
        'GROUP BY category_id ORDER BY amount DESC, category_id',
        [dayKey(span.start), dayKey(span.end)],
      ))
        (
          category: categories[row['category_id']]!,
          amount: row['amount'] as int,
        ),
    ];
  }

  /// Uang di semua akun dan tabungan, tanpa yang minus, ditambah piutang dikurangi utang,
  /// sesaat sebelum [day].
  int worthBefore(DateTime day) =>
      db
              .select(
                '''
            SELECT
              (SELECT ifnull(sum(max(0, opening
                    + (SELECT ifnull(sum(iif(to_id = a.id, amount, -amount)), 0)
                        FROM transactions
                        WHERE a.id IN (to_id, from_id) AND date < ?1))), 0)
                  FROM accounts a)
              + (SELECT ifnull(sum(iif(lent, amount, -amount)), 0)
                  FROM debts WHERE date < ?1)
              + (SELECT ifnull(sum(iif(lent, -t.amount, t.amount)), 0)
                  FROM transactions t JOIN debts d ON d.id = t.debt_id
                  WHERE t.date < ?1 AND ${Debts.isPaymentSql})
              AS worth''',
                [dayKey(day)],
              )
              .single['worth']
          as int;
}
