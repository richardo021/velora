import 'package:material_ui/material_ui.dart';

import '../core/app_scope.dart';
import '../core/dates.dart';
import '../core/form_page.dart';
import '../core/icons.dart';
import '../core/money.dart';
import '../core/reminder_hint.dart';
import '../core/store.dart';
import '../core/theme.dart';
import '../core/widgets.dart';
import '../core/words.dart';
import '../transactions/category.dart';
import 'recurring.dart';
import 'recurring_form.dart';

extension RecurringWords on Store {
  String everyName(Period period) => switch (period) {
    Period.day => t('Tiap hari', 'Every day'),
    Period.week => t('Tiap minggu', 'Every week'),
    Period.month => t('Tiap bulan', 'Every month'),
    Period.year => t('Tiap tahun', 'Every year'),
  };
}

/// Gaji, tagihan, dan langganan yang datang secara teratur.
class RecurringPage extends StatelessWidget {
  const RecurringPage({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.store;
    final all = store.recurring;
    return SubPage(
      title: context.t('Transaksi rutin', 'Recurring'),
      bottom: FilledButton.icon(
        onPressed: () => push<void>(context, const RecurringForm()),
        icon: const Icon(Icons.add),
        label: Text(context.t('Tambah', 'Add')),
      ),
      children: [
        if (all.isEmpty)
          EmptyNote(
            icon: Icons.event_repeat,
            title: context.t('Belum ada yang rutin', 'Nothing recurring yet'),
            body: context.t(
              'Tambahkan gaji, listrik, internet, atau cicilan. Anda '
                  'diingatkan pada harinya, lalu tinggal mencatatnya.',
              'Add your salary, electricity, internet, or loan payments. You '
                  'are reminded on the day, then just record it.',
            ),
          )
        else ...[
          const ReminderHint(),
          CardList(children: [for (final item in all) _Row(item)]),
        ],
      ],
    );
  }
}

class _Row extends StatelessWidget {
  const _Row(this.item);

  final Recurring item;

  @override
  Widget build(BuildContext context) {
    final store = context.store;
    final text = TextTheme.of(context);
    final colors = ColorScheme.of(context);
    final every = store.everyName(item.every).toLowerCase();
    final next = store.dayLabel(item.next);
    final icon = store.allCategories[item.categoryId]!.icon;
    return TapRow(
      onTap: () => push<void>(context, RecurringForm(recurring: item)),
      child: Row(
        spacing: 14,
        children: [
          CircleIcon(categoryIcon(icon)),
          Expanded(
            child: Sides(
              left: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 2,
                children: [
                  Text(item.name, style: text.titleMedium),
                  Text(
                    context.t('$next, lalu $every', '$next, then $every'),
                    style: text.bodyMedium?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
              right: MoneyText(
                '${item.income ? '+' : '-'}${rupiah(item.amount)}',
                style: text.titleMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                  color: item.income ? colors.income : colors.expense,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
