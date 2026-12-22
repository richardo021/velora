import 'dart:math';

import 'package:material_ui/material_ui.dart';

import '../accounts/account.dart';
import '../accounts/account_page.dart';
import '../accounts/accounts_page.dart';
import '../budgets/budget.dart';
import '../budgets/budgets_page.dart';
import '../core/app_scope.dart';
import '../core/dates.dart';
import '../core/form_page.dart';
import '../core/icons.dart';
import '../core/money.dart';
import '../core/theme.dart';
import '../core/widgets.dart';
import '../core/words.dart';
import '../debts/debt.dart';
import '../debts/debts_page.dart';
import '../health/health.dart';
import '../health/health_card.dart';
import '../recurring/recurring.dart';
import '../savings/goals_page.dart';
import '../transactions/category.dart';
import '../transactions/labels.dart';
import '../transactions/transaction.dart';
import '../transactions/transaction_list.dart';
import '../transactions/transaction_page.dart';
import 'balance_hero.dart';
import 'card_deck.dart';
import 'goal_swiper.dart';
import 'quick_actions.dart';
import 'status_bar_cover.dart';

/// Keadaan keuangan pengguna dalam satu halaman.
class HomePage extends StatefulWidget {
  const HomePage({super.key, required this.onSeeAll});

  /// Membuka riwayat.
  final VoidCallback onSeeAll;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage>
    with SingleTickerProviderStateMixin {
  /// Hanya sekali saat dibuka, jadi yang digulir kemudian langsung terlihat.
  late final _opening = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 700),
  )..forward();

  @override
  void dispose() {
    _opening.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = context.store;
    final today = store.today;
    final recent = store.recentTransactions(10);
    final balance = store.totalBalance;
    final budget = store.mainBudget;
    final goals = store.goals;
    final recurring = store.dueRecurring;
    final debts = [
      for (final debt in store.debts)
        if (!debt.settled && store.showsOnHome(debt.id!)) debt,
    ];
    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(
          // Lukisannya tidak perlu diulang selama halamannya digulir.
          child: RepaintBoundary(
            child: BalanceHero(
              balance: balance,
              totals: store.moneyFlow(spanOf(Period.month, today)),
            ),
          ),
        ),
        const StatusBarCover(),
        SliverSafeArea(
          top: false,
          bottom: false,
          sliver: SliverPadding(
            padding: pagePadding(context).copyWith(top: 20),
            sliver: SliverList.list(
              children: _rising([
                if (store.damaged) ...[
                  Message(
                    mood: Mood.problem,
                    title: context.t(
                      'Catatan lama tidak bisa dibuka',
                      'Your old records could not be opened',
                    ),
                    body: context.t(
                      'Berkasnya rusak dan disimpan terpisah. Bila punya cadangan, '
                          'pulihkan lewat menu Setelan.',
                      'The file is damaged and was set aside. If you have a backup, '
                          'restore it in Settings.',
                    ),
                  ),
                  const SizedBox(height: 16),
                ],
                if (showsCardsOnHome) ...[
                  CardDeck(store.accounts),
                  const SizedBox(height: 18),
                ],
                const QuickActions(),
                if (balance == 0 && recent.isEmpty) ...[
                  const SizedBox(height: 14),
                  Card(
                    child: MenuRow(
                      icon: Icons.account_balance_wallet_outlined,
                      title: context.t('Isi saldo Anda', 'Set your balance'),
                      detail: context.t(
                        'Cocokkan dengan uang yang Anda punya sekarang',
                        'Match it with the money you have now',
                      ),
                      onTap: () => push<void>(context, const AccountsPage()),
                    ),
                  ),
                ],
                if (recurring.isNotEmpty || debts.isNotEmpty) ...[
                  Heading(context.t('Jangan lupa', 'Do not forget')),
                  CardList(
                    children: [
                      for (final item in recurring) _DueRow(item),
                      if (recurring.fold(
                            0,
                            (sum, item) => sum + item.missed(today),
                          ) >
                          1)
                        _SkipAll(recurring),
                      for (final debt in debts)
                        DebtRow(
                          debt,
                          title: debt.lent
                              ? context.t(
                                  'Tagih ${debt.person}',
                                  'Collect from ${debt.person}',
                                )
                              : context.t(
                                  'Bayar ${debt.person}',
                                  'Pay ${debt.person}',
                                ),
                        ),
                    ],
                  ),
                ],
                if (store.health case final health?) ...[
                  const SizedBox(height: 14),
                  HealthCard(health),
                ],
                if (budget != null) ...[
                  const SizedBox(height: 14),
                  Card(
                    child: TapRow(
                      onTap: () => push<void>(context, const BudgetsPage()),
                      child: BudgetView(budget),
                    ),
                  ),
                ],
                if (recent.isEmpty)
                  EmptyNote(
                    title: context.t('Belum ada catatan', 'No records yet'),
                    body: context.t(
                      'Tekan Uang masuk atau Uang keluar untuk mulai mencatat, atau '
                          'Scan struk untuk memfoto struk belanja.',
                      'Tap Money in or Money out to start, or Scan receipt to take a '
                          'photo of one.',
                    ),
                  )
                else ...[
                  Heading(
                    context.t('Transaksi terakhir', 'Latest records'),
                    action: (
                      label: context.t('Lihat semua', 'See all'),
                      onPressed: widget.onSeeAll,
                    ),
                  ),
                  TransactionList(recent, labels: Labels(store)),
                ],
                if (goals.isNotEmpty) ...[
                  Heading(context.t('Tabungan', 'Savings')),
                  GoalSwiper(goals),
                ],
                if (recent.isNotEmpty &&
                    (store.accounts.length == 1 ||
                        budget == null ||
                        goals.isEmpty)) ...[
                  Heading(context.t('Langkah berikutnya', 'Next steps')),
                  CardList(
                    children: [
                      if (store.accounts.length == 1)
                        MenuRow(
                          icon: Icons.add_card,
                          title: context.t(
                            'Tambah rekening atau dompet',
                            'Add a bank or e-wallet',
                          ),
                          detail: context.t(
                            'Supaya semua uang Anda terlihat di sini',
                            'So all your money shows here',
                          ),
                          onTap: () => push<void>(context, const AccountPage()),
                        ),
                      if (budget == null)
                        MenuRow(
                          icon: Icons.pie_chart_outline,
                          title: context.t('Buat anggaran', 'Make a budget'),
                          detail: context.t(
                            'Supaya belanja tidak kebablasan',
                            'So you do not overspend',
                          ),
                          onTap: () => push<void>(context, const BudgetForm()),
                        ),
                      if (goals.isEmpty)
                        MenuRow(
                          icon: Icons.savings_outlined,
                          title: context.t('Mulai menabung', 'Start saving'),
                          detail: context.t(
                            'Untuk laptop, liburan, atau dana darurat',
                            'For a laptop, a holiday, or emergencies',
                          ),
                          onTap: () => push<void>(context, const GoalForm()),
                        ),
                    ],
                  ),
                ],
              ]),
            ),
          ),
        ),
      ],
    );
  }

  /// Bagian halamannya naik satu per satu saat dibuka.
  List<Widget> _rising(List<Widget> parts) => [
    for (final (i, part) in parts.indexed)
      _Rise(
        CurvedAnimation(
          parent: _opening,
          curve: Interval(min(i * 0.08, 0.5), 1, curve: Curves.easeOutCubic),
        ),
        child: part,
      ),
  ];
}

