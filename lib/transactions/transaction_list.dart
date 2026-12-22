import 'package:material_ui/material_ui.dart';

import '../core/app_scope.dart';
import '../core/money.dart';
import '../core/theme.dart';
import '../core/widgets.dart';
import '../core/words.dart';
import '../debts/debt_page.dart';
import '../scan/receipt.dart';
import '../scan/receipt_page.dart';
import 'labels.dart';
import 'transaction.dart';
import 'transaction_page.dart';

/// Daftar transaksi dalam satu kartu. Tiap barisnya bisa dibuka.
class TransactionList extends StatelessWidget {
  const TransactionList(
    this.transactions, {
    super.key,
    required this.labels,
    this.showDate = true,
  });

  final List<Transaction> transactions;
  final Labels labels;
  final bool showDate;

  @override
  Widget build(BuildContext context) => CardList(
    children: [
      for (final t in transactions)
        _Row(transaction: t, labels: labels, showDate: showDate),
    ],
  );
}

class _Row extends StatelessWidget {
  const _Row({
    required this.transaction,
    required this.labels,
    required this.showDate,
  });

  final Transaction transaction;
  final Labels labels;
  final bool showDate;

  void _open(BuildContext context) {
    final items = context.store.items(transaction.id!);
    push<void>(context, switch (transaction) {
      Transaction(:final debtId?) => DebtPage(id: debtId),
      _ when items.isNotEmpty => ReceiptPage(
        transaction: transaction,
        receipt: Receipt(
          store: transaction.note,
          date: transaction.date,
          items: items,
          discount: transaction.discount,
          tax: transaction.tax,
          total: transaction.amount,
        ),
      ),
      _ => TransactionPage(transaction: transaction),
    });
  }

  @override
  Widget build(BuildContext context) {
    final text = TextTheme.of(context);
    final colors = ColorScheme.of(context);
    final t = transaction;
    // Sisa utang atau piutang yang tidak dibayar tidak punya akun.
    final sign = switch (t.kind) {
      Kind.income => '+',
      Kind.expense => '-',
      _ when t.fromId == null => '+',
      _ when t.toId == null => '-',
      _ => '',
    };
    return TapRow(
      onTap: () => _open(context),
      child: Row(
        spacing: 14,
        children: [
          CircleIcon(labels.icon(t)),
          Expanded(
            child: Sides(
              left: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 2,
                children: [
                  Text(labels.title(t), style: text.titleMedium),
                  Text(
                    // Bersama tanggal, nama akun membuat barisnya turun.
                    [
                      if (showDate) context.store.shortDate(t.date),
                      labels.details(t, withAccount: !showDate),
                    ].where((part) => part.isNotEmpty).join(', '),
                    style: text.bodyMedium?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
              right: MoneyText(
                '$sign${rupiah(t.amount)}',
                style: text.titleMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                  // Mengikuti arah uangnya, juga untuk utang dan piutang. Yang
                  // hanya berpindah lebih redup.
                  color: switch (sign) {
                    '+' => colors.income,
                    '-' => colors.expense,
                    _ => colors.onSurfaceVariant,
                  },
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
