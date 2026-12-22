import 'package:material_ui/material_ui.dart';

import '../core/app_scope.dart';
import '../core/form_page.dart';
import '../core/money.dart';
import '../core/theme.dart';
import '../core/widgets.dart';
import '../core/words.dart';
import '../transactions/labels.dart';
import '../transactions/transaction.dart';
import 'debt.dart';
import 'debt_form.dart';
import 'debts_page.dart';

/// Satu utang atau piutang beserta pembayarannya.
class DebtPage extends StatefulWidget {
  const DebtPage({super.key, required this.id});

  final int id;

  @override
  State<DebtPage> createState() => _DebtPageState();
}

class _DebtPageState extends State<DebtPage> {
  /// Disimpan, karena halaman ini masih tampil sesaat setelah utangnya dihapus.
  late Debt _debt;

  void _delete() => askToDelete(
    context,
    title: context.t('Hapus catatan ini?', 'Delete this record?'),
    body: context.t(
      'Pembayarannya ikut dihapus, dan saldo akun kembali seperti sebelum '
          'dicatat.',
      'All its payments are deleted too, and your balances go back to what '
          'they were before.',
    ),
    news: context.t('Catatan sudah dihapus', 'Record deleted'),
    delete: () {
      context.store.deleteDebt(widget.id);
      return null;
    },
  );

  /// Sisanya menjadi pengeluaran atau pemasukan, dan bisa dibatalkan dengan
  /// menghapusnya dari daftar pembayaran.
  Future<void> _writeOff() async {
    final debt = _debt;
    final left = rupiah(debt.left);
    final sure = await confirm(
      context,
      title: debt.lent
          ? context.t(
              'Uang ${debt.person} tidak kembali?',
              'Not paid back by ${debt.person}?',
            )
          : context.t(
              'Tidak perlu membayar ${debt.person}?',
              'No need to pay ${debt.person}?',
            ),
      body: debt.lent
          ? context.t(
              'Sisa $left dicatat sebagai pengeluaran hari ini. Saldo akun '
                  'tidak berubah.',
              'The $left left is recorded as an expense today. Your balances '
                  'do not change.',
            )
          : context.t(
              'Sisa $left dicatat sebagai pemasukan hari ini. Saldo akun '
                  'tidak berubah.',
              'The $left left is recorded as income today. Your balances do '
                  'not change.',
            ),
      stay: context.t('Batal', 'Cancel'),
      go: context.t('Ya', 'Yes'),
    );
    if (!sure || !mounted) return;
    tryTo(context, () => context.store.writeOffDebt(debt.id!));
  }

  Future<void> _deletePayment(Transaction payment) async {
    final sure = await confirm(
      context,
      title: context.t('Hapus pembayaran ini?', 'Delete this payment?'),
      body: context.t(
        '${rupiah(payment.amount)} kembali dihitung belum dibayar.',
        '${rupiah(payment.amount)} will count as not paid again.',
      ),
      stay: context.t('Batal', 'Cancel'),
      go: context.t('Hapus', 'Delete'),
    );
    if (!sure || !mounted) return;
    if (tryTo(context, () => context.store.deleteTransaction(payment.id!))) {
      showNews(context, context.t('Pembayaran dihapus', 'Payment deleted'));
    }
  }

