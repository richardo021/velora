import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../core/app_scope.dart';
import '../core/fields.dart';
import '../core/form_page.dart';
import '../core/icons.dart';
import '../core/money.dart';
import '../core/preferences.dart';
import '../core/theme.dart';
import '../core/widgets.dart';
import 'account.dart';
import 'account_card.dart';
import 'account_page.dart';
import 'hide_balance.dart';

/// Memilih akun, atau membuat yang baru di tempat.
Future<int?> pickAccount(
  BuildContext context, {
  required String title,
  required int? value,
  bool withGoals = false,
  int? except,
}) {
  final store = context.store;
  final accounts = [
    for (final account in store.accounts)
      if (account.id != except) account,
    if (withGoals) ...store.goals,
  ];
  Account account(int id) => accounts.firstWhere((a) => a.id == id);
  return pickOne(
    context,
    title: title,
    values: [for (final account in accounts) account.id!],
    value: value,
    name: (id) => store.accountName(account(id)),
    detail: (id) => store.shownBalance(account(id).balance),
    icon: (id) => accountIcon(account(id).kind),
    add: (
      label: context.t('Tambah akun', 'Add account'),
      create: () async {
        final before = store.allAccounts;
        await push<void>(context, const AccountPage());
        return store.accounts
            .map((a) => a.id!)
            .where((id) => !before.containsKey(id))
            .firstOrNull;
      },
    ),
  );
}

/// Benar bila uang di akun [id] cukup untuk mengeluarkan [amount]. Bila tidak,
/// pengguna diberi tahu sebelum apa pun tersimpan, supaya saldonya tetap
/// sama dengan uang yang sebenarnya ada. [except] adalah transaksi yang
/// sedang diubah.
bool hasMoney(BuildContext context, int id, int amount, {int? except}) {
  final store = context.store;
  final money = store.moneyIn(id, except: except);
  if (amount <= money) return true;
  final account = store.account(id);
  // Isi tabungan selalu dari uang yang dipindahkan ke sana.
  final saving = account.kind == AccountKind.saving;
  final name = saving
      ? context.t('Tabungan ${account.name}', '${account.name} savings')
      : store.accountName(account);
  final colors = ColorScheme.of(context);
  confirm(
    context,
    icon: (icon: Icons.account_balance_wallet_outlined, color: colors.expense),
    title: context.t('Uang tidak cukup', 'Not enough money'),
    detail: _Shortfall(
      lines: [
        (context.t('Saldo $name', '$name balance'), money),
        (context.t('Mau dipakai', 'Amount to use'), amount),
      ],
      short: amount - money,
    ),
    body: [
      context.t(
        'Pilih akun lain atau kurangi jumlahnya.',
        'Choose another account or lower the amount.',
      ),
      if (!saving)
        context.t(
          'Bila uangnya sebenarnya ada, perbarui dulu saldo $name.',
          'If the money is really there, update the $name balance first.',
        ),
    ].join(' '),
    stay: context.t('Kembali', 'Go back'),
    go: saving ? null : context.t('Perbarui saldo', 'Update balance'),
    warning: false,
  ).then((yes) {
    if (yes && context.mounted) {
      push<void>(context, AccountPage(account: store.account(id)));
    }
  });
  return false;
}

/// Uang yang ada, yang mau dipakai, dan kurangnya, dengan angka yang besar.
/// Dialog mengukur isinya lebih dulu, jadi [Sides] tidak bisa dipakai di sini.
class _Shortfall extends StatelessWidget {
  const _Shortfall({required this.lines, required this.short});

  final List<(String, int)> lines;
  final int short;

  @override
  Widget build(BuildContext context) {
    final colors = ColorScheme.of(context);
    final text = TextTheme.of(context);
    Widget line(String label, int value, {Color? color}) {
      final words = Text(label, style: text.bodyLarge);
      final figure = MoneyText(
        rupiah(value),
        style: text.titleLarge?.copyWith(
          fontWeight: FontWeight.w700,
          color: color,
        ),
      );
      return MergeSemantics(
        child: isCramped(context)
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 2,
                children: [
                  words,
                  FittedBox(fit: BoxFit.scaleDown, child: figure),
                ],
              )
            : Row(
                spacing: 12,
                children: [
                  Expanded(child: words),
                  Flexible(
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: FittedBox(fit: BoxFit.scaleDown, child: figure),
                    ),
                  ),
                ],
              ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: colors.surfaceContainerHigh,
        borderRadius: const .all(.circular(16)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 10,
        children: [
          for (final (label, value) in lines) line(label, value),
          Divider(height: 8, color: colors.outlineVariant),
          line(context.t('Kurang', 'Short by'), short, color: colors.expense),
        ],
      ),
    );
  }
}

/// Tempat pengguna menyimpan uangnya, dan isinya sekarang.
class AccountsPage extends StatelessWidget {
  const AccountsPage({super.key});

  void _move(BuildContext context, int from, int to) =>
      tryTo(context, () => context.store.arrangeAccounts(from, to));

  @override
  Widget build(BuildContext context) {
    final accounts = context.store.accounts;
    return SubPage(
      title: context.t('Akun dan saldo', 'Accounts'),
      action: const HideBalanceButton(),
      bottom: FilledButton.icon(
        onPressed: () => push<void>(context, const AccountPage()),
        icon: const Icon(Icons.add),
        label: Text(context.t('Tambah akun', 'Add account')),
      ),
      // Ditahan dulu baru ikut digeser, supaya halamannya tetap bisa digulir.
      // Pembaca layar mendapat pilihan untuk memindahkannya.
      list: (padding) => ReorderableListView(
        padding: padding,
        onReorderStart: (_) => HapticFeedback.mediumImpact(),
        onReorderItem: (from, to) => _move(context, from, to),
        proxyDecorator: (card, _, held) => ScaleTransition(
          scale: Tween<double>(begin: 1, end: 1.04).animate(held),
          child: Material(type: MaterialType.transparency, child: card),
        ),
        header: Text(
          [
            context.t(
              'Tekan sebuah akun untuk menyamakan saldonya dengan uang yang '
                  'benar-benar ada.',
              'Tap an account to match its balance with the money you really '
                  'have.',
            ),
            if (accounts.length > 1)
              context.t(
                'Tahan lalu geser untuk mengubah urutannya.',
                'Hold and drag to change the order.',
              ),
          ].join(' '),
          style: TextTheme.of(context).bodyLarge,
        ),
        children: [
          for (final account in accounts)
            Center(
              key: ValueKey(account.id),
              child: Container(
                constraints: const BoxConstraints(
                  maxWidth: AccountCard.maxWidth,
                ),
                margin: const EdgeInsets.only(top: 16),
                child: AccountButton(
                  account,
                  onTap: () =>
                      push<void>(context, AccountPage(account: account)),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
