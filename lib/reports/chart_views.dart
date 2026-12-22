import 'package:material_ui/material_ui.dart';

import '../core/app_scope.dart';
import '../core/dates.dart';
import '../core/fields.dart';
import '../core/money.dart';
import '../core/store.dart';
import '../core/theme.dart';
import '../core/widgets.dart';
import '../core/words.dart';
import '../transactions/history_page.dart';
import 'period_chart.dart';
import 'report.dart';

extension ReportWords on Store {
  /// Misalnya "Kemarin", "14–20 Desember", "Desember 2026", atau "2026".
  String spanName(Period period, Span span) {
    final start = span.start;
    switch (period) {
      case Period.day:
        return dayLabel(start);
      case Period.month:
        return monthYear(start);
      case Period.year:
        return '${start.year}';
      case Period.week:
        final end = later(Period.day, span.end, -1);
        final year = end.year == today.year ? '' : ' ${end.year}';
        return start.month == end.month
            ? '${start.day}–${end.day} ${monthName(end)}$year'
            : '${start.day} ${_shortMonth(start)} – '
                  '${end.day} ${_shortMonth(end)}$year';
    }
  }

  /// Nama periode di bawah grafik, dalam satu atau dua baris.
  (String, String) chartLabel(Period period, Span span) {
    final start = span.start;
    final end = later(Period.day, span.end, -1);
    return switch (period) {
      Period.day => (dayName(start).substring(0, 3), '${start.day}'),
      Period.week => ('${start.day}–${end.day}', _shortMonth(end)),
      // Tahunnya hanya perlu disebut bila bukan tahun ini.
      Period.month => (
        _shortMonth(start),
        start.year == today.year ? '' : '${start.year}',
      ),
      Period.year => ('${start.year}', ''),
    };
  }

  String _shortMonth(DateTime day) => monthName(day).substring(0, 3);

  String _previous(Period period) => switch (period) {
    Period.day => t('hari sebelumnya', 'the day before'),
    Period.week => t('minggu sebelumnya', 'the week before'),
    Period.month => t('bulan sebelumnya', 'the month before'),
    Period.year => t('tahun sebelumnya', 'the year before'),
  };

  /// Perbandingan pengeluaran dalam satu kalimat.
  String expenseNews(Period period, Span span, int change) {
    final since = !span.end.isAfter(today)
        ? t('dari ${_previous(period)}', 'from ${_previous(period)}')
        : switch (period) {
            Period.day => t('dari kemarin', 'from yesterday'),
            Period.week => t(
              'dari waktu yang sama minggu lalu',
              'from this point last week',
            ),
            Period.month => t(
              'dari waktu yang sama bulan lalu',
              'from this point last month',
            ),
            Period.year => t(
              'dari waktu yang sama tahun lalu',
              'from this point last year',
            ),
          };
    final amount = rupiah(change.abs());
    return change == 0
        ? t('Pengeluaran tidak berubah $since', 'Spending is unchanged $since')
        : change < 0
        ? t(
            'Pengeluaran turun $amount $since',
            'Spending is down $amount $since',
          )
        : t('Pengeluaran naik $amount $since', 'Spending is up $amount $since');
  }
}

/// Pilihan grafik per hari, minggu, bulan, atau tahun.
class PeriodPicker extends StatelessWidget {
  const PeriodPicker({super.key, required this.value, required this.onPick});

  final Period value;
  final ValueChanged<Period> onPick;

  @override
  Widget build(BuildContext context) => Choices(
    values: Period.values,
    value: value,
    name: (period) => switch (period) {
      Period.day => context.t('Hari', 'Day'),
      Period.week => context.t('Minggu', 'Week'),
      Period.month => context.t('Bulan', 'Month'),
      Period.year => context.t('Tahun', 'Year'),
    },
    onPick: onPick,
  );
}

/// Uang masuk dan keluar tiap periode, dan sisanya di periode yang dipilih.
class FlowView extends StatelessWidget {
  const FlowView({
    super.key,
    required this.period,
    required this.flows,
    required this.selected,
    required this.onSelect,
  });

