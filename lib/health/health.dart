import 'dart:math';

import '../accounts/account.dart';
import '../budgets/budget.dart';
import '../core/dates.dart';
import '../core/money.dart';
import '../core/store.dart';
import '../core/words.dart';
import '../debts/debt.dart';
import '../reports/report.dart';
import '../transactions/transaction.dart';

/// Dari yang terbaik.
enum Health { good, watch, problem }

enum HealthTopic { spending, reserve, budgets, debts }

/// Satu hal yang diperiksa dan alasannya. [level] kosong bila catatannya belum
/// cukup untuk menilainya.
typedef HealthCheck = ({HealthTopic topic, Health? level, String reason});

/// Hari yang dipakai menghitung rata-rata pengeluaran, paling sedikit dan
/// paling banyak.
const _fewestDays = 30, _mostDays = 90;

/// Uang cadangan yang cukup, dalam bulan pengeluaran.
const _enoughMonths = 3;

/// Keadaan keuangan yang setiap nilainya bisa dijelaskan, bukan skor.
extension HealthChecks on Store {
  List<HealthCheck> get healthChecks => [
    _spending(),
    _reserve(),
    _budgets(),
    _debts(),
  ];

  /// Nilai yang paling parah. Kosong bila baru sedikit yang bisa dinilai, atau
  /// bila arus uangnya sendiri belum diketahui.
  Health? get health {
    final known = [
      for (final check in healthChecks)
        if (check.level case final level?) (check.topic, level),
    ];
    final knowsMoney = known.any(
      (k) => k.$1 == HealthTopic.spending || k.$1 == HealthTopic.reserve,
    );
    if (known.length < 2 || !knowsMoney) return null;
    return Health.values[known.map((k) => k.$2.index).reduce(max)];
  }

  DateTime get _tomorrow => later(Period.day, today, 1);

  int get _savings => goals.fold(0, (sum, g) => sum + g.balance);

  HealthCheck _spending() {
    // Bulan ini saja, sama seperti Riwayat.
    final (:income, :expense) = totals((
      start: DateTime(today.year, today.month),
      end: _tomorrow,
    ));
    final percent = income == 0 ? 0 : (expense / income * 100).round();
    final (level, reason) = income == 0
        ? (
            null,
            t(
              'Belum ada pemasukan yang dicatat bulan ini.',
              'No income recorded this month.',
            ),
          )
        : expense > income
        ? (
            Health.problem,
            t(
              'Bulan ini Anda memakai ${rupiah(expense - income)} lebih banyak '
                  'dari pemasukan.',
              'This month you spent ${rupiah(expense - income)} more than your '
                  'income.',
            ),
          )
        : expense * 10 > income * 8
        ? (
            Health.watch,
            t(
              'Bulan ini Anda memakai $percent% dari pemasukan. Hanya sedikit '
                  'yang tersisa.',
              'This month you used $percent% of your income. Only a little is '
                  'left.',
            ),
          )
        : (
            Health.good,
            t(
              'Bulan ini Anda memakai $percent% dari pemasukan.',
              'This month you used $percent% of your income.',
            ),
          );
    return (topic: HealthTopic.spending, level: level, reason: reason);
  }

  HealthCheck _reserve() {
    final firstDay = this.firstDay;
    final days = firstDay == null
        ? 0
        : min(_mostDays, daysBetween(firstDay, today) + 1);
    final expense = totals((
      start: later(Period.day, today, 1 - _mostDays),
      end: _tomorrow,
    )).expense;
    final money = totalBalance + _savings;
    if (days < _fewestDays || expense == 0) {
      return (
        topic: HealthTopic.reserve,
        level: null,
        reason: t(
          'Dinilai setelah ada catatan pengeluaran selama $_fewestDays hari.',
          'Checked once there are $_fewestDays days of spending records.',
        ),
      );
    }
    final months = money * days ~/ (expense * 30);
    final lasts = months >= 12
        ? t('lebih dari setahun', 'more than a year')
        : months < 1
        ? t('kurang dari sebulan', 'less than a month')
        : t(
            'sekitar $months bulan',
            'about $months ${months == 1 ? 'month' : 'months'}',
          );
    return (
      topic: HealthTopic.reserve,
      level: money <= 0
          ? Health.problem
          : months < _enoughMonths
          ? Health.watch
          : Health.good,
      reason: money <= 0
          ? t(
              'Saldo dan tabungan Anda sudah habis.',
              'Your balance and savings are used up.',
            )
          : months < _enoughMonths
          ? t(
              'Saldo dan tabungan Anda cukup untuk kebutuhan $lasts. '
                  'Usahakan sampai $_enoughMonths bulan.',
              'Your balance and savings last $lasts. Aim for $_enoughMonths '
                  'months.',
            )
          : t(
              'Saldo dan tabungan Anda cukup untuk kebutuhan $lasts.',
              'Your balance and savings last $lasts.',
            ),
    );
  }

  HealthCheck _budgets() {
    final levels = [for (final budget in budgets) budget.level];
    int count(BudgetLevel level) => levels.where((l) => l == level).length;
    final over = count(BudgetLevel.over), near = count(BudgetLevel.near);
    final (level, reason) = levels.isEmpty
        ? (null, t('Belum ada anggaran.', 'No budgets yet.'))
        : over > 0
        ? (
            Health.problem,
            t(
              '$over anggaran melewati batas.',
              over == 1
                  ? '1 budget is over its limit.'
                  : '$over budgets are over their limit.',
            ),
          )
        : near > 0
        ? (
            Health.watch,
            t(
              '$near anggaran hampir habis.',
              near == 1
                  ? '1 budget is almost used up.'
                  : '$near budgets are almost used up.',
            ),
          )
        : (
            Health.good,
            t('Semua anggaran masih aman.', 'All budgets are on track.'),
          );
    return (topic: HealthTopic.budgets, level: level, reason: reason);
  }

  HealthCheck _debts() {
    final owed = [
      for (final debt in debts)
        if (!debt.lent && !debt.settled) debt,
    ];
    final late = owed.where((d) => d.due?.isBefore(today) ?? false).length;
    final left = owed.fold(0, (sum, d) => sum + d.left);
    final (level, reason) = owed.isEmpty
        ? (null, t('Tidak ada utang yang dicatat.', 'No debts recorded.'))
        : late > 0
        ? (
            Health.problem,
            t(
              '$late utang sudah lewat jatuh tempo.',
              late == 1 ? '1 debt is overdue.' : '$late debts are overdue.',
            ),
          )
        : left > totalBalance + _savings
        ? (
            Health.watch,
            t(
              'Sisa utang Anda ${rupiah(left)}, lebih besar dari uang yang '
                  'Anda punya.',
              'You still owe ${rupiah(left)}, more than the money you have.',
            ),
          )
        : (
            Health.good,
            t(
              'Sisa utang Anda ${rupiah(left)}, lebih kecil dari uang yang '
                  'Anda punya.',
              'You still owe ${rupiah(left)}, less than the money you have.',
            ),
          );
    return (topic: HealthTopic.debts, level: level, reason: reason);
  }
}
