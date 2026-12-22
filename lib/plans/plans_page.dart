import 'package:material_ui/material_ui.dart';

import '../accounts/account.dart';
import '../budgets/budget.dart';
import '../budgets/budgets_page.dart';
import '../core/app_scope.dart';
import '../core/money.dart';
import '../core/widgets.dart';
import '../core/words.dart';
import '../debts/debt.dart';
import '../debts/debts_page.dart';
import '../recurring/recurring.dart';
import '../recurring/recurring_page.dart';
import '../savings/goals_page.dart';

/// Pintu ke anggaran, tabungan, utang, dan transaksi rutin, dengan keadaannya
/// sekarang.
class PlansPage extends StatelessWidget {
  const PlansPage({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.store;
    final budget = store.mainBudget;
    final goals = store.goals;
    final (:owe, :owed) = store.debtLeft;
    final next = store.recurring.firstOrNull;
    final due = store.dueRecurring.length;
    final saved = rupiah(goals.fold(0, (sum, g) => sum + g.balance));
    final target = rupiah(goals.fold(0, (sum, g) => sum + g.target!));
    return MenuPage(
      title: context.t('Rencana', 'Plans'),
      children: [
        for (final (icon, title, detail, page) in [
          (
            Icons.pie_chart_outline,
            context.t('Anggaran', 'Budgets'),
            budget == null
                ? context.t('Atur batas pengeluaran', 'Set spending limits')
                : budget.left < 0
                ? context.t(
                    'Lebih ${rupiah(-budget.left)}',
                    '${rupiah(-budget.left)} over',
                  )
                : context.t(
                    'Sisa ${rupiah(budget.left)}',
                    '${rupiah(budget.left)} left',
                  ),
            const BudgetsPage(),
          ),
          (
            Icons.savings_outlined,
            context.t('Tabungan', 'Savings'),
            goals.isEmpty
                ? context.t(
                    'Kumpulkan uang untuk tujuan Anda',
                    'Save up for your goals',
                  )
                : context.t(
                    'Terkumpul $saved dari $target',
                    '$saved of $target saved',
                  ),
            const GoalsPage(),
          ),
          (
            Icons.handshake_outlined,
            context.t('Utang dan piutang', 'Debts'),
            owe == 0 && owed == 0
                ? context.t(
                    'Uang yang dipinjam dan dipinjamkan',
                    'Money borrowed and lent',
                  )
                : [
                    if (owe > 0)
                      context.t('Utang ${rupiah(owe)}', 'Owe ${rupiah(owe)}'),
                    if (owed > 0)
                      context.t(
                        'Piutang ${rupiah(owed)}',
                        'Owed ${rupiah(owed)}',
                      ),
                  ].join('\n'),
            const DebtsPage(),
          ),
          (
            Icons.event_repeat,
            context.t('Transaksi rutin', 'Recurring'),
            next == null
                ? context.t(
                    'Gaji, tagihan, dan langganan',
                    'Salary, bills, and subscriptions',
                  )
                : due > 0
                ? context.t('$due perlu dicatat', '$due to record')
                : context.t(
                    'Berikutnya ${next.name}, ${store.dayInText(next.next)}',
                    'Next ${next.name}, ${store.dayInText(next.next)}',
                  ),
            const RecurringPage(),
          ),
        ])
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: MenuRow(
                  icon: icon,
                  title: title,
                  detail: detail,
                  onTap: () => push<void>(context, page),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
