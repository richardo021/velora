import 'package:material_ui/material_ui.dart' show IconData, Icons;

import '../accounts/account.dart';
import '../core/icons.dart';
import '../core/store.dart';
import '../core/words.dart';
import '../debts/debt.dart';
import '../debts/debts_page.dart';
import 'category.dart';
import 'transaction.dart';

extension MethodName on Store {
  String methodName(Method method) => switch (method) {
    Method.cash => t('Tunai', 'Cash'),
    Method.qris => 'QRIS',
    Method.debit => t('Kartu debit', 'Debit card'),
    Method.credit => t('Kartu kredit', 'Credit card'),
    Method.transfer => t('Transfer bank', 'Bank transfer'),
    Method.wallet => t('Dompet digital', 'E-wallet'),
  };
}

/// Sebutan untuk setiap transaksi. Nama akun, kategori, dan utang diambil
/// sekali untuk seluruh daftar.
class Labels {
  Labels(this.store)
    : accounts = store.allAccounts,
      categories = store.allCategories,
      _debts = {for (final debt in store.debts) debt.id!: debt};

  final Store store;
  final Map<int, Account> accounts;
  final Map<int, Category> categories;
  final Map<int, Debt> _debts;

  String account(int id) => store.accountName(accounts[id]!);

  String category(Transaction t) =>
      store.categoryName(categories[t.categoryId]!);

  Debt debt(Transaction t) => _debts[t.debtId]!;

  bool _isSaving(int? id) => accounts[id]?.kind == AccountKind.saving;

  /// Jenis transaksi, misalnya "Pengeluaran" atau "Bayar utang".
  String kind(Transaction t) {
    final s = store.t;
    switch (t.kind) {
      case Kind.expense:
        return s('Pengeluaran', 'Expense');
      case Kind.income:
        return s('Pemasukan', 'Income');
      case Kind.transfer:
        if (_isSaving(t.toId)) return s('Menabung', 'Saved');
        if (_isSaving(t.fromId)) return s('Ambil tabungan', 'From savings');
        return 'Transfer';
      case Kind.debt:
        final debt = this.debt(t);
        return switch ((debt.lent, store.isPayment(t, debt))) {
          (false, false) => s('Pinjam uang', 'Borrowed'),
          (false, true) => s('Bayar utang', 'Paid debt'),
          (true, false) => s('Meminjamkan', 'Lent'),
          (true, true) => s('Terima pembayaran', 'Got paid back'),
        };
    }
  }

  IconData icon(Transaction t) => switch (t.kind) {
    _ when t.debtId != null => Icons.handshake_outlined,
    Kind.expense || Kind.income => categoryIcon(categories[t.categoryId]!.icon),
    Kind.transfer =>
      _isSaving(t.toId) || _isSaving(t.fromId)
          ? accountIcon(AccountKind.saving)
          : Icons.swap_horiz,
    Kind.debt => Icons.handshake_outlined,
  };

  /// Baris pertama di daftar.
  String title(Transaction t) => switch (t.kind) {
    Kind.expense || Kind.income when t.debtId != null =>
      '${store.debtEnd(debt(t), short: false)}, '
          '${debt(t).person}',
    Kind.expense || Kind.income => t.note.isEmpty ? category(t) : t.note,
    Kind.transfer => kind(t),
    Kind.debt => '${kind(t)}, ${debt(t).person}',
  };

  /// Baris kedua di daftar.
  String details(Transaction t, {bool withAccount = true}) => switch (t.kind) {
    Kind.expense || Kind.income => [
      if (t.note.isNotEmpty || t.debtId != null) category(t),
      if (withAccount && (t.fromId ?? t.toId) != null)
        account((t.fromId ?? t.toId)!),
    ].join(', '),
    Kind.transfer => store.t(
      '${account(t.fromId!)} ke ${account(t.toId!)}',
      '${account(t.fromId!)} to ${account(t.toId!)}',
    ),
    Kind.debt => account((t.fromId ?? t.toId)!),
  };
}
