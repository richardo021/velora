import 'package:material_ui/material_ui.dart';

import '../core/app_scope.dart';
import '../core/dates.dart';
import '../core/fields.dart';
import '../core/form_page.dart';
import '../core/icons.dart';
import '../core/money.dart';
import '../core/reminder_hint.dart';
import '../core/widgets.dart';
import '../transactions/category.dart';
import 'budget.dart';
import 'budget_words.dart';

/// Keadaan sebuah anggaran dalam kata dan gambar.
class BudgetView extends StatelessWidget {
  const BudgetView(this.budget, {super.key});

  final Budget budget;

  @override
  Widget build(BuildContext context) {
    final text = TextTheme.of(context);
    final colors = ColorScheme.of(context);
    final muted = text.bodyLarge?.copyWith(color: colors.onSurfaceVariant);
    final (color, warning) = switch (budget.level) {
      BudgetLevel.ok => (colors.primary, null),
      BudgetLevel.near => (
        colors.tertiary,
        context.t('Hampir habis', 'Almost used up'),
      ),
      BudgetLevel.over => (
        colors.error,
        context.t('Melewati batas', 'Over the limit'),
      ),
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 6,
      children: [
        Text(context.store.budgetTitle(budget), style: text.titleMedium),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: MoneyText(
            budget.left < 0
                ? context.t(
                    'Lebih ${rupiah(-budget.left)}',
                    '${rupiah(-budget.left)} over',
                  )
                : context.t(
                    'Sisa ${rupiah(budget.left)}',
                    '${rupiah(budget.left)} left',
                  ),
            style: text.headlineSmall,
          ),
        ),
        const SizedBox(height: 2),
        Meter(budget.share, color: color),
        const SizedBox(height: 2),
        if (warning != null)
          Row(
            spacing: 8,
            children: [
              Icon(Icons.error_outline, color: color, size: 22),
              Expanded(
                child: Text(
                  warning,
                  style: text.bodyLarge?.copyWith(
                    color: color,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        MoneyText(
          context.t(
            'Terpakai ${rupiah(budget.used)} dari ${rupiah(budget.amount)}',
            '${rupiah(budget.used)} of ${rupiah(budget.amount)} used',
          ),
          style: muted,
        ),
        if (budget.perDay > 0 && budget.daysLeft > 1)
          MoneyText(
            context.t(
              'Aman dipakai ${rupiah(budget.perDay)} per hari',
              'Safe to spend ${rupiah(budget.perDay)} a day',
            ),
            style: muted,
          ),
      ],
    );
  }
}

/// Batas pengeluaran harian, mingguan, dan bulanan.
class BudgetsPage extends StatelessWidget {
  const BudgetsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final budgets = context.store.budgets;
    return SubPage(
      title: context.t('Anggaran', 'Budgets'),
      bottom: FilledButton.icon(
        onPressed: () => push<void>(context, const BudgetForm()),
        icon: const Icon(Icons.add),
        label: Text(context.t('Tambah anggaran', 'Add budget')),
      ),
      children: [
        if (budgets.isEmpty)
          EmptyNote(
            icon: Icons.pie_chart_outline,
            title: context.t('Belum ada anggaran', 'No budgets yet'),
            body: context.t(
              'Tentukan batas pengeluaran. Anda diberi tahu saat hampir '
                  'habis.',
              'Set a spending limit. You will be told when it is almost used '
                  'up.',
            ),
          )
        else
          const ReminderHint(),
        for (final budget in budgets)
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: Card(
              child: TapRow(
                onTap: () => push<void>(context, BudgetForm(budget: budget)),
                child: BudgetView(budget),
              ),
            ),
          ),
      ],
    );
  }
}

/// Membuat atau mengubah anggaran.
class BudgetForm extends StatefulWidget {
  const BudgetForm({super.key, this.budget});

  final Budget? budget;

  @override
  State<BudgetForm> createState() => _BudgetFormState();
}

class _BudgetFormState extends State<BudgetForm> {
  late final _old = widget.budget;
  late int? _categoryId = _old?.categoryId;
  late Period _period = _old?.period ?? Period.month;
  late final _amount = TextEditingController(
    text: moneyInput(_old?.amount ?? 0),
  );

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  String _save() {
    final budget = Budget(
      id: _old?.id,
      categoryId: _categoryId,
      period: _period,
      amount: parseMoney(_amount.text),
    );
    context.store.saveBudget(budget);
    final title = context.store.budgetTitle(budget);
    return context.t('$title tersimpan', '$title saved');
  }

  void _delete() {
    final title = context.store.budgetTitle(_old!);
    askToDelete(
      context,
      title: context.t('Hapus anggaran ini?', 'Delete this budget?'),
      body: context.t(
        '$title akan dihapus. Catatan Anda tidak berubah.',
        '$title will be deleted. Your records do not change.',
      ),
      news: context.t('Anggaran sudah dihapus', 'Budget deleted'),
      delete: () {
        context.store.deleteBudget(_old.id!);
        return null;
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = context.store;
    final categories = store.allCategories;
    return FormPage(
      title: _old == null
          ? context.t('Anggaran baru', 'New budget')
          : context.t('Ubah anggaran', 'Edit budget'),
      values: () => (_categoryId, _period, _amount.text),
      onSave: _save,
      children: [
        Choices<int?>(
          label: context.t('Untuk pengeluaran apa?', 'For what spending?'),
          values: [null, for (final c in store.categories()) c.id],
          value: _categoryId,
          name: (id) => id == null
              ? context.t('Semua', 'Everything')
              : store.categoryName(categories[id]!),
          icon: (id) => id == null
              ? Icons.select_all
              : categoryIcon(categories[id]!.icon),
          onPick: (id) => setState(() => _categoryId = id),
        ),
        const SizedBox(height: 24),
        Choices(
          label: context.t('Batas untuk', 'Limit for'),
          values: const [Period.day, Period.week, Period.month],
          value: _period,
          name: (period) => switch (period) {
            Period.day => context.t('Sehari', 'A day'),
            Period.week => context.t('Seminggu', 'A week'),
            _ => context.t('Sebulan', 'A month'),
          },
          onPick: (period) => setState(() => _period = period),
        ),
        const SizedBox(height: 32),
        InputField(
          label: context.t('Batas pengeluaran', 'Spending limit'),
          controller: _amount,
          kind: FieldKind.money,
          check: (text) => parseMoney(text) > 0
              ? null
              : context.t(
                  'Isi batasnya, misalnya 1.000.000',
                  'Enter the limit, for example 1.000.000',
                ),
        ),
        if (_old != null) ...[
          const SizedBox(height: 16),
          DeleteButton(
            label: context.t('Hapus anggaran', 'Delete budget'),
            onPressed: _delete,
          ),
        ],
      ],
    );
  }
}
