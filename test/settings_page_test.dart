import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:money_app/accounts/account.dart';
import 'package:money_app/settings/backup.dart';

import 'app_tester.dart';
import 'helpers.dart';

/// Tidak ada tempat lagi untuk berkas sementara.
final class _FullPhone extends IOOverrides {
  @override
  Directory getSystemTempDirectory() => Directory('tidak/ada');
}

void main() {
  setUpApp();

  Future<void> openSettings(WidgetTester tester) async {
    await tester.openApp();
    await tester.openMenu('Setelan');
  }

  Brightness brightness(WidgetTester tester) =>
      Theme.of(tester.element(find.text('Kategori'))).brightness;

  testWidgets('bahasa langsung berganti di semua halaman, termasuk kalender', (
    tester,
  ) async {
    await openSettings(tester);
    await tester.tapText('Bahasa');
    await tester.tapText('English');
    expect(find.text('Text size'), findsOne);
    await tester.openMenu('Home');
    expect(find.text('Sunday, 20 December'), findsOne);
    await tester.tapText('Money out');
    await tester.tapText('Date');
    expect(find.text('December 2026'), findsOne);
    expect(find.text('Choose'), findsOne);
  });

  testWidgets('tema mengikuti HP sampai dipilih sendiri', (tester) async {
    await openSettings(tester);
    expect(find.text('Ikuti HP'), findsOne);
    expect(brightness(tester), Brightness.light);
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    await tester.pumpAndSettle();
    expect(brightness(tester), Brightness.dark);

    await tester.tapText('Tema');
    await tester.tapText('Terang');
    expect(brightness(tester), Brightness.light);
    await tester.tapText('Tema');
    await tester.tapText('Gelap');
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
    await tester.pumpAndSettle();
    expect(brightness(tester), Brightness.dark);
  });

  testWidgets('ukuran tulisan berlaku di semua halaman', (tester) async {
    await openSettings(tester);
    double size(String text) => tester.getSize(find.text(text)).height;
    final before = size('Kategori');
    await tester.tapText('Ukuran tulisan');
    await tester.tapText('Ekstra besar');
    expect(find.text('Ekstra besar'), findsOne);
    expect(size('Kategori') / before, closeTo(1.45, 0.05));
    await tester.tapText('Kategori');
    expect(
      MediaQuery.textScalerOf(tester.element(find.text('Makanan'))).scale(10),
      closeTo(14.5, 0.01),
    );
  });

  group('cadangan', () {
    Future<void> openBackup(WidgetTester tester) async {
      await openSettings(tester);
      await tester.tapText('Cadangan');
    }

    testWidgets('disimpan, lalu menggantikan catatan setelah ditanya', (
      tester,
    ) async {
      store
        ..earn(200000)
        ..spend(50000);
      await openBackup(tester);
      await tester.tapText('Buat cadangan');
      expect(find.text('Cadangan tersimpan'), findsOne);
      phone.picked = phone.files['velora-2026-12-20.db'];

      store.spend(70000);
      await tester.tapText('Pulihkan dari cadangan');
      expect(find.text('Ganti semua catatan?'), findsOne);
      await tester.tapText('Batal');
      expect(store.totalBalance, 80000);
      await tester.tapText('Pulihkan dari cadangan');
      await tester.tapText('Ganti');
      expect(find.text('Catatan sudah dipulihkan'), findsOne);
      expect(store.totalBalance, 150000);
    });

    testWidgets('berkas yang salah dijelaskan, dan catatan tidak berubah', (
      tester,
    ) async {
      store
        ..earn(200000)
        ..spend(50000);
      phone.picked = utf8.encode('foto liburan');
      await openBackup(tester);
      await tester.tapText('Pulihkan dari cadangan');
      await tester.tapText('Ganti');
      expect(find.text('Cadangan tidak bisa dipakai'), findsOne);
      expect(find.textContaining('bukan cadangan VELORA'), findsOne);
      expect(store.totalBalance, 150000);

      final newer = newStore()..db.userVersion = 99;
      phone.picked = newer.backup();
      await tester.tapText('Pulihkan dari cadangan');
      await tester.tapText('Ganti');
      expect(find.textContaining('aplikasi yang lebih baru'), findsOne);

      // Pesan lamanya hilang begitu mencoba lagi.
      phone.picked = null;
      await tester.tapText('Pulihkan dari cadangan');
      expect(find.text('Cadangan tidak bisa dipakai'), findsNothing);
    });

    testWidgets('berkas yang tidak bisa dibuka juga dijelaskan', (
      tester,
    ) async {
      phone.filesBroken = true;
      await openBackup(tester);
      await tester.tapText('Pulihkan dari cadangan');
      await tester.tapText('Ganti');
      expect(find.text('Cadangan tidak bisa dipakai'), findsOne);
    });

    testWidgets('batal memilih berkas tidak menanyakan apa pun', (
      tester,
    ) async {
      await openBackup(tester);
      await tester.tapText('Pulihkan dari cadangan');
      expect(phone.filesOpened, 1);
      expect(find.text('Ganti semua catatan?'), findsNothing);
      await tester.tapText('Pulihkan dari cadangan');
      expect(phone.filesOpened, 2);
    });

    testWidgets('penyimpanan yang penuh dijelaskan, bukan didiamkan', (
      tester,
    ) async {
      await openBackup(tester);
      phone.picked = store.backup();
      IOOverrides.global = _FullPhone();
      addTearDown(() => IOOverrides.global = null);
      await tester.tapText('Buat cadangan');
      expect(find.textContaining('Belum tersimpan'), findsOne);
      await tester.waitForNewsToGo();
      await tester.tapText('Pulihkan dari cadangan');
      await tester.tapText('Ganti');
      expect(find.textContaining('Belum tersimpan'), findsOne);
      expect(find.text('Cadangan tidak bisa dipakai'), findsNothing);
    });

    for (final button in ['Buat cadangan', 'Pulihkan dari cadangan']) {
      testWidgets('$button dua kali hanya membuka satu jendela', (
        tester,
      ) async {
        phone
          ..filesDelay = const Duration(seconds: 1)
          ..picked = store.backup();
        await openBackup(tester);
        await tester.tap(find.text(button));
        await tester.pump(const Duration(milliseconds: 100));
        await tester.tap(find.text(button));
        await tester.pumpAndSettle(const Duration(milliseconds: 500));
        expect(phone.filesOpened, 1);
      });
    }
  });
}
