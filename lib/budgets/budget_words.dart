import '../core/dates.dart';
import '../core/money.dart';
import '../core/store.dart';
import '../core/words.dart';
import '../transactions/category.dart';
import 'budget.dart';

extension BudgetWords on Store {
  String _thisPeriod(Period period) => switch (period) {
    Period.day => t('hari ini', "Today's"),
    Period.week => t('minggu ini', "This week's"),
    Period.month => t('bulan ini', "This month's"),
    Period.year => t('tahun ini', "This year's"),
  };

  /// Misalnya "Anggaran bulan ini" atau "Anggaran Makanan bulan ini".
  String budgetTitle(Budget budget) {
    final category = allCategories[budget.categoryId];
    final name = category == null ? '' : ' ${categoryName(category)}';
    final period = _thisPeriod(budget.period);
    return t('Anggaran$name $period', '$period$name budget');
  }

  /// Kabar saat batasnya hampir habis atau terlewati.
  ({String title, String body}) budgetWarning(Budget budget) {
    final title = budgetTitle(budget);
    final limit = rupiah(budget.amount);
    return budget.level == BudgetLevel.over
        ? (
            title: t('$title terlewati', '$title is used up'),
            body: t(
              'Sudah lebih ${rupiah(-budget.left)} dari batas $limit.',
              '${rupiah(-budget.left)} over the $limit limit.',
            ),
          )
        : (
            title: t('$title hampir habis', '$title is almost used up'),
            body: t(
              'Tinggal ${rupiah(budget.left)} dari $limit.',
              '${rupiah(budget.left)} left of $limit.',
            ),
          );
  }
}