  @override
  Widget build(BuildContext context) {
    final store = context.store;
    final text = TextTheme.of(context);
    final colors = ColorScheme.of(context);
    final muted = text.bodyLarge?.copyWith(color: colors.onSurfaceVariant);
    final found = store.debts.where((d) => d.id == widget.id).firstOrNull;
    if (found != null) _debt = found;
    final debt = _debt;
    final labels = Labels(store);
    // Yang tidak kembali bukan pembayaran, walau utangnya sudah selesai.
    final paid = debt.paid - debt.forgiven;
    final payments = found == null
        ? const <Transaction>[]
        : store.debtPayments(widget.id);
    return SubPage(
      title: debt.lent
          ? context.t('Piutang', 'Money lent')
          : context.t('Utang', 'Debt'),
      bottom: debt.settled
          ? null
          : FilledButton(
              onPressed: () => push<void>(context, PaymentForm(debt: debt)),
              child: Text(
                debt.lent
                    ? context.t('Catat pembayaran', 'Record repayment')
                    : context.t('Bayar utang', 'Make a payment'),
              ),
            ),
      children: [
        Card(
          child: Padding(
            padding: EdgeInsets.all(cardSide(context)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 6,
              children: [
                Text(
                  debt.lent
                      ? context.t(
                          '${debt.person} meminjam dari Anda',
                          '${debt.person} borrowed from you',
                        )
                      : context.t(
                          'Anda meminjam dari ${debt.person}',
                          'You borrowed from ${debt.person}',
                        ),
                  style: text.titleMedium,
                ),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: MoneyText(
                    debt.settled
                        ? store.debtEnd(debt)
                        : context.t(
                            'Sisa ${rupiah(debt.left)}',
                            '${rupiah(debt.left)} left',
                          ),
                    style: text.headlineSmall?.copyWith(
                      color: debt.isGood ? colors.income : colors.expense,
                    ),
                  ),
                ),
                const SizedBox(height: 2),
                Meter(paid / debt.amount),
                const SizedBox(height: 2),
                MoneyText(
                  context.t(
                    'Sudah dibayar ${rupiah(paid)} dari '
                        '${rupiah(debt.amount)}',
                    '${rupiah(paid)} of ${rupiah(debt.amount)} paid',
                  ),
                  style: muted,
                ),
                Text(
                  [
                    context.t(
                      'Dipinjam ${store.fullDate(debt.date)}',
                      'Borrowed ${store.fullDate(debt.date)}',
                    ),
                    if (!debt.settled && debt.due != null) store.debtDue(debt),
                  ].join('. '),
                  style: muted,
                ),
                if (debt.note.isNotEmpty) Text(debt.note, style: muted),
              ],
            ),
          ),
        ),
        if (payments.isNotEmpty) ...[
          Heading(context.t('Pembayaran', 'Payments')),
          CardList(
            children: [
              for (final payment in payments)
                Padding(
                  padding: EdgeInsets.fromLTRB(cardSide(context), 8, 8, 8),
                  child: Row(
                    spacing: 8,
                    children: [
                      Expanded(
                        child: MergeSemantics(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                child: Money(
                                  payment.amount,
                                  style: text.titleMedium,
                                ),
                              ),
                              Text(
                                '${store.dayLabel(payment.date)}, '
                                '${payment.kind == Kind.debt ? labels.details(payment) : store.debtEnd(debt)}',
                                style: muted,
                              ),
                            ],
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: context.t(
                          'Hapus pembayaran ${store.dayInText(payment.date)}',
                          'Delete payment ${store.dayInText(payment.date)}',
                        ),
                        onPressed: () => _deletePayment(payment),
                        icon: const Icon(Icons.delete_outline),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ],
        if (!debt.settled) ...[
          const SizedBox(height: 14),
          Card(
            child: SwitchListTile(
              contentPadding: EdgeInsets.symmetric(
                horizontal: cardSide(context),
                vertical: 4,
              ),
              title: Text(
                context.t('Tampilkan di Beranda', 'Show on Home'),
                style: text.titleMedium,
              ),
              subtitle: Text(
                context.t('Di bagian Jangan lupa', 'Under Do not forget'),
              ),
              value: store.showsOnHome(debt.id!),
              onChanged: (show) =>
                  tryTo(context, () => store.showOnHome(debt.id!, show)),
            ),
          ),
        ],
        const SizedBox(height: 20),
        if (!debt.settled) ...[
          OutlinedButton(
            onPressed: _writeOff,
            child: Text(
              debt.lent
                  ? context.t('Anggap tidak kembali', 'Mark as not paid back')
                  : context.t('Tidak perlu dibayar', 'No need to pay'),
            ),
          ),
          const SizedBox(height: 10),
        ],
        OutlinedButton.icon(
          onPressed: () => push<void>(context, DebtForm(debt: debt)),
          icon: const Icon(Icons.edit_outlined),
          label: Text(context.t('Ubah', 'Edit')),
        ),
        const SizedBox(height: 10),
        DeleteButton(
          label: context.t('Hapus catatan', 'Delete record'),
          onPressed: _delete,
        ),
      ],
    );
  }
}
