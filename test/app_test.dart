import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show InkWell, NoSplash;
import 'package:money_app/core/open_store.dart';
import 'package:money_app/home/balance_hero.dart';
import 'package:money_app/main.dart';

import 'app_tester.dart';
import 'helpers.dart';

void main() {
  setUpApp();

  for (final (size, systemText) in const [
    (Size(411, 891), 1.0),
    (Size(360, 640), 1.0),
    (Size(320, 568), 2.0),
    (Size(891, 411), 1.0),
  ]) {
    testWidgets('lima menu di bawah, hanya bergambar: '
        '${size.width}, $systemText', (tester) async {
      final semantics = tester.ensureSemantics();
      await tester.openApp(size: size, systemText: systemText);
      const names = ['Beranda', 'Riwayat', 'Rencana', 'Laporan', 'Setelan'];
      for (final open in [...names.skip(1), names.first]) {
        await tester.openMenu(open);
        var end = 0.0;
        for (final (i, name) in names.indexed) {
          final place = tester.getRect(menu(name));
          expect(place.left, greaterThan(end - 0.01), reason: name);
          expect(place.shortestSide, greaterThanOrEqualTo(47.99));
          end = place.right;

          final isOpen = name == open;
          expect(
            find.descendant(of: menu(name), matching: find.byType(Text)),
            findsNothing,
          );
          expect(
            tester.getSemantics(menu(name)),
            isSemantics(
              label: '$name\nTab ${i + 1} dari 5',
              isButton: true,
              isSelected: isOpen,
              hasTapAction: true,
            ),
          );
        }
        expect(end, lessThanOrEqualTo(size.width));
      }
      semantics.dispose();
    });
  }

  testWidgets('penyimpanan HP yang bermasalah dijelaskan, dan catatannya tetap '
      'ada', (tester) async {
    phone.home = photo.parent.path;
    final old = openStore(phone.home)..spend(5000, note: 'Roti');
    toVersion1(old.db);
    old.db.close();
    // Di sini SQLite tidak bisa membuat berkas sementaranya.
    final blocker = Directory('${phone.home}/finscan.db-journal')..createSync();
    // Menyamakan jam animasi dengan jam tes ini.
    await tester.pumpWidget(const SizedBox());
    await start(phone);
    await tester.pumpAndSettle();
    await tester.tapText('Coba lagi');
    expect(find.text('VELORA belum bisa dibuka'), findsOne);

    blocker.deleteSync();
    await tester.tapText('Coba lagi');
    final opened = tester.widget<VeloraApp>(find.byType(VeloraApp)).store;
    addTearDown(opened.db.close);
    await tester.reveal(find.text('Roti'));
  });

  testWidgets('menu yang ditekan hanya berlatar hijau, tanpa abu-abu', (
    tester,
  ) async {
    await tester.openApp();
    final pill = find.byKey(const ValueKey('menu terbuka'));
    double at(Finder it) => tester.getCenter(it).dx;
    expect(at(pill), closeTo(at(menu('Beranda')), 0.01));

    final ink = tester.widget<InkWell>(
      find.descendant(of: menu('Riwayat'), matching: find.byType(InkWell)),
    );
    expect(ink.splashFactory, NoSplash.splashFactory);
    for (final state in [WidgetState.pressed, WidgetState.hovered]) {
      expect(ink.overlayColor!.resolve({state})!.a, 0);
    }

    await tester.tap(menu('Riwayat'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    expect(at(pill), greaterThan(at(menu('Beranda'))));
    expect(at(pill), lessThan(at(menu('Riwayat'))));
    await tester.pumpAndSettle();
    expect(at(pill), closeTo(at(menu('Riwayat')), 0.01));
  });

  testWidgets('tombol kembali dari menu lain membuka beranda dulu', (
    tester,
  ) async {
    await tester.openApp();
    await tester.openMenu('Laporan');
    expect(find.byType(BalanceHero), findsNothing);
    await tester.goBack();
    expect(find.byType(BalanceHero), findsOne);
  });
}
