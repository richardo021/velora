import 'package:material_ui/material_ui.dart';

import '../core/app_scope.dart';
import '../core/dates.dart';
import '../core/form_page.dart';
import '../core/money.dart';
import '../core/reminder_hint.dart';
import '../core/store.dart';
import '../core/theme.dart';
import '../core/widgets.dart';
import '../core/words.dart';
import 'debt.dart';
import 'debt_form.dart';
import 'debt_page.dart';

extension DebtWords on Store {
  /// Bagaimana [debt] selesai. Yang tidak dibayar disebut lebih lengkap di
  /// daftar transaksi, bila [short] salah.
  String debtEnd(Debt debt, {bool short = true}) =>
      switch ((debt.forgiven > 0, debt.lent)) {
        (false, _) => t('Lunas', 'Paid off'),
        (true, true) =>
          short
              ? t('Tidak kembali', 'Not paid back')
              : t('Piutang tidak kembali', 'Loan not paid back'),
        (true, false) =>
          short
              ? t('Tidak perlu dibayar', 'No need to pay')
              : t('Utang tidak perlu dibayar', 'Debt let off'),
      };

  /// Kapan harus dibayar, misalnya "Jatuh tempo besok".
  String debtDue(Debt debt) {
    final due = debt.due;
    if (debt.settled) return debtEnd(debt);
    if (due == null) return t('Tanpa batas waktu', 'No due date');
    final days = daysBetween(today, due);
    if (days < 0) {
      return t(
        'Lewat ${-days} hari',
        days == -1 ? '1 day overdue' : '${-days} days overdue',
      );
    }
    final day = dayInText(due);
    return t('Jatuh tempo $day', 'Due $day');
  }
}

/// Uang yang dipinjam dan dipinjamkan.
class DebtsPage extends StatelessWidget {
  const DebtsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.store;
    final debts = store.debts;
    final (:owe, :owed) = store.debtLeft;
    final open = debts.where((d) => !d.settled);
    return SubPage(
      title: context.t('Utang dan piutang', 'Debts'),
      bottom: FilledButton.icon(
        onPressed: () => push<void>(context, const DebtForm()),
        icon: const Icon(Icons.add),
        label: Text(context.t('Tambah', 'Add')),
      ),
      children: [
        if (debts.isEmpty)
          EmptyNote(
            icon: Icons.handshake_outlined,
            title: context.t('Tidak ada utang', 'No debts'),
            body: context.t(
              'Catat uang yang Anda pinjam atau pinjamkan, supaya tidak ada '
                  'yang terlupa.',
              'Keep track of money you borrow or lend, so nothing is '
                  'forgotten.',
            ),
          ),
        if (open.any((d) => d.due != null)) const ReminderHint(),
        for (final (lent, total) in [(false, owe), (true, owed)])
          if (open.any((d) => d.lent == lent)) ...[
            Heading(
              lent
                  ? context.t('Piutang saya', 'Owed to me')
                  : context.t('Utang saya', 'I owe'),
            ),
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: MoneyText(
                lent
                    ? context.t(
                        '${rupiah(total)} akan dibayar kepada Anda',
                        '${rupiah(total)} to be paid back to you',
                      )
                    : context.t(
                        '${rupiah(total)} masih harus Anda bayar',
                        '${rupiah(total)} left for you to pay',
                      ),
                style: TextTheme.of(context).bodyLarge,
              ),
            ),
            CardList(
              children: [
                for (final debt in open)
                  if (debt.lent == lent) DebtRow(debt),
              ],
            ),
          ],
        if (debts.any((d) => d.settled)) ...[
          Heading(context.t('Sudah selesai', 'Finished')),
          CardList(
            children: [
              for (final debt in debts)
                if (debt.settled) DebtRow(debt),
            ],
          ),
        ],
      ],
    );
  }
}

class DebtRow extends StatelessWidget {
  const DebtRow(this.debt, {super.key, this.title});

  final Debt debt;

  /// Pengganti nama orangnya, bila utang dan piutang tampil bersama.
  final String? title;

  @override
  Widget build(BuildContext context) {
    final store = context.store;
    final text = TextTheme.of(context);
    final colors = ColorScheme.of(context);
    final late = debt.due?.isBefore(store.today) ?? false;
    return TapRow(
      onTap: () => push<void>(context, DebtPage(id: debt.id!)),
      child: Row(
        spacing: 8,
        children: [
          Expanded(
            child: Sides(
              left: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 2,
                children: [
                  Text(title ?? debt.person, style: text.titleMedium),
                  Text(
                    store.debtDue(debt),
                    style: text.bodyMedium?.copyWith(
                      color: late && !debt.settled
                          ? colors.error
                          : colors.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
              // Tandanya untuk uang yang nanti masuk atau keluar.
              right: MoneyText(
                debt.settled
                    ? rupiah(debt.amount)
                    : '${debt.lent ? '+' : '-'}${rupiah(debt.left)}',
                style: text.titleMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                  color: debt.isGood ? colors.income : colors.expense,
                ),
              ),
            ),
          ),
          Icon(Icons.chevron_right, color: colors.onSurfaceVariant),
        ],
      ),
    );
  }
}
