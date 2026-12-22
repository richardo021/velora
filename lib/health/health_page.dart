import 'package:material_ui/material_ui.dart';

import '../budgets/budgets_page.dart';
import '../core/app_scope.dart';
import '../core/form_page.dart';
import '../core/widgets.dart';
import '../debts/debts_page.dart';
import '../savings/goals_page.dart';
import 'health.dart';
import 'health_card.dart';

/// Semua yang diperiksa, hasilnya, dan alasannya.
class HealthPage extends StatelessWidget {
  const HealthPage({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.store;
    final text = TextTheme.of(context);
    final level = store.health;
    return SubPage(
      title: context.t('Kesehatan keuangan', 'Financial health'),
      children: [
        if (level != null)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Column(
              spacing: 8,
              children: [
                HealthGauge(level, width: 168),
                HealthBadge(level, style: text.headlineSmall),
              ],
            ),
          ),
        CardList(
          children: [for (final check in store.healthChecks) _CheckRow(check)],
        ),
        const SizedBox(height: 16),
        Text(
          context.t(
            'Dinilai dari catatan Anda di HP ini. Gunakan sebagai pengingat, '
                'bukan nasihat keuangan.',
            'Based on your records on this phone. Use it as a reminder, not as '
                'financial advice.',
          ),
          style: text.bodyMedium?.copyWith(
            color: ColorScheme.of(context).onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

class _CheckRow extends StatelessWidget {
  const _CheckRow(this.check);

  final HealthCheck check;

  @override
  Widget build(BuildContext context) {
    final text = TextTheme.of(context);
    final colors = ColorScheme.of(context);
    final (title, page) = switch (check.topic) {
      HealthTopic.spending => (
        context.t('Pemasukan dan pengeluaran', 'Income and spending'),
        null,
      ),
      HealthTopic.reserve => (
        context.t('Uang cadangan', 'Money in reserve'),
        const GoalsPage(),
      ),
      HealthTopic.budgets => (
        context.t('Anggaran', 'Budgets'),
        const BudgetsPage(),
      ),
      HealthTopic.debts => (context.t('Utang', 'Debts'), const DebtsPage()),
    };
    final row = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 14,
      children: [
        HealthIcon(check.level, size: 28),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 4,
            children: [
              Text(title, style: text.titleMedium),
              HealthBadge(check.level, style: text.bodyMedium),
              MoneyText(
                check.reason,
                style: text.bodyMedium?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
        if (page != null && !isCramped(context))
          Icon(Icons.chevron_right, color: colors.onSurfaceVariant),
      ],
    );
    return page == null
        ? MergeSemantics(
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: cardSide(context),
                vertical: 14,
              ),
              child: row,
            ),
          )
        : TapRow(onTap: () => push<void>(context, page), child: row);
  }
}
