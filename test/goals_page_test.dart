import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show ButtonStyleButton;
import 'package:money_app/accounts/account.dart';
import 'package:money_app/core/widgets.dart' show Meter;
import 'package:money_app/transactions/transaction.dart';

import 'app_tester.dart';
import 'helpers.dart';

void main() {
  setUpApp();

  Future<void> openGoals(WidgetTester tester) async {
    await tester.openApp();
    await tester.openMenu('Rencana');
    await tester.tapText('Tabungan');
  }

  int laptop({int saved = 0}) => store.saveAccount(
    const Account(name: 'Laptop', kind: AccountKind.saving, target: 1000000),
    balance: saved,
  );

  testWidgets('target baru menyebut berapa yang perlu disisihkan', (
    tester,
  ) async {
    await openGoals(tester);
    expect(find.text('Belum ada tabungan'), findsOne);
    await tester.tapText('Tambah target');
    await tester.tapText('Simpan');
    expect(find.text('Isi tujuannya, misalnya Laptop'), findsOne);
    expect(find.text('Isi jumlahnya, misalnya 5.000.000'), findsOne);

    await tester.fill('Menabung untuk apa?', 'Motor');
    await tester.fill('Uang yang dibutuhkan', '9000000');
    await tester.fill('Sudah terkumpul', '3000000');
    await tester.tapText('Ingin tercapai');
    for (var month = 0; month < 3; month++) {
      await tester.tap(find.byTooltip('Bulan berikutnya'));
      await tester.pumpAndSettle();
    }
    await tester.tap(find.text('20'));
    await tester.pump();
    await tester.tapText('Pilih');
    expect(find.text('20 Mar 2027'), findsOne);
    await tester.tapText('Simpan');

    expect(find.text('Target Motor tersimpan'), findsOne);
    expect(find.text('Terkumpul Rp3.000.000 dari Rp9.000.000'), findsOne);
    expect(find.text('33%'), findsOne);
    expect(
      find.text('Sisihkan Rp2.000.000 per bulan supaya tercapai Maret 2027'),
      findsOne,
    );
    // Yang sudah terkumpul bukan pemasukan, dan bukan bagian dari saldo.
    expect(store.totalBalance, 0);
    await tester.goBack();
    expect(find.text('Terkumpul Rp3.000.000 dari Rp9.000.000'), findsOne);
  });

  testWidgets('menabung dan mengambilnya memindahkan uang dari akun', (
    tester,
  ) async {
    laptop();
    store.earn(800000);
    await openGoals(tester);
    expect(find.text('Ambil uang'), findsNothing);
    // Tombolnya penuh dari tepi ke tepi, sendiri maupun berdua.
    final bar = tester.getRect(find.byType(Meter));
    Rect button(String name) => tester.getRect(
      find.ancestor(
        of: find.text(name),
        matching: find.bySubtype<ButtonStyleButton>(),
      ),
    );
    expect(button('Menabung').left, bar.left);
    expect(button('Menabung').right, bar.right);
    await tester.tapText('Menabung');
    await tester.fill('Jumlah', '300000');
    await tester.tapText('Simpan');
    expect(find.text('Terkumpul Rp300.000 dari Rp1.000.000'), findsOne);
    expect(store.totalBalance, 500000);
    expect(button('Ambil uang').left, bar.left);
    expect(button('Menabung').right, bar.right);

    await tester.tapText('Ambil uang');
    await tester.fill('Jumlah', '100000');
    await tester.tapText('Simpan');
    expect(find.text('Terkumpul Rp200.000 dari Rp1.000.000'), findsOne);
    expect(store.totalBalance, 600000);
    final month = store.totals((
      start: DateTime(2026, 12),
      end: DateTime(2027),
    ));
    expect(month, (income: 800000, expense: 0));
  });

  testWidgets('mengambil lebih dari isi tabungan diberitahukan lebih dulu', (
    tester,
  ) async {
    laptop(saved: 100000);
    await openGoals(tester);
    await tester.tapText('Ambil uang');
    await tester.fill('Jumlah', '150000');
    await tester.tapText('Simpan');
    expect(find.text('Uang tidak cukup'), findsOne);
    expect(find.text('Saldo Tabungan Laptop'), findsOne);
    expect(find.text('Rp100.000'), findsOne);
    expect(find.text('Rp50.000'), findsOne);
    // Isi tabungan selalu dari uang yang dipindahkan ke sana.
    expect(find.text('Perbarui saldo'), findsNothing);
    await tester.tapText('Kembali');
    expect(store.goals.single.balance, 100000);
  });

  testWidgets('target yang tercapai dirayakan', (tester) async {
    laptop(saved: 1000000);
    await openGoals(tester);
    expect(find.text('100%'), findsOne);
    expect(find.text('Target tercapai. Selamat!'), findsOne);
  });

  testWidgets('yang tanggalnya sudah lewat tidak disuruh mengejarnya', (
    tester,
  ) async {
    store.saveAccount(
      Account(
        name: 'Laptop',
        kind: AccountKind.saving,
        target: 1000000,
        due: DateTime(2026, 11, 30),
      ),
      balance: 250000,
    );
    await openGoals(tester);
    expect(
      find.text('Tanggalnya sudah lewat. Masih kurang Rp750.000.'),
      findsOne,
    );
    expect(find.textContaining('Sisihkan'), findsNothing);
  });

  testWidgets('mengubah target tidak mengubah uang yang terkumpul', (
    tester,
  ) async {
    laptop(saved: 250000);
    await openGoals(tester);
    await tester.tapText('Laptop');
    expect(find.text('Sudah terkumpul'), findsNothing);
    await tester.fill('Uang yang dibutuhkan', '2500000');
    await tester.tapText('Simpan');
    expect(find.text('Terkumpul Rp250.000 dari Rp2.500.000'), findsOne);
    expect(find.text('10%'), findsOne);
  });

  testWidgets('tabungan yang masih berisi belum bisa dihapus', (tester) async {
    final id = laptop(saved: 250000);
    await openGoals(tester);
    await tester.tapText('Laptop');
    await tester.tapText('Hapus target');
    await tester.tapText('Hapus');
    expect(find.textContaining('Masih ada uang di tabungan ini'), findsOne);
    expect(store.goals, hasLength(1));
    await tester.goBack();

    store.move(250000, id, store.cash);
    await tester.pumpAndSettle();
    await tester.tapText('Laptop');
    await tester.tapText('Hapus target');
    await tester.tapText('Hapus');
    expect(store.goals, isEmpty);
    expect(store.totalBalance, 250000);
  });
}