  final Period period;
  final List<PeriodFlow> flows;
  final int selected;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final store = context.store;
    final text = TextTheme.of(context);
    final colors = ColorScheme.of(context);
    final (:span, :income, :expense) = flows[selected];
    final left = income - expense;
    final change = store.expenseChange(period, span);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PeriodChart.bars(
          series: [
            [for (final f in flows) f.income],
            [for (final f in flows) f.expense],
          ],
          colors: [colors.income, colors.expense],
          labels: [for (final f in flows) store.chartLabel(period, f.span)],
          spoken: [
            for (final f in flows)
              context.t(
                '${store.spanName(period, f.span)}, '
                    'masuk ${f.income} rupiah, keluar ${f.expense} rupiah',
                '${store.spanName(period, f.span)}, '
                    '${f.income} rupiah in, ${f.expense} rupiah out',
              ),
          ],
          selected: selected,
          onSelect: onSelect,
        ),
        const SizedBox(height: 16),
        FlowLines((income: income, expense: expense), forChart: true),
        const Divider(height: 28, indent: 0, endIndent: 0),
        MergeSemantics(
          child: Sides(
            left: Text(
              left < 0
                  ? context.t('Kurang', 'Short by')
                  : context.t('Sisa', 'Left over'),
              style: text.titleMedium,
            ),
            right: Money(left.abs(), style: text.titleLarge),
          ),
        ),
        if (change != null) ...[
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 10,
            children: [
              Icon(
                change < 0
                    ? Icons.trending_down
                    : change > 0
                    ? Icons.trending_up
                    : Icons.trending_flat,
                size: 24,
                color: change < 0
                    ? colors.income
                    : change > 0
                    ? colors.tertiary
                    : colors.onSurfaceVariant,
              ),
              Expanded(
                child: MoneyText(
                  store.expenseNews(period, span, change),
                  style: text.bodyMedium?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }
}

/// Uang di akhir tiap periode: angkanya, perubahannya, dan garisnya.
class MoneyOverTime extends StatelessWidget {
  const MoneyOverTime({
    super.key,
    required this.period,
    required this.flows,
    required this.selected,
    required this.onSelect,
  });

  final Period period;
  final List<PeriodFlow> flows;
  final int selected;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final store = context.store;
    final text = TextTheme.of(context);
    final firstDay = store.firstDay!;
    final values = [
      for (final f in flows)
        // Sebelum ada catatan, jumlahnya tidak diketahui.
        f.span.end.isAfter(firstDay) ? store.worthBefore(f.span.end) : null,
    ];
    final amount = values[selected];
    final before = selected == 0 ? null : values[selected - 1];
    final change = amount == null || before == null ? null : amount - before;
    final previous = store._previous(period);
    final span = flows[selected].span;
    final name = store.spanName(period, span);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MergeSemantics(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                span.end.isAfter(store.today)
                    ? context.t('Sekarang', 'Now')
                    : period == Period.day
                    ? name
                    : context.t('Akhir $name', 'End of $name'),
                style: text.bodyLarge,
              ),
              if (amount == null)
                Text(context.t('Belum dicatat', 'Not recorded yet'))
              else
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Money(amount, style: text.headlineSmall),
                ),
              if (change != null)
                MoneyText(
                  change == 0
                      ? context.t('Sama seperti $previous', 'Same as $previous')
                      : change > 0
                      ? context.t(
                          'Naik ${rupiah(change)} dari $previous',
                          'Up ${rupiah(change)} from $previous',
                        )
                      : context.t(
                          'Turun ${rupiah(-change)} dari $previous',
                          'Down ${rupiah(-change)} from $previous',
                        ),
                  style: text.bodyLarge,
                ),
            ],
          ),
        ),
        // Satu titik belum menunjukkan apa-apa.
        if (values.nonNulls.length > 1) ...[
          const SizedBox(height: 16),
          PeriodChart.line(
            values: values,
            color: ColorScheme.of(context).primary,
            labels: [for (final f in flows) store.chartLabel(period, f.span)],
            spoken: [
              for (final (i, f) in flows.indexed)
                '${store.spanName(period, f.span)}, '
                    '${values[i] == null ? context.t('belum dicatat', 'not recorded yet') : '${values[i]} rupiah'}',
            ],
            selected: selected,
            onSelect: onSelect,
          ),
        ],
      ],
    );
  }
}
