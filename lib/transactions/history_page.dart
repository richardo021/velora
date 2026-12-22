import 'package:material_ui/material_ui.dart';

import '../core/app_scope.dart';
import '../core/dates.dart';
import '../core/theme.dart';
import '../core/widgets.dart';
import '../core/words.dart';
import '../reports/expense_pie.dart';
import '../reports/report.dart';
import 'labels.dart';
import 'transaction.dart';
import 'transaction_list.dart';

/// Semua catatan, sebulan demi sebulan.
class HistoryPage extends StatefulWidget {
  const HistoryPage({super.key});

  @override
  State<HistoryPage> createState() => _HistoryPageState();
}

class _HistoryPageState extends State<HistoryPage> {
  /// Berapa bulan sebelum bulan ini.
  int _back = 0;

  void _step(int count) => setState(() => _back += count);

  @override
  Widget build(BuildContext context) {
    final store = context.store;
    final span = spanOf(
      Period.month,
      later(Period.month, spanOf(Period.month, store.today).start, -_back),
    );
    final labels = Labels(store);
    final spending = store.expensesByCategory(span);
    final days = <DateTime, List<Transaction>>{};
    for (final t in store.transactions(span)) {
      days.putIfAbsent(t.date, () => []).add(t);
    }
    return MenuPage(
      title: context.t('Riwayat', 'History'),
      children: [
        StepBar(
          label: store.monthYear(span.start),
          onBack: () => _step(1),
          onForward: _back == 0 ? null : () => _step(-1),
        ),
        const SizedBox(height: 16),
        if (days.isEmpty)
          EmptyNote(
            title: context.t('Belum ada catatan', 'No records yet'),
            body: context.t(
              'Tidak ada transaksi di ${store.monthYear(span.start)}.',
              'There are no records in ${store.monthYear(span.start)}.',
            ),
          )
        else
          Card(
            child: Padding(
              padding: EdgeInsets.all(cardSide(context)),
              child: FlowLines(store.totals(span)),
            ),
          ),
        if (spending.isNotEmpty) ...[
          const SizedBox(height: 16),
          ExpensePie(spending),
        ],
        for (final MapEntry(key: day, value: list) in days.entries) ...[
          Heading(store.longDay(day)),
          TransactionList(list, labels: labels, showDate: false),
        ],
        // Catatan terakhir tidak tertutup tombol Catat.
        const SizedBox(height: 72),
      ],
    );
  }
}

/// Jumlah uang masuk dan keluar.
class FlowLines extends StatelessWidget {
  const FlowLines(this.totals, {super.key, this.forChart = false});

  final Totals totals;

  /// Menjelaskan warna batang di grafik.
  final bool forChart;

  @override
  Widget build(BuildContext context) {
    final text = TextTheme.of(context);
    final colors = ColorScheme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 10,
      children: [
        for (final (icon, color, name, amount) in [
          (
            Icons.south_west,
            colors.income,
            context.t('Pemasukan', 'Income'),
            totals.income,
          ),
          (
            Icons.north_east,
            colors.expense,
            context.t('Pengeluaran', 'Expenses'),
            totals.expense,
          ),
        ])
          MergeSemantics(
            child: Sides(
              left: Row(
                spacing: 10,
                children: [
                  if (forChart)
                    Container(
                      width: 16,
                      height: 16,
                      decoration: BoxDecoration(
                        color: color,
                        borderRadius: const .all(.circular(4)),
                      ),
                    )
                  else
                    Icon(icon, size: 22, color: color),
                  Expanded(child: Text(name, style: text.bodyLarge)),
                ],
              ),
              right: Money(
                amount,
                style: text.titleMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                  color: color,
                ),
              ),
            ),
          ),
      ],
    );
  }
}
