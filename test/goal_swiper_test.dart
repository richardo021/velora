import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:money_app/accounts/account.dart';
import 'package:money_app/home/goal_swiper.dart';
import 'package:money_app/home/rail.dart';
import 'package:money_app/savings/goals_page.dart';

import 'app_tester.dart';
import 'helpers.dart';

final _cards = find.descendant(
  of: find.byType(GoalSwiper),
  matching: find.byType(Card),
);

extension on WidgetTester {
  /// Tabungan yang sedang terlihat.
  String get shown {
    final place = getRect(find.byType(GoalSwiper));
    return [
      for (final element in find.byType(GoalView).evaluate())
        if (element.renderObject case final RenderBox box)
          if (place.contains(box.localToGlobal(box.size.center(Offset.zero))))
            (element.widget as GoalView).goal.name,
    ].single;
  }

  Future<void> swipe(double dx) async {
    await drag(find.byType(GoalSwiper), Offset(dx, 0));
    await pumpAndSettle();
  }

  ScrollPosition get page =>
      state<ScrollableState>(find.byType(Scrollable).hitTestable().first)
          .position;
}

void main() {
  setUpApp();

  int save(String name, {int balance = 0, DateTime? due}) => store.saveAccount(
    Account(name: name, kind: AccountKind.saving, target: 1000, due: due),
    balance: balance,
  );

  /// Tiga yang belum tercapai, dan satu yang sudah.
  void saveFour() {
    save('Sudah', balance: 1000);
    save('Motor', due: DateTime(2027, 6));
    save('Umrah');
    save('Kuliah');
  }

  Future<void> open(
    WidgetTester tester, {
    Size size = const Size(411, 891),
    double systemText = 1,
  }) async {
    await tester.openApp(size: size, systemText: systemText);
    await tester.reveal(find.text('Motor'));
    await tester.ensureVisible(find.byType(GoalSwiper));
    await tester.pumpAndSettle();
  }

  testWidgets('tabungan di bawah transaksi terakhir', (tester) async {
    save('Laptop');
    store.spend(1000, note: 'Roti');
    await tester.openApp(size: const Size(411, 2400));
    final swiper = tester.getRect(find.byType(GoalSwiper));
    expect(swiper.top, greaterThan(tester.getRect(find.text('Roti')).bottom));
    expect(
      swiper.bottom,
      lessThan(tester.getRect(find.text('Langkah berikutnya')).top),
    );
  });

  testWidgets('digeser ke kiri untuk tabungan berikutnya, ke kanan untuk yang '
      'sebelumnya', (tester) async {
    saveFour();
    await open(tester);
    final names = [tester.shown];
    for (var i = 0; i < 3; i++) {
      await tester.swipe(-250);
      names.add(tester.shown);
    }
    // Yang belum tercapai lebih dulu.
    expect(names, ['Motor', 'Umrah', 'Kuliah', 'Sudah']);
    await tester.swipe(-250);
    expect(tester.shown, 'Sudah');
    await tester.swipe(250);
    expect(tester.shown, 'Kuliah');
  });

  testWidgets('geseran cepat memindahkan satu tabungan, dan yang pendek '
      'dibatalkan', (tester) async {
    saveFour();
    await open(tester);
    await tester.fling(find.byType(GoalSwiper), const Offset(-250, 0), 5000);
    await tester.pumpAndSettle();
    expect(tester.shown, 'Umrah');
    await tester.swipe(-60);
    expect(tester.shown, 'Umrah');
  });

  testWidgets('kartunya sama tinggi, dan yang berikutnya mengintip', (
    tester,
  ) async {
    saveFour();
    await open(tester);
    final [first, second, ...rest] = [
      for (final card in _cards.evaluate())
        tester.getRect(find.byWidget(card.widget)),
    ];
    for (final card in [second, ...rest]) {
      expect((card.top, card.height), (first.top, first.height));
    }
    expect(second.left, greaterThan(first.right));
    expect(second.left, lessThan(411 - 12));
  });

  testWidgets('penunjuknya mengikuti tabungan yang terlihat', (tester) async {
    saveFour();
    await open(tester);
    final rail = find.descendant(
      of: find.byType(GoalSwiper),
      matching: find.byType(Rail),
    );
    double thumb() => tester
        .getCenter(
          find.descendant(
            of: rail,
            matching: find.byType(FractionallySizedBox),
          ),
        )
        .dx;
    final track = tester.getRect(rail);
    expect(track.width, greaterThan(track.height));
    final start = thumb();
    expect(start, lessThan(track.center.dx));
    await tester.swipe(-250);
    expect(thumb(), greaterThan(start));
    await tester.swipe(-250);
    await tester.swipe(-250);
    expect(track.right - thumb(), moreOrLessEquals(start - track.left));
  });

  testWidgets('satu tabungan selebar kartu lain, dan tidak bisa digeser', (
    tester,
  ) async {
    save('Motor');
    await open(tester);
    final card = tester.getRect(_cards);
    expect((card.left, card.right), (20, 411 - 20));
    expect(
      find.descendant(of: find.byType(GoalSwiper), matching: find.byType(Rail)),
      findsNothing,
    );
    await tester.swipe(-250);
    expect(tester.getRect(_cards), card);
  });

  testWidgets('menekan kartunya membuka halaman Tabungan', (tester) async {
    saveFour();
    await open(tester);
    await tester.swipe(-250);
    await tester.tapText('Umrah');
    expect(find.byType(GoalsPage), findsOne);
  });

  testWidgets('tabungan yang terlihat tetap sama setelah menggulir jauh', (
    tester,
  ) async {
    saveFour();
    for (var i = 1; i <= 15; i++) {
      store.saveAccount(store.accounts.first, balance: i);
    }
    await open(tester);
    await tester.swipe(-250);
    final at = tester.page.pixels;
    tester.page.jumpTo(0);
    await tester.pumpAndSettle();
    tester.page.jumpTo(tester.page.maxScrollExtent);
    await tester.pumpAndSettle();
    tester.page.jumpTo(at);
    await tester.pumpAndSettle();
    expect(tester.shown, 'Umrah');
  });

  testWidgets('halamannya tetap bergulir dari atas kartu tabungan', (
    tester,
  ) async {
    saveFour();
    await open(tester);
    final at = tester.page.pixels;
    await tester.drag(find.byType(GoalSwiper), const Offset(0, 120));
    await tester.pumpAndSettle();
    expect(tester.page.pixels, lessThan(at));
    expect(tester.shown, 'Motor');
  });

  testWidgets('tabungan terakhir yang dihapus diganti yang sebelumnya', (
    tester,
  ) async {
    save('Motor');
    save('Umrah');
    final last = save('Kuliah');
    await open(tester);
    await tester.swipe(-250);
    await tester.swipe(-250);
    expect(tester.shown, 'Kuliah');
    store.deleteAccount(last);
    await tester.pumpAndSettle();
    expect(tester.shown, 'Umrah');
    await tester.swipe(250);
    expect(tester.shown, 'Motor');
  });

  testWidgets('pembaca layar mendengar tiap tabungan sebagai satu tombol, dan '
      'bisa berpindah', (tester) async {
    final handle = tester.ensureSemantics();
    saveFour();
    await open(tester);
    final motor = tester.getSemantics(find.text('Motor'));
    expect(motor, isSemantics(isButton: true, hasTapAction: true));
    expect(motor.label, contains('0%'));
    expect(motor.label, contains('Terkumpul 0 rupiah dari 1000 rupiah'));
    tester.semantics.scrollLeft(
      scrollable: find.semantics.byAction(SemanticsAction.scrollLeft),
    );
    await tester.pumpAndSettle();
    expect(tester.shown, 'Umrah');
    handle.dispose();
  });

  testWidgets('kartu yang sedang dibacakan digeser ke tempatnya', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    saveFour();
    await open(tester);
    for (final name in ['Umrah', 'Kuliah', 'Sudah', 'Kuliah', 'Umrah']) {
      tester.semantics.performAction(
        find.semantics.byLabel(RegExp('^$name')),
        SemanticsAction.didGainAccessibilityFocus,
      );
      await tester.pumpAndSettle();
      expect(tester.shown, name);
    }
    handle.dispose();
  });

  testWidgets('muat di layar kecil dengan tulisan terbesar', (tester) async {
    saveFour();
    await open(tester, size: const Size(320, 568), systemText: 2);
    for (final name in ['Motor', 'Umrah', 'Kuliah', 'Sudah']) {
      expect(tester.shown, name);
      await tester.swipe(-200);
    }
    expect(tester.takeException(), isNull);
  });
}