class _Rise extends StatelessWidget {
  const _Rise(this.shown, {required this.child});

  final Animation<double> shown;
  final Widget child;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: shown,
    child: child,
    builder: (context, child) => Transform.translate(
      offset: Offset(0, 24 * (1 - shown.value)),
      child: Opacity(opacity: shown.value, child: child),
    ),
  );
}

/// Melewati semua transaksi rutin yang menunggu. Utang tidak ikut.
class _SkipAll extends StatelessWidget {
  const _SkipAll(this.items);

  final List<Recurring> items;

  void _skip(BuildContext context) {
    final store = context.store;
    if (!tryTo(context, () => store.skipAllRecurring(items))) return;
    showNews(
      context,
      context.t(
        'Semua transaksi rutin yang menunggu dilewati.',
        'All waiting recurring records were skipped.',
      ),
      undo: () => store.write(() => items.forEach(store.saveRecurring)),
    );
  }

  @override
  Widget build(BuildContext context) => TextButton(
    onPressed: () => _skip(context),
    child: Text(context.t('Lewati semua', 'Skip all')),
  );
}

/// Transaksi rutin yang sudah waktunya dicatat.
class _DueRow extends StatelessWidget {
  const _DueRow(this.item);

  final Recurring item;

  void _skip(BuildContext context) {
    final store = context.store;
    if (!tryTo(context, () => store.skipRecurring(item))) return;
    final next = store.dayInText(item.occurrence(1));
    showNews(
      context,
      context.t(
        '${item.name} dilewati. Berikutnya $next.',
        '${item.name} skipped. Next is $next.',
      ),
      undo: () => store.saveRecurring(item),
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = context.store;
    final text = TextTheme.of(context);
    final colors = ColorScheme.of(context);
    final missed = item.missed(store.today);
    final since = store.dayInText(item.next);
    final icon = store.allCategories[item.categoryId]!.icon;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        cardSide(context),
        14,
        cardSide(context),
        10,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 8,
        children: [
          MergeSemantics(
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
                          missed > 1
                              ? context.t(
                                  '$missed kali sejak $since',
                                  '$missed times since $since',
                                )
                              : store.dayLabel(item.next),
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
          ),
          LayoutBuilder(
            builder: (context, room) => TwoButtons(
              small: true,
              room: room.maxWidth,
              other: (context.t('Lewati', 'Skip'), () => _skip(context)),
              main: (
                item.income
                    ? context.t('Catat', 'Record')
                    : context.t('Bayar', 'Pay'),
                () => push<void>(context, TransactionPage(recurring: item)),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
