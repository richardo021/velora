import 'package:material_ui/material_ui.dart';

import '../budgets/budget.dart';
import '../core/app_scope.dart';
import '../core/dates.dart';
import '../core/widgets.dart';
import '../core/words.dart';
import '../transactions/category.dart';
import '../transactions/labels.dart';
import '../transactions/transaction.dart';
import '../transactions/transaction_list.dart';
import 'chart_views.dart';
import 'period_chart.dart';
import 'report.dart';

/// Pengeluaran satu kategori dari waktu ke waktu, dan transaksi di balik
/// periode yang dipilih.
class SpendingPage extends StatefulWidget {
  const SpendingPage({
    super.key,
    required this.category,
    required this.period,
    required this.back,
  });

  final Category category;
  final Period period;

  /// Periode yang pertama tampil, dihitung mundur dari sekarang.
  final int back;

  @override
  State<SpendingPage> createState() => _SpendingPageState();
}

class _SpendingPageState extends State<SpendingPage> {
  late var _back = widget.back;

  @override
  Widget build(BuildContext context) {
    final store = context.store;
    final SpendingPage(:category, :period) = widget;
    final name = store.categoryName(category);
    final (:flows, :selected) = store.flowWindow(
      period,
      _back,
      PeriodChart.count(context, period),
    );
    final amounts = [for (final f in flows) store.spent(f.span, category.id)];
    final span = flows[selected].span;
    final found = store.categoryExpenses(category.id!, span);
    final labels = Labels(store);
    final months = <DateTime, List<Transaction>>{};
    for (final t in found) {
      months.putIfAbsent(DateTime(t.date.year, t.date.month), () => []).add(t);
    }
    return Scaffold(
      appBar: AppBar(
        title: FittedBox(fit: BoxFit.scaleDown, child: Text(name)),
      ),
      body: SafeArea(
        top: false,
        bottom: false,
        // Bukan SubPage, karena setahun bisa berisi ribuan transaksi. Di sini
        // tiap bulan baru disusun saat digulir ke sana.
        child: ListView(
          padding: pagePadding(context).copyWith(top: 8),
          children: [
            Panel(
              title: store.spanName(period, span),
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Money(
                    amounts[selected],
                    style: TextTheme.of(context).headlineSmall,
                  ),
                ),
                const SizedBox(height: 16),
                PeriodChart.line(
                  values: amounts,
                  color: ColorScheme.of(context).primary,
                  labels: [
                    for (final f in flows) store.chartLabel(period, f.span),
                  ],
                  spoken: [
                    for (final (i, f) in flows.indexed)
                      '${store.spanName(period, f.span)}, ${amounts[i]} rupiah',
                  ],
                  selected: selected,
                  onSelect: (i) => setState(() => _back += selected - i),
                ),
              ],
            ),
            if (found.isEmpty)
              EmptyNote(
                title: context.t('Belum ada catatan', 'No records yet'),
                body: context.t(
                  'Tidak ada pengeluaran $name di waktu ini.',
                  'There are no $name expenses in this period.',
                ),
              ),
            for (final MapEntry(key: month, value: list) in months.entries) ...[
              if (months.length > 1)
                Heading(store.monthYear(month))
              else
                const SizedBox(height: 16),
              TransactionList(list, labels: labels),
            ],
          ],
        ),
      ),
    );
  }
}
