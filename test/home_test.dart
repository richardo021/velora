import 'dart:math';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show Divider, Icons;
import 'package:money_app/accounts/account.dart';
import 'package:money_app/accounts/account_card.dart';
import 'package:money_app/accounts/account_page.dart';
import 'package:money_app/accounts/accounts_page.dart';
import 'package:money_app/budgets/budget.dart';
import 'package:money_app/core/dates.dart';
import 'package:money_app/core/preferences.dart';
import 'package:money_app/core/store.dart';
import 'package:money_app/core/theme.dart';
import 'package:money_app/core/widgets.dart';
import 'package:money_app/health/health_card.dart';
import 'package:money_app/health/health_page.dart';
import 'package:money_app/debts/debt.dart';
import 'package:money_app/home/balance_hero.dart';
import 'package:money_app/home/card_deck.dart';
import 'package:money_app/home/quick_actions.dart';
import 'package:money_app/reports/period_chart.dart';
import 'package:money_app/transactions/transaction.dart';
import 'package:money_app/transactions/transaction_page.dart';

import 'app_tester.dart';
import 'helpers.dart';
import 'sample.dart';

void main() {
  setUpApp();

  Finder textIn(Type card, String text) =>
      find.descendant(of: find.byType(card), matching: find.text(text));

  String spoken(WidgetTester tester, String name) =>
      tester.getSemantics(onHero(name)).label;

  testWidgets('kartu saldo: tanggal, saldo tanpa tabungan, dan uang bulan '
      'ini', (tester) async {
    store
      ..earn(5000000)
      ..spend(1250000)
      ..spend(99000, date: DateTime(2026, 11, 30));
    final goal = store.saveAccount(
      const Account(name: 'Laptop', kind: AccountKind.saving, target: 9000000),
    );
    store.move(600000, store.cash, goal);
    await tester.openApp();
    expect(onHero('Minggu, 20 Desember'), findsOne);
    expect(onHero('Rp3.051.000'), findsOne);
    expect(spoken(tester, 'Saldo'), 'Saldo\n3051000 rupiah');
    expect(
      spoken(tester, 'Masuk Bulan Ini'),
      'Masuk Bulan Ini\n5000000 rupiah',
    );
    expect(
      spoken(tester, 'Keluar Bulan Ini'),
      'Keluar Bulan Ini\n1250000 rupiah',
    );

    await tester.openAccounts();
    expect(find.byType(AccountsPage), findsOne);
  });

  testWidgets('kartu saldo selebar layar, mulai dari tepi paling atasnya', (
    tester,
  ) async {
    store
      ..earn(5000000)
      ..spend(1250000);
    tester.view.padding = const FakeViewPadding(top: 40);
    await tester.openApp();
    final card = tester.getRect(find.byType(BalanceHero));
    expect((card.left, card.top, card.right), (0, 0, 411));

    // Tanggal di kiri atas dan mata di kanan atas, tidak tertutup jam HP.
    final date = tester.getRect(onHero('Minggu, 20 Desember'));
    final button = tester.getRect(hideButton);
    expect((date.left, button.right), (20, 411 - 20));
    expect(min(date.top, button.top), greaterThanOrEqualTo(40));
    // Saldonya di tengah. Di bawahnya, yang masuk di kiri dan yang keluar di
    // kanan.
    for (final text in ['Saldo', 'Rp3.750.000']) {
      expect(
        tester.getCenter(onHero(text)).dx,
        moreOrLessEquals(411 / 2, epsilon: 0.5),
      );
    }
    // Ruang yang lega di atas dan di bawahnya.
    final name = tester.getRect(onHero('Saldo'));
    final amount = tester.getRect(onHero('Rp3.750.000'));
    final line = tester.getCenter(find.byType(Divider).first);
    expect(name.top - button.bottom, greaterThanOrEqualTo(20));
    expect(amount.top - name.bottom, greaterThanOrEqualTo(6));
    expect(line.dy - amount.bottom, greaterThanOrEqualTo(45));

    final income = tester.getRect(onHero('Rp5.000.000'));
    final expense = tester.getRect(onHero('Rp1.250.000'));
    expect(income.right, lessThan(411 / 2));
    expect(expense.left, greaterThan(411 / 2));
    expect(income.top, moreOrLessEquals(expense.top, epsilon: 1));
  });

  for (final brightness in Brightness.values) {
    testWidgets('jam HP terbaca di atas kartu saldo dan setelah halamannya '
        'digulir: ${brightness.name}', (tester) async {
      fillApp(store);
      tester.view.padding = const FakeViewPadding(top: 40);
      await tester.openApp(brightness: brightness);
      Brightness? clock() => SystemChrome.latestStyle?.statusBarIconBrightness;
      final onPage = brightness == Brightness.light
          ? Brightness.dark
          : Brightness.light;
      // Di atas gradasinya yang gelap.
      expect(clock(), Brightness.light);

      Future<Uint8List> behindClock() async =>
          (await tester.pixels()).buffer.asUint8List(0, 411 * 40 * 4);
      final page = tester
          .state<ScrollableState>(find.byType(Scrollable).hitTestable().first)
          .position;
      final seen = <Uint8List>[];
      for (final at in [600.0, 760.0]) {
        page.jumpTo(at);
        await tester.pumpAndSettle();
        expect(clock(), onPage);
        seen.add(await behindClock());
      }
      // Kartu dan tulisan yang lewat di sana tertutup latar halaman, sama
      // seperti di menu lain.
      await tester.openMenu('Riwayat');
      expect(clock(), onPage);
      for (final top in seen) {
        expect(top, await behindClock());
      }
    });
  }

  testWidgets('uang masuk dan keluar bulan ini memuat utang piutang', (
    tester,
  ) async {
    store
      ..earn(1000000)
      ..spend(200000)
      ..saveDebt(
        Debt(
          person: 'Albert',
          amount: 300000,
          date: today,
          accountId: store.cash,
        ),
      )
      ..saveDebt(
        Debt(
          lent: true,
          person: 'Siti',
          amount: 50000,
          date: today,
          accountId: store.cash,
        ),
      );
    await tester.openApp();
    expect(spoken(tester, 'Masuk Bulan Ini'), endsWith('1300000 rupiah'));
    expect(spoken(tester, 'Keluar Bulan Ini'), endsWith('250000 rupiah'));
  });

  testWidgets('yang tidak kembali dan tidak perlu dibayar tidak mengubah '
      'angka bulan ini di beranda', (tester) async {
    store.earn(1000000);
    final lent = store.saveDebt(
      Debt(
        lent: true,
        person: 'Citra',
        amount: 50000,
        date: today,
        accountId: store.cash,
      ),
    );
    final owed = store.saveDebt(
      Debt(person: 'Dono', amount: 300000, date: today),
    );
    store
      ..writeOffDebt(lent)
      ..writeOffDebt(owed);
    await tester.openApp();
    expect(spoken(tester, 'Masuk Bulan Ini'), endsWith('1000000 rupiah'));
    expect(spoken(tester, 'Keluar Bulan Ini'), endsWith('50000 rupiah'));
    expect(store.totalBalance, 950000);
  });

  testWidgets('uang yang masuk hijau dan plus, yang keluar merah dan minus', (
    tester,
  ) async {
    store
      ..earn(1000000)
      ..spend(200000);
    final lent = Debt(
      lent: true,
      person: 'Siti',
      amount: 50000,
      date: today,
      accountId: store.cash,
    );
    store
      ..saveDebt(lent)
      ..saveDebt(
        Debt(
          person: 'Albert',
          amount: 300000,
          date: today,
          accountId: store.cash,
        ),
      );
    await tester.openApp();
    final colors = appTheme(Brightness.light).colorScheme;
    for (final (amount, color) in [
      // Bayar Albert dan Tagih Siti di Jangan lupa.
      ('-Rp300.000', colors.expense),
      ('+Rp50.000', colors.income),
      ('+Rp1.000.000', colors.income),
      ('-Rp200.000', colors.expense),
      // Meminjam dari Albert, dan meminjamkan ke Siti.
      ('+Rp300.000', colors.income),
      ('-Rp50.000', colors.expense),
    ]) {
      await tester.reveal(find.text(amount));
      expect(
        tester.widget<Text>(find.text(amount)).style?.color,
        color,
        reason: amount,
      );
    }
  });

  testWidgets('utang yang sudah lunas menjadi hijau', (tester) async {
    final id = store.saveDebt(
      Debt(
        person: 'Albert',
        amount: 300000,
        date: today,
        accountId: store.cash,
      ),
    );
    await tester.openApp();
    final colors = appTheme(Brightness.light).colorScheme;
    Color? colorOf(String text) =>
        tester.widget<Text>(find.text(text)).style?.color;
    await tester.tapText('Bayar Albert');
    expect(colorOf('Sisa Rp300.000'), colors.expense);
    store.payDebt(id, amount: 300000, date: today, accountId: store.cash);
    await tester.pumpAndSettle();
    expect(colorOf('Lunas'), colors.income);
    await tester.goBack();
    // Transaksinya tetap mengikuti arah uangnya.
    await tester.reveal(find.text('+Rp300.000'));
    expect(colorOf('+Rp300.000'), colors.income);
    expect(colorOf('-Rp300.000'), colors.expense);
    await tester.openMenu('Rencana');
    await tester.tapText('Utang dan piutang');
    expect(colorOf('Rp300.000'), colors.income);
  });

  testWidgets('kartu akun tidak ditampilkan di beranda, tetapi ada di balik '
      'kartu saldo', (tester) async {
    store
      ..saveAccount(
        const Account(name: 'GoPay', kind: AccountKind.wallet),
        balance: 450000,
      )
      ..earn(1200000);
    await tester.openApp();
    expect(find.byType(CardDeck), findsNothing);
    expect(find.text('Rp450.000'), findsNothing);

    await tester.openAccounts();
    expect(find.byType(AccountCard), findsExactly(2));
    expect(find.text('Rp450.000'), findsOne);
    expect(find.text('Rp1.200.000'), findsOne);
  });

  testWidgets('tombol mata menutup saldo dan semua kartu, dan pilihannya '
      'diingat', (tester) async {
    showCards();
    store
      ..saveAccount(
        const Account(name: 'GoPay', kind: AccountKind.wallet),
        balance: 450000,
      )
      ..earn(5000000)
      ..spend(1250000);
    final semantics = tester.ensureSemantics();
    await tester.openApp();
    expect(onHero('Rp4.200.000'), findsOne);

    await tester.touch(hideButton);
    // Titiknya sama banyak, supaya besar uangnya tidak tertebak.
    expect(onHero('Rp••••••'), findsExactly(3));
    expect(
      find.descendant(
        of: find.byType(CardDeck),
        matching: find.textContaining(RegExp(r'\d')),
      ),
      findsNothing,
    );
    expect(spoken(tester, 'Saldo'), 'Saldo\ndisembunyikan');
    expect(spoken(tester, 'Masuk Bulan Ini'), endsWith('disembunyikan'));
    expect(spoken(tester, 'Keluar Bulan Ini'), endsWith('disembunyikan'));
    expect(
      tester.getSemantics(find.byType(CardDeck)).value,
      'Uang Tunai, disembunyikan, 1 dari 2',
    );

    // Aplikasinya ditutup, lalu dibuka lagi.
    await tester.pumpWidget(const SizedBox());
    store = Store(store.db, now: () => now);
    await tester.openApp();
    expect(onHero('Rp••••••'), findsExactly(3));
    await tester.touch(showButton);
    expect(onHero('Rp4.200.000'), findsOne);
    semantics.dispose();
  });

  testWidgets('tiga aksi cepat, dengan Scan struk di tengah', (tester) async {
    await tester.openApp();
    final names = find.descendant(
      of: find.byType(QuickActions),
      matching: find.byType(Text),
    );
    expect(
      [for (final name in tester.widgetList<Text>(names)) name.data],
      ['Uang masuk', 'Scan struk', 'Uang keluar'],
    );
    expect(
      tester.getCenter(textIn(QuickActions, 'Scan struk')).dx,
      moreOrLessEquals(tester.getCenter(find.byType(QuickActions)).dx),
    );

    for (final (name, kind) in [
      ('Uang masuk', Kind.income),
      ('Uang keluar', Kind.expense),
    ]) {
      await tester.tapText(name);
      expect(
        tester.widget<TransactionPage>(find.byType(TransactionPage)).kind,
        kind,
      );
      await tester.goBack();
    }
    await tester.tapText('Scan struk');
    expect(find.text('Ambil foto'), findsOne);
  });

  for (final (size, width) in [
    for (final size in TextSize.values) (size, 411.0),
    (TextSize.extraLarge, 360.0),
  ]) {
    testWidgets(
      'kepala beranda dan aksi cepat rata tengah: ${size.name}, $width',
      (tester) async {
        store
          ..set('textSize', size.name)
          ..earn(7350000)
          ..spend(6149150);
        await tester.openApp(size: Size(width, 800));
        final middle = tester.getCenter(find.byType(BalanceHero)).dx;
        double center(String name) => tester.getCenter(find.text(name)).dx;
        expect(center('Scan struk'), closeTo(middle, 24));
        expect(
          (center('Uang masuk') + center('Uang keluar')) / 2,
          closeTo(middle, 8),
        );
        final flows = [
          for (final name in ['Masuk Bulan Ini', 'Keluar Bulan Ini'])
            tester.getRect(
              find
                  .ancestor(
                    of: find.text(name),
                    matching: find.byType(MergeSemantics),
                  )
                  .first,
            ),
        ];
        final area = flows.first.expandToInclude(flows.last);
        expect(area.center.dx, closeTo(middle, 8));
      },
    );
  }

  testWidgets(
    'uang masuk dari aksi cepat langsung tercatat sebagai pemasukan',
    (tester) async {
      await tester.openApp();
      await tester.tapText('Uang masuk');
      await tester.fill('Jumlah', '250000');
      await tester.tapText('Gaji');
      await tester.tapText('Simpan');
      final saved = store.recentTransactions(5).single;
      expect((saved.kind, saved.amount), (Kind.income, 250000));
      expect(store.totalBalance, 250000);
    },
  );

  testWidgets('grafiknya ada di Laporan, bukan di beranda', (tester) async {
    fillApp(store);
    await tester.openApp();
    final page = tester
        .state<ScrollableState>(find.byType(Scrollable).hitTestable().first)
        .position;
    for (var at = 0.0; at < page.maxScrollExtent; at += 400) {
      page.jumpTo(at);
      await tester.pumpAndSettle();
      expect(find.byType(PeriodChart), findsNothing);
    }
    await tester.openMenu('Laporan');
    expect(find.byType(PeriodChart), findsWidgets);
  });

  testWidgets('pengguna baru diberi tahu cara mulai', (tester) async {
    await tester.openApp();
    expect(find.text('Kesehatan keuangan'), findsNothing);
    await tester.reveal(find.text('Belum ada catatan'));
    expect(find.textContaining('Tekan Uang masuk'), findsOne);

    await tester.tapText('Isi saldo Anda');
    expect(find.byType(AccountsPage), findsOne);
    await tester.goBack();
    store.earn(50000);
    await tester.pumpAndSettle();
    expect(find.text('Isi saldo Anda'), findsNothing);
    store.spend(60000);
    await tester.pumpAndSettle();
    expect(find.text('Isi saldo Anda'), findsNothing);
  });

  testWidgets('catatan yang rusak diberi tahu, bukan hilang diam-diam', (
    tester,
  ) async {
    store = Store(store.db, now: () => now, damaged: true);
    await tester.openApp();
    expect(find.text('Catatan lama tidak bisa dibuka'), findsOne);
  });

  testWidgets('transaksi terakhir memakai tanggal, bukan Kemarin', (
    tester,
  ) async {
    store
      ..spend(1000, note: 'Koran')
      ..spend(2000, date: DateTime(2026, 12, 19), note: 'Roti');
    await tester.openApp();
    await tester.reveal(find.text('Roti'));
    expect(find.textContaining(RegExp(r'20 Des\b')), findsOne);
    expect(find.textContaining(RegExp(r'19 Des\b')), findsOne);
    expect(find.textContaining('Kemarin'), findsNothing);
    expect(find.textContaining('Hari ini'), findsNothing);
  });

  testWidgets('sepuluh transaksi terakhir, sisanya lewat Lihat semua', (
    tester,
  ) async {
    for (var i = 1; i <= 11; i++) {
      store.spend(1000, date: DateTime(2026, 12, i), note: 'Belanja $i');
    }
    await tester.openApp();
    await tester.reveal(find.text('Belanja 11'));
    await tester.reveal(find.text('Belanja 2'));
    expect(find.text('Belanja 1'), findsNothing);
    await tester.tapText('Lihat semua');
    await tester.reveal(find.text('Belanja 1'));
  });

  testWidgets('pilihan kartu tetap ada setelah menggulir jauh', (tester) async {
    showCards();
    fillApp(store);
    await tester.openApp();
    final page = find.byType(Scrollable).hitTestable().first;
    void scrollTo(double at) =>
        tester.state<ScrollableState>(page).position.jumpTo(at);
    await tester.drag(find.byType(CardDeck), const Offset(0, -150));
    await tester.pumpAndSettle();
    final card = tester.getSemantics(find.bySemanticsLabel('Kartu akun')).value;
    expect(card, contains('2 dari'));

    scrollTo(tester.state<ScrollableState>(page).position.maxScrollExtent);
    await tester.pumpAndSettle();
    scrollTo(0);
    await tester.pumpAndSettle();
    expect(
      tester.getSemantics(find.bySemanticsLabel('Kartu akun')).value,
      card,
    );
  });

  testWidgets('kesehatan keuangan menyebut keadaan dan alasannya', (
    tester,
  ) async {
    store
      ..earn(1000000)
      ..spend(400000)
      ..saveBudget(const Budget(period: Period.month, amount: 300000));
    await tester.openApp();
    await tester.reveal(find.text('Kesehatan keuangan'));
    expect(find.text('Perlu perhatian'), findsOne);
    expect(find.text('1 anggaran melewati batas.'), findsOne);
    expect(find.byIcon(Icons.dangerous), findsOne);
    expect(
      tester.getCenter(find.byType(HealthGauge)).dx,
      tester.getCenter(find.byType(HealthCard)).dx,
    );

    await tester.tapText('Kesehatan keuangan');
    expect(find.byType(HealthPage), findsOne);
    expect(find.textContaining('memakai 40% dari pemasukan'), findsOne);
    expect(find.text('Belum bisa dinilai'), findsNWidgets(2));
    await tester.tapText('1 anggaran melewati batas.');
    expect(find.text('Tambah anggaran'), findsOne);
  });

  testWidgets('yang baru punya satu akun diajak menambah rekening', (
    tester,
  ) async {
    store.earn(50000);
    await tester.openApp();
    await tester.tapText('Tambah rekening atau dompet');
    expect(find.byType(AccountPage), findsOne);
    await tester.tapText('SeaBank');
    await tester.tapText('Simpan');
    expect(store.accounts, hasLength(2));
    await tester.reveal(find.text('Mulai menabung'));
    expect(find.text('Tambah rekening atau dompet'), findsNothing);
  });

  testWidgets('kemajuan tabungan dan anggaran terlihat di beranda', (
    tester,
  ) async {
    final goal = store.saveAccount(
      const Account(name: 'Laptop', kind: AccountKind.saving, target: 1000000),
    );
    store
      ..earn(2000000)
      ..move(250000, store.cash, goal)
      ..spend(300000)
      ..saveBudget(const Budget(period: Period.month, amount: 1000000));
    await tester.openApp();
    await tester.reveal(find.text('Laptop'));
    expect(find.text('25%'), findsOne);
    await tester.reveal(find.text('Sisa Rp700.000'));
    expect(find.byType(Meter), findsWidgets);
  });
}
