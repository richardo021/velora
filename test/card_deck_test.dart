import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:money_app/accounts/account.dart';
import 'package:money_app/accounts/account_card.dart';
import 'package:money_app/accounts/account_page.dart';
import 'package:money_app/accounts/cash_card.dart';
import 'package:money_app/core/widgets.dart';
import 'package:money_app/home/card_deck.dart';

import 'app_tester.dart';
import 'helpers.dart';

/// Kartu terdepan, yaitu satu-satunya yang tengahnya tidak tertutup.
final _front = find.descendant(
  of: find
      .descendant(of: find.byType(CardDeck), matching: find.byType(Pressable))
      .hitTestable(),
  matching: find.byType(AccountCard),
);

extension on WidgetTester {
  String get front => widget<AccountCard>(_front).account.name;

  Future<void> swipe(double dy) async {
    await drag(find.byType(CardDeck), Offset(0, dy));
    await pumpAndSettle();
  }

  double get scrolled =>
      state<ScrollableState>(find.byType(Scrollable).hitTestable().first)
          .position
          .pixels;

  SemanticsNode get spoken => getSemantics(find.byType(CardDeck));
}

void main() {
  setUpApp();
  setUp(showCards);

  void addCards() => store
    ..saveAccount(
      const Account(name: 'GoPay', kind: AccountKind.wallet),
      balance: 450000,
    )
    ..saveAccount(
      const Account(name: 'BRI', kind: AccountKind.bank),
      balance: 2500000,
    );

  testWidgets('digeser ke atas untuk kartu berikutnya, ke bawah untuk yang '
      'sebelumnya', (tester) async {
    addCards();
    final cash = store.accounts.first.name;
    await tester.openApp();
    expect(tester.front, cash);
    await tester.swipe(-150);
    expect(tester.front, 'GoPay');
    await tester.swipe(-150);
    expect(tester.front, 'BRI');
    await tester.swipe(150);
    expect(tester.front, 'GoPay');
    expect(tester.scrolled, 0);
  });

  testWidgets('satu geseran hanya memindahkan satu kartu', (tester) async {
    addCards();
    await tester.openApp();
    await tester.fling(find.byType(CardDeck), const Offset(0, -400), 5000);
    await tester.pumpAndSettle();
    expect(tester.front, 'GoPay');
  });

  testWidgets('geseran pendek dan yang dibatalkan kembali ke kartu semula', (
    tester,
  ) async {
    addCards();
    await tester.openApp();
    await tester.swipe(-70);
    expect(tester.front, store.accounts.first.name);

    // Naik lebih dari setengah jalan, lalu dilempar kembali ke bawah.
    final finger = await tester.startGesture(
      tester.getCenter(find.byType(CardDeck)),
    );
    const moves = [-30.0, -60.0, -60.0, -40.0, 15.0, 15.0, 15.0];
    for (final (i, dy) in moves.indexed) {
      await finger.moveBy(
        Offset(0, dy),
        timeStamp: Duration(milliseconds: 10 * i),
      );
    }
    await finger.up();
    await tester.pumpAndSettle();
    expect(tester.front, store.accounts.first.name);
  });

  testWidgets('geseran pendek yang cepat tetap memindahkan kartu', (
    tester,
  ) async {
    addCards();
    await tester.openApp();
    await tester.fling(find.byType(CardDeck), const Offset(0, -50), 1000);
    await tester.pumpAndSettle();
    expect(tester.front, 'GoPay');
  });

  testWidgets('geseran yang jauh berhenti di kartu berikutnya', (tester) async {
    addCards();
    await tester.openApp();
    final finger = await tester.startGesture(
      tester.getCenter(find.byType(CardDeck)),
    );
    for (var i = 0; i < 10; i++) {
      await finger.moveBy(const Offset(0, -40));
    }
    await tester.pump();
    expect(tester.front, 'GoPay');
    await finger.up();
    await tester.pumpAndSettle();
    expect(tester.front, 'GoPay');
  });

  testWidgets('di kartu pertama dan terakhir, halamannya yang bergulir', (
    tester,
  ) async {
    addCards();
    await tester.openApp();
    await tester.swipe(-150);
    await tester.swipe(-150);
    expect((tester.front, tester.scrolled), ('BRI', 0));
    await tester.swipe(-90);
    expect(tester.front, 'BRI');
    expect(tester.scrolled, greaterThan(50));

    await tester.swipe(150);
    await tester.swipe(150);
    final at = tester.scrolled;
    expect(at, greaterThan(50));
    await tester.swipe(50);
    expect(tester.scrolled, lessThan(at));
  });

  testWidgets('satu akun tidak menahan guliran', (tester) async {
    await tester.openApp();
    await tester.swipe(-90);
    expect(tester.scrolled, greaterThan(50));
  });

  testWidgets('kartunya terbuka saat ditekan', (tester) async {
    addCards();
    await tester.openApp();
    await tester.swipe(-150);
    await tester.tap(find.byType(CardDeck));
    await tester.pumpAndSettle();
    expect(
      tester.widget<AccountPage>(find.byType(AccountPage)).account?.name,
      'GoPay',
    );
  });

  testWidgets('kartu yang mengintip maju ke depan saat ditekan', (
    tester,
  ) async {
    addCards();
    await tester.openApp();
    final deck = tester.getRect(find.byType(CardDeck));
    await tester.tapAt(deck.bottomCenter - const Offset(0, 20));
    await tester.pumpAndSettle();
    expect(find.byType(AccountPage), findsNothing);
    expect(tester.front, 'GoPay');
  });

  testWidgets('kartunya selebar isi halaman, tanpa penunjuk di sampingnya', (
    tester,
  ) async {
    addCards();
    await tester.openApp();
    final card = tester.getRect(_front);
    expect((card.left, card.right), (20, 411 - 20));
  });

  testWidgets('nomor rekening yang pernah dicatat tidak tampil dan tidak '
      'diucapkan', (tester) async {
    addCards();
    store.db.execute("UPDATE accounts SET last4 = '2234'");
    await tester.openApp();
    await tester.swipe(-150);
    expect(
      find.descendant(of: _front, matching: find.text('Rp450.000')),
      findsOne,
    );
    expect(find.textContaining('2234'), findsNothing);
    expect(tester.spoken.value, 'GoPay, 450000 rupiah, 2 dari 3');
  });

  testWidgets('kartu tunai hanya menyebut nama dan saldonya', (tester) async {
    store
      ..earn(1000000, date: DateTime(2026, 11, 30))
      ..earn(120000);
    await tester.openApp();
    expect(
      [
        for (final text in tester.widgetList<RichText>(
          find.descendant(of: _front, matching: find.byType(RichText)),
        ))
          if (text.text.style?.fontFamily != 'MaterialIcons')
            text.text.toPlainText(),
      ],
      ['Uang Tunai', 'Saldo', 'Rp1.120.000'],
    );
    expect(tester.spoken.value, 'Uang Tunai, 1120000 rupiah, 1 dari 1');
  });

  testWidgets('kartu tunai punya gambarnya sendiri, dan nama panjang tetap '
      'muat di sana', (tester) async {
    const name = 'Uang belanja sehari-hari di dalam dompet cokelat';
    store.saveAccount(store.accounts.single.copyWith(name: name));
    await tester.openApp();
    final art = find.descendant(
      of: _front,
      matching: find.byWidgetPredicate(
        (widget) => widget is CustomPaint && widget.painter is CashArt,
      ),
    );
    final card = tester.getRect(art);
    expect(
      tester.getRect(find.text(name)).right,
      lessThanOrEqualTo(card.right - 0.06 * card.width + 0.01),
    );
  });

  testWidgets('pembaca layar bisa berpindah kartu tanpa menggeser', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    addCards();
    await tester.openApp();
    final actions = find.semantics.byValue(RegExp('rupiah'));
    void act(SemanticsAction action) =>
        tester.semantics.performAction(actions, action);

    expect(tester.spoken.value, contains('1 dari 3'));
    expect(
      tester.spoken.getSemanticsData().hasAction(SemanticsAction.decrease),
      isFalse,
    );
    act(SemanticsAction.increase);
    await tester.pumpAndSettle();
    expect(tester.spoken.value, 'GoPay, 450000 rupiah, 2 dari 3');
    act(SemanticsAction.increase);
    await tester.pumpAndSettle();
    expect(tester.front, 'BRI');
    expect(
      tester.spoken.getSemanticsData().hasAction(SemanticsAction.increase),
      isFalse,
    );
    act(SemanticsAction.decrease);
    await tester.pumpAndSettle();
    expect(tester.front, 'GoPay');
    act(SemanticsAction.tap);
    await tester.pumpAndSettle();
    expect(find.byType(AccountPage), findsOne);
    handle.dispose();
  });

  testWidgets('tanpa animasi bila HP memintanya', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addCards();
    await tester.openApp();
    await tester.drag(find.byType(CardDeck), const Offset(0, -150));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 40));
    expect(tester.front, 'GoPay');
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('kartu terdepan yang akunnya dihapus diganti kartu terakhir', (
    tester,
  ) async {
    store.saveAccount(const Account(name: 'GoPay', kind: AccountKind.wallet));
    final last = store.saveAccount(
      const Account(name: 'BRI', kind: AccountKind.bank),
    );
    await tester.openApp();
    await tester.swipe(-150);
    await tester.swipe(-150);
    expect(tester.front, 'BRI');
    store.deleteAccount(last);
    await tester.pumpAndSettle();
    expect(tester.front, 'GoPay');
    await tester.swipe(150);
    expect(tester.front, store.accounts.first.name);
  });

  testWidgets('dua puluh akun tetap muat dan bisa dicapai semua', (
    tester,
  ) async {
    for (var i = 1; i < 20; i++) {
      store.saveAccount(Account(name: 'Akun $i', kind: AccountKind.bank));
    }
    await tester.openApp(size: const Size(320, 568), systemText: 2);
    await tester.reveal(find.byType(CardDeck));
    for (var i = 1; i < 20; i++) {
      await tester.swipe(-150);
      expect(tester.front, 'Akun $i');
    }
    expect(tester.takeException(), isNull);
  });
}
