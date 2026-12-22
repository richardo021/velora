import 'dart:math';

import '../core/dates.dart';
import '../core/store.dart';

enum BudgetLevel { ok, near, over }

/// Batas pengeluaran untuk satu hari, minggu, atau bulan.
class Budget {
  const Budget({
    this.id,
    this.categoryId,
    required this.period,
    required this.amount,
    this.used = 0,
    this.daysLeft = 1,
  });

  final int? id;

  /// Kosong berarti semua pengeluaran.
  final int? categoryId;
  final Period period;
  final int amount;

  /// Yang sudah dibelanjakan di periode sekarang.
  final int used;

  /// Sisa hari di periode sekarang, termasuk hari ini.
  final int daysLeft;

  int get left => amount - used;

  /// Yang bisa dibelanjakan tiap hari supaya cukup sampai akhir periode.
  int get perDay => max(0, left ~/ daysLeft);

  double get share => used / amount;

  BudgetLevel get level => used > amount
      ? BudgetLevel.over
      : used * 10 >= amount * 8
      ? BudgetLevel.near
      : BudgetLevel.ok;
}

extension Budgets on Store {
  /// Bulanan dulu, dan di tiap periode semua pengeluaran dulu.
  List<Budget> get budgets {
    final spans = {for (final p in Period.values) p: spanOf(p, today)};
    return [
      for (final row in db.select(
        'SELECT * FROM budgets '
        "ORDER BY instr('month week day', period), ifnull(category_id, 0)",
      ))
        if (Period.values.byName(row['period'] as String) case final period)
          Budget(
            id: row['id'] as int,
            categoryId: row['category_id'] as int?,
            period: period,
            amount: row['amount'] as int,
            used: spent(spans[period]!, row['category_id'] as int?),
            daysLeft: daysBetween(today, spans[period]!.end),
          ),
    ];
  }

  /// Pengeluaran untuk satu kategori, atau untuk semuanya.
  int spent(Span span, int? categoryId) =>
      db.select(
            'SELECT ifnull(sum(amount), 0) AS used FROM transactions '
            "WHERE kind = 'expense' AND date >= ?1 AND date < ?2 "
            'AND (?3 IS NULL OR category_id = ?3)',
            [dayKey(span.start), dayKey(span.end), categoryId],
          ).single['used']
          as int;

  /// Anggaran yang mewakili semuanya: batas untuk semua pengeluaran, atau
  /// jumlah dari batas tiap kategori.
  Budget? get mainBudget {
    final all = budgets;
    if (all.isEmpty) return null;
    final period = all.first.period;
    final same = all.where((b) => b.period == period);
    if (all.first.categoryId == null) return all.first;
    return Budget(
      period: period,
      amount: same.fold(0, (sum, b) => sum + b.amount),
      used: same.fold(0, (sum, b) => sum + b.used),
      daysLeft: all.first.daysLeft,
    );
  }

  /// Anggaran untuk kategori dan periode yang sama diganti.
  void saveBudget(Budget budget) => write(() {
    if (budget.id case final id?) deleteBudget(id);
    db.execute(
      'REPLACE INTO budgets(category_id, period, amount) VALUES (?, ?, ?)',
      [budget.categoryId, budget.period.name, budget.amount],
    );
  });

  void deleteBudget(int id) =>
      write(() => db.execute('DELETE FROM budgets WHERE id = ?', [id]));

  /// Menjalankan [change], lalu menyebutkan anggaran yang karenanya mendekati
  /// atau melewati batas.
  List<Budget> budgetsCrossedBy(void Function() change) {
    final before = {for (final b in budgets) b.id: b.level.index};
    change();
    return [
      for (final b in budgets)
        if (b.level.index > (before[b.id] ?? b.level.index)) b,
    ];
  }
}
