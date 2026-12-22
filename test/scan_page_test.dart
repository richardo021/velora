import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:money_app/accounts/account.dart';
import 'package:money_app/core/preferences.dart';
import 'package:money_app/scan/receipt.dart';
import 'package:money_app/settings/lock.dart';
import 'package:money_app/transactions/transaction.dart';

import 'app_tester.dart';
import 'helpers.dart';

void main() {
  setUpApp();

  Transaction last() => store.recentTransactions(1).single;
  List<ReceiptItem> items() => store.items(last().id!);

  Future<void> scan(WidgetTester tester) async {
    await tester.openApp();
    await tester.tapText('Scan struk');
    await tester.tapText('Ambil foto');
  }

  testWidgets('foto struk, periksa, simpan, lalu muncul di beranda', (
    tester,
  ) async {
    store
      ..earn(100000, date: DateTime(2026, 12, 1))
      ..spend(10000, date: DateTime(2026, 12, 1));
    phone.printed = '$struk\n18-12-2026 10:15';
    await scan(tester);
    expect(find.text('Struk berhasil dibaca'), findsOne);
    await tester.reveal(find.text('Indomaret'));
    await tester.reveal(find.text('Indomie Grg 85G'));
    expect(find.text('3 × Rp3.100'), findsOne);
    await tester.tapText('Simpan');

    expect(find.text('Belanja Rp16.300 tersimpan'), findsOne);
    expect(store.totalBalance, 73700);
    await tester.reveal(find.text('Indomaret'));
    expect(last().categoryId, store.categoryId('shopping'));
    expect(last().date, DateTime(2026, 12, 18));
    expect(
      [for (final i in items()) (i.name, i.qty, i.price)],
      [('Indomie Grg 85G', 3, 3100), ('Aqua 600ML', 2, 3500)],
    );
    expect(photo.existsSync(), isFalse, reason: 'salinan foto ikut dihapus');
  });

  for (final size in TextSize.values) {
    testWidgets('total terlihat tanpa menggulir: ${size.name}', (tester) async {
      store.set('textSize', size.name);
      await tester.openApp(size: const Size(360, 640));
      await tester.tapText('Scan struk');
      await tester.tapText('Ambil foto');
      expect(tester.touchable(find.text('Rp16.300')), isNotEmpty);
    });
  }

  testWidgets('tombol simpan dan totalnya berjarak dari tepi bawah HP', (
    tester,
  ) async {
    // Bilah navigasi gestur di bawah layar.
    const size = Size(360, 640), bar = 24.0;
    tester.view
      ..padding = const FakeViewPadding(bottom: bar)
      ..viewPadding = const FakeViewPadding(bottom: bar);
    await tester.openApp(size: size);
    // Total ada di samping atau di atas tombolnya, jadi cukup tombolnya diukur.
    void expectGap(String page) => expect(
      tester.getRect(find.widgetWithText(FilledButton, 'Simpan')).bottom,
      lessThanOrEqualTo(size.height - bar - 16),
      reason: page,
    );

    await tester.tapText('Uang keluar');
    expectGap('Catat');
    await tester.goBack();
    await tester.tapText('Scan struk');
    await tester.tapText('Ambil foto');
    expectGap('Periksa struk');
  });

  testWidgets('pajak yang sudah termasuk di harga diberi keterangan', (
    tester,
  ) async {
    const note = 'Sudah termasuk di harga barang';
    phone.printed = '$struk\nPPN 1,615';
    await scan(tester);
    await tester.reveal(find.text(note));
    await tester.goBack();
    await tester.tapText('Keluar');

    photo.writeAsStringSync('foto');
    phone.printed = struk
        .replaceAll('TOTAL', 'PB1 1,630\nTOTAL')
        .replaceAll('16,300', '17,930');
    await tester.tapText('Ambil foto');
    await tester.reveal(find.text('Rp1.630'));
    expect(find.text(note), findsNothing);
  });

  testWidgets('ketukan ganda hanya membuka kamera sekali', (tester) async {
    phone.pickerDelay = const Duration(seconds: 1);
    await tester.openApp();
    await tester.tapText('Scan struk');
    await tester.tap(find.text('Ambil foto'));
    await tester.tap(find.text('Ambil foto'));
    await tester.pump(phone.pickerDelay);
    await tester.pumpAndSettle();
    expect(phone.pickerCalls, 1);
    expect(find.text('Periksa struk'), findsOne);
  });

  testWidgets('yang tidak terbaca disebut sampai diperbaiki', (tester) async {
    phone.printed = struk.replaceAll(RegExp('TOTAL.*'), '');
    await scan(tester);
    final date = find.textContaining('Tanggal tidak terbaca');
    final total = find.textContaining('Total tidak terbaca');
    expect(find.textContaining('perlu diperiksa'), findsOne);
    expect(date, findsOne);
    expect(total, findsOne);
    await tester.tapText('Tanggal');
    await tester.tapText('Pilih');
    expect(date, findsNothing);
    await tester.touch(find.text('Total').first);
    await tester.tapText('Selesai');
    expect(total, findsNothing);
    expect(find.text('Struk berhasil dibaca'), findsOne);
  });

  testWidgets('barang yang salah baca bisa diperbaiki sebelum disimpan', (
    tester,
  ) async {
    store.setBalance(store.cash, 100000);
    phone.printed = struk.replaceAll('3 3100 9,300', '1 8300 8,300');
    await scan(tester);
    expect(find.textContaining('berbeda dengan total'), findsOne);

    await tester.tapText('Indomie Grg 85G');
    await tester.fill('Jumlah', '3');
    await tester.fill('Harga satuan', '3100');
    expect(find.text('Jumlah harga: Rp9.300'), findsOne);
    await tester.tapText('Selesai');
    expect(find.textContaining('berbeda dengan total'), findsNothing);
    await tester.tapText('Simpan');
    expect(items().first.price, 3100);
    expect(last().amount, 16300);
  });

  testWidgets('total bisa disamakan dengan jumlah barang sekali tekan', (
    tester,
  ) async {
    store.setBalance(store.cash, 100000);
    phone.printed = struk.replaceAll('16,300', '46,300');
    await scan(tester);
    await tester.reveal(find.text('Menurut daftar barang, totalnya Rp16.300.'));
    await tester.tapText('Pakai Rp16.300');
    expect(find.textContaining('Menurut daftar barang'), findsNothing);
    await tester.tapText('Simpan');
    expect(last().amount, 16300);
  });

  testWidgets('belanja lebih dari uang yang ada diberitahukan lebih dulu', (
    tester,
  ) async {
    store.earn(10000);
    await scan(tester);
    await tester.tapText('Simpan');
    expect(find.text('Uang tidak cukup'), findsOne);
    expect(store.recentTransactions(1).single.kind, Kind.income);
  });

  testWidgets('total nol tidak disimpan, tetapi ditanyakan', (tester) async {
    store.setBalance(store.cash, 100000);
    await scan(tester);
    await tester.tapText('Diskon');
    await tester.fill('Jumlah diskon', '16300');
    await tester.tapText('Selesai');
    await tester.tapText('Pakai Rp0');
    await tester.tapText('Simpan');
    expect(find.text('Berapa total belanjanya?'), findsOne);
    expect(store.recentTransactions(1), isEmpty);
    await tester.fill('Total belanja', '500');
    await tester.tapText('Selesai');
    await tester.tapText('Simpan');
    expect(last().amount, 500);
  });

  testWidgets('barang bisa ditambah dan dihapus', (tester) async {
    store.setBalance(store.cash, 100000);
    await scan(tester);
    await tester.tapText('Aqua 600ML');
    await tester.tapText('Hapus barang');
    await tester.tapText('Tambah barang');
    await tester.fill('Nama barang', 'Beras');
    await tester.fill('Harga satuan', '7000');
    await tester.tapText('Selesai');
    await tester.tapText('Simpan');
    expect([for (final i in items()) i.name], ['Indomie Grg 85G', 'Beras']);
  });

  testWidgets('isian yang salah dijelaskan di dekat kolomnya', (tester) async {
    await scan(tester);
    await tester.tapText('Aqua 600ML');
    await tester.fill('Jumlah', '');
    await tester.fill('Harga satuan', '');
    await tester.tapText('Selesai');
    expect(find.text('Isi jumlahnya, misalnya 2'), findsOne);
    expect(find.text('Isi harganya, misalnya 5.000'), findsOne);
    await tester.fill('Jumlah', '0,5');
    await tester.fill('Harga satuan', '3500');
    await tester.tapText('Selesai');
    expect(find.text('0,5 × Rp3.500'), findsOne);
  });

  testWidgets('kategori dan sumber uangnya bisa diganti', (tester) async {
    final bank = store.bank;
    store.setBalance(bank, 100000);
    await scan(tester);
    await tester.tapText('Kategori');
    await tester.tapText('Makanan');
    await tester.tapText('Dibayar dari');
    await tester.tapText('BCA');
    await tester.tapText('Simpan');
    expect(last().categoryId, store.categoryId('food'));
    expect(last().fromId, bank);
    expect(last().method, Method.usualFor(AccountKind.bank, Kind.expense));
    expect(last().method, isNot(Method.cash));
  });

  testWidgets('foto yang tidak terbaca memberi sebab dan jalan keluar', (
    tester,
  ) async {
    store.setBalance(store.cash, 100000);
    phone.printed = 'Selamat pagi';
    await scan(tester);
    expect(find.text('Struk belum terbaca'), findsOne);
    expect(tester.touchable(find.text('Ambil foto')), isNotEmpty);

    await tester.tapText('Catat tanpa foto');
    await tester.fill('Jumlah', '12500');
    await tester.tapText('Makanan');
    await tester.tapText('Simpan');
    expect(last().amount, 12500);
    expect(find.text('Pengeluaran Rp12.500 tersimpan'), findsOne);
    expect(tester.touchable(menu('Beranda')), isNotEmpty);
  });

  testWidgets('pembaca, kamera, atau galeri yang bermasalah tidak macet', (
    tester,
  ) async {
    phone.readerBroken = true;
    await scan(tester);
    expect(find.text('Struk belum terbaca'), findsOne);
    phone.cameraBroken = true;
    await tester.tapText('Ambil foto');
    expect(find.text('Kamera tidak bisa dibuka'), findsOne);
    await tester.tapText('Pilih dari galeri');
    expect(find.text('Foto tidak bisa dibuka'), findsOne);

    phone
      ..cameraBroken = false
      ..readerBroken = false;
    photo.writeAsStringSync('foto');
    await tester.tapText('Pilih dari galeri');
    expect(find.text('Periksa struk'), findsOne);
  });

  testWidgets('batal memotret kembali ke pilihan semula', (tester) async {
    phone.photo = null;
    await scan(tester);
    expect(tester.touchable(find.text('Ambil foto')), isNotEmpty);
    expect(find.text('Struk belum terbaca'), findsNothing);
  });

  testWidgets('foto tidak hilang walau Android menutup aplikasi', (
    tester,
  ) async {
    phone.lostPhoto = photo.path;
    store.setPin('135790');
    await tester.openApp();
    expect(find.text('Masukkan PIN'), findsOne);
    expect(find.text('Periksa struk'), findsNothing);
    await tester.typePin('135790');
    expect(find.text('Periksa struk'), findsOne);
  });

  testWidgets('keluar sebelum menyimpan ditanya dulu', (tester) async {
    await scan(tester);
    await tester.goBack();
    expect(find.text('Keluar tanpa menyimpan?'), findsOne);
    await tester.tapText('Lanjut mengisi');
    await tester.reveal(find.text('Indomaret'));
    await tester.goBack();
    await tester.tapText('Keluar');
    expect(tester.touchable(find.text('Ambil foto')), isNotEmpty);
    expect(store.recentTransactions(5), isEmpty);
  });

  testWidgets('gagal menyimpan dijelaskan dan isiannya tetap ada', (
    tester,
  ) async {
    store.setBalance(store.cash, 100000);
    await scan(tester);
    store.db.execute('PRAGMA query_only = ON');
    await tester.tapText('Simpan');
    expect(find.textContaining('Belum tersimpan'), findsOne);
    expect(find.text('Indomie Grg 85G'), findsOne);
    store.db.execute('PRAGMA query_only = OFF');
    await tester.tapText('Simpan');
    expect(last().amount, 16300);
  });

  testWidgets('struk yang tersimpan bisa dibuka, diubah, dan dihapus', (
    tester,
  ) async {
    store.earn(100000, date: DateTime(2026, 12, 1));
    await scan(tester);
    await tester.tapText('Simpan');
    await tester.tapText('Indomaret');
    expect(find.text('Rincian belanja'), findsOne);
    expect(find.text('Lihat foto struk'), findsNothing);
    await tester.tapText('Diskon');
    await tester.fill('Jumlah diskon', '300');
    await tester.tapText('Selesai');
    await tester.tapText('Pakai Rp16.000');
    await tester.tapText('Simpan');
    expect((last().amount, last().discount), (16000, 300));
    expect(items(), hasLength(2));
    expect(store.totalBalance, 84000);

    await tester.waitForNewsToGo();
    await tester.tapText('Indomaret');
    await tester.tapText('Hapus catatan');
    await tester.tapText('Hapus');
    expect(find.text('Catatan sudah dihapus'), findsOne);
    expect(store.totalBalance, 100000);
  });
}
