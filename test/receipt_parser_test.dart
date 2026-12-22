import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:money_app/core/money.dart';
import 'package:money_app/scan/receipt.dart';
import 'package:money_app/scan/receipt_parser.dart';

final _today = DateTime(2026, 12, 20);

ScanResult? _read(String text) =>
    parseReceipt(text.trim().split('\n').map((r) => r.trim()).toList(), _today);

Receipt _receipt(String text) => _read(text)!.receipt;

List<String> _lines(Receipt r) => [
  for (final i in r.items) '${i.name} | ${formatQty(i.qty)} | ${i.price}',
];

void main() {
  group('struk minimarket', () {
    const indomaret = '''
      INDOMARET
      JL. DIPONEGORO NO. 12 BANDUNG 40115
      PT INDOMARCO PRISMATAMA
      NPWP 00.000.000.0-000.000
      18.12.26-10:24/2.1.12/TE01/SARI/01
      INDOMIE GRG 85G 3 3100 9,300
      AQUA 600ML 2 3500 7,000
      HARGA JUAL : 16,300
      TOTAL : 16,300
      TUNAI : 20,000
      KEMBALI : 3,700
      PPN : DPP=14,685 PPN=1,615
      LAYANAN KONSUMEN SMS 0800 0000 000
    ''';

    test('membaca toko, tanggal, barang, pajak, dan total', () {
      final result = _read(indomaret)!;
      expect(result.receipt.store, 'Indomaret');
      expect(result.receipt.date, DateTime(2026, 12, 18));
      expect(result.dateFound, isTrue);
      expect(_lines(result.receipt), [
        'Indomie Grg 85G | 3 | 3100',
        'Aqua 600ML | 2 | 3500',
      ]);
      expect(result.receipt.tax, 1615);
      expect(result.receipt.total, 16300);
      expect(result.receipt.addsUp, isTrue);
    });

    test('diskon per barang tidak dihitung dua kali dengan total diskon', () {
      final r = _receipt('''
        ALFAMART
        Bon 4KZ-101-2212 Kasir : DEWI
        SUSU UHT 250 3 5,900 17,700
        Disc. (700)
        TEH PUCUK 350 1 4,000 4,000
        Total Item 4 21,700
        Total Disc. 700
        Total Belanja 21,000
        Tunai 50,000
        Kembalian 29,000
        Tgl. 19-12-2026 08:15:33
      ''');
      expect(r.store, 'Alfamart');
      expect(r.date, DateTime(2026, 12, 19));
      expect(_lines(r), [
        'Susu Uht 250 | 3 | 5900',
        'Teh Pucuk 350 | 1 | 4000',
      ]);
      expect(r.discount, 700);
      expect(r.total, 21000);
      expect(r.addsUp, isTrue);
    });

    test('hemat yang sudah termasuk di harga tidak mengurangi lagi', () {
      final r = _receipt('''
        INDOMARET
        SABUN CAIR 1 18000 18,000
        TOTAL 18,000
        ANDA HEMAT 4,000
      ''');
      expect(r.discount, 0);
      expect(r.total, 18000);
    });
  });

  test('nama barang dan jumlah yang tercetak di dua baris', () {
    final r = _receipt('''
      SUPER INDO
      Jl. Ir. H. Juanda No. 40
      INDOMIE GORENG
      3 x 3.100 9.300
      8991002101234 KOPI KAPAL API
      1 PCS x 14.500 14.500
      APEL FUJI
      0,532 x 35.000 18.620
      Total 42.420
      Debit BCA 42.420
      17/12/2026 19:02
    ''');
    expect(r.store, 'Superindo');
    expect(_lines(r), [
      'Indomie Goreng | 3 | 3100',
      'Kopi Kapal Api | 1 | 14500',
      'Apel Fuji | 0,532 | 35000',
    ]);
    expect(r.total, 42420);
    expect(r.addsUp, isTrue);
  });

  test('struk rumah makan: jumlah di depan, pajak dan layanan ditambahkan', () {
    final r = _receipt('''
      Warung Bu Sri
      Meja 4   20 Des 2026
      2 Nasi Goreng 50.000
      1 Es Teh Manis 8.000
      Subtotal 58.000
      Service 5% 2.900
      PB1 10% 6.090
      Total 66.990
    ''');
    expect(r.store, 'Warung Bu Sri');
    expect(r.date, DateTime(2026, 12, 20));
    expect(_lines(r), ['Nasi Goreng | 2 | 25000', 'Es Teh Manis | 1 | 8000']);
    expect(r.tax, 8990);
    expect(r.total, 66990);
    expect(r.addsUp, isTrue);
  });

  test('jumlah dan harga satuan yang tercetak di bawah nama dan totalnya', () {
    final r = _receipt('''
      Kedai Rasa
      Nasi Goreng 50.000
      2 x 25.000
      Kopi Susu x2 36.000
      Total 86.000
    ''');
    expect(_lines(r), ['Nasi Goreng | 2 | 25000', 'Kopi Susu | 2 | 18000']);
  });

  test('jasa servis adalah barang, bukan biaya layanan', () {
    final r = _receipt('''
      Bengkel Jaya
      Service Ringan 75.000
      Oli Mesin 60.000
      Total 135.000
    ''');
    expect(r.items, hasLength(2));
    expect(r.tax, 0);
  });

  test('biaya layanan tanpa persen dan sebelum subtotal', () {
    final r = _receipt('''
      Kedai Rasa
      Nasi Goreng 58.000
      Service Charge 2.900
      Total 60.900
    ''');
    expect(_lines(r), ['Nasi Goreng | 1 | 58000']);
    expect(r.tax, 2900);
  });

  test('dua barang berurutan yang harganya sama', () {
    final r = _receipt('''
      Kedai Rasa
      TEH MANIS
      1 5.000 5.000
      KOPI HITAM 5.000
      TOTAL 10.000
    ''');
    expect(_lines(r), ['Teh Manis | 1 | 5000', 'Kopi Hitam | 1 | 5000']);
  });

  group('struk dengan lebih dari satu total', () {
    test('yang dipakai adalah total setelah pajak', () {
      final r = _receipt('''
        Kedai Rasa
        Nasi Goreng 58.000
        Total 58.000
        PB1 10% 5.800
        Total Bayar 63.800
      ''');
      expect(r.tax, 5800);
      expect(r.total, 63800);
    });

    test('yang dipakai adalah total setelah diskon', () {
      final r = _receipt('''
        Kedai Rasa
        Nasi Goreng 18.000
        Total 18.000
        Diskon 2.000
        Total Bayar 16.000
      ''');
      expect(r.discount, 2000);
      expect(r.total, 16000);
    });

    test('uang yang diserahkan tidak dianggap total', () {
      final r = _receipt('''
        Kedai Rasa
        Nasi Goreng 43.000
        Total 43.000
        Total Bayar 50.000
        Kembali 7.000
      ''');
      expect(r.total, 43000);
    });
  });

  group('susunan lain', () {
    test('angka tercetak di atas nama barang', () {
      final r = _receipt('''
        Kedai Rasa
        12.12.2026 18:20
        1 35.000 Rp35.000
        NASI GORENG SEAFOOD
        2 3.000 Rp6.000
        ES TEH TAWAR
        TOTAL Rp41.000
      ''');
      expect(_lines(r), [
        'Nasi Goreng Seafood | 1 | 35000',
        'Es Teh Tawar | 2 | 3000',
      ]);
    });

    test('jumlah di atas, nama dan totalnya di bawah', () {
      final r = _receipt('''
        Toko Roti
        2X @11000
        DONAT GULA 22,000
        SUBTOTAL 22,000
        TOTAL 22,000
      ''');
      expect(_lines(r), ['Donat Gula | 2 | 11000']);
    });

    test('keterangan di bawah harga bukan nama barang', () {
      final r = _receipt('''
        Kedai Rasa
        KOPI SUSU
        1 x 18.000 18.000
        LESS SUGAR
        TOTAL 18.000
      ''');
      expect(_lines(r), ['Kopi Susu | 1 | 18000']);
    });

    test('nama bank bisa berarti promo atau pembayaran', () {
      final r = _receipt('''
        Kedai Rasa
        PROMO BCA 54,455
        BCA PROMO UDON 10,909
        SUB. TOTAL 65,364
        SVC CHG 5% 3,268
        RESTAURANT TAX 6,863
        GRAND TOTAL
        BCA EDC [75,495] 75,495
      ''');
      expect(r.items, hasLength(2));
      expect(r.tax, 10131);
      expect(r.total, 75495);
    });

    test('total kembalian dan jumlah barang bukan total belanja', () {
      final r = _receipt('''
        Ayam Juara
        1 XL Crispy Chicken 40,000
        ITEMS:1 40,000
        Total. Change :60,000
        Pay Cash 100,000
      ''');
      expect(_lines(r), ['XL Crispy Chicken | 1 | 40000']);
      expect(r.total, 40000);
    });

    test('diskon bernomor, total bersih, dan biaya layanan yang disingkat', () {
      final r = _receipt('''
        Kedai Rasa
        1 Mango Lemon Tea Rp29,090
        1 Sliders Set Rp113,636
        1 Discount BCA 15% -Rp21,409
        Net Total: Rp121,317
        Srv Ch Rp6,066
        TAX Rp12,738
        TOTAL: Rp140,121
      ''');
      expect(r.items, hasLength(2));
      expect(r.discount, 21409);
      expect(r.tax, 18804);
      expect(r.total, 140121);
    });

    test('total yang tidak terbaca ditaksir dengan pajak setelah subtotal', () {
      final result = _read('''
        Kedai Rasa
        Es Teh 16.363
        Sub Total 16.363
        Pajak Resto 1.636
        Grand Total 17,9?9
      ''')!;
      expect(result.receipt.total, 17999);
      expect(result.totalFound, isFalse);
    });

    test('tanpa total, subtotal yang cocok dipakai', () {
      final r = _receipt('''
        Toko Herbal
        Propolis Cair 1 156000
        Sub Total 156000
        Tunai 158000
        Kembalian 0
      ''');
      expect(r.total, 156000);
    });

    test('subtotal tidak menggantikan total bila ada biaya tak dikenal', () {
      final r = _receipt('''
        Kedai Rasa
        Roti Bakar 28.182
        Subtotal 28.182
        Lain-lain 2.818
        Total 31.000
      ''');
      expect(r.total, 31000);
      expect(r.addsUp, isFalse);
    });

    test('beberapa sebutan pajak restoran', () {
      for (final tax in ['PB1 10%', 'PB-1 (10%)', 'PBI', 'PBJT 10%', 'Pajak']) {
        final r = _receipt('''
          Kedai Rasa
          Roti Bakar 28.182
          Subtotal 28.182
          $tax 2.818
          Total 31.000
        ''');
        expect(r.tax, 2818, reason: tax);
        expect(r.addsUp, isTrue, reason: tax);
      }
    });

    test('baris total tidak menjadi nama barang', () {
      final r = _receipt('''
        Kedai Rasa
        NASI GORENG
        2 x 25.000
        TOTAL 50.000
      ''');
      expect(_lines(r), ['Nasi Goreng | 2 | 25000']);
      expect(r.total, 50000);
    });

    test('jumlah barang di dalam baris total', () {
      for (final total in ['TOTAL (2 item)', 'TOTAL (Qty 2.00)', '2 TOTAL']) {
        final r = _receipt('ROTI 60.000\nSUSU 60.000\n$total 120.000');
        expect(r.total, 120000, reason: total);
        expect(r.items, hasLength(2), reason: total);
      }
    });

    test('subtotal tidak menutupi total yang salah baca', () {
      final r = _receipt('''
        Kedai Rasa
        Nasi Goreng 58.000
        Subtotal 58.000
        PB1 10% 5.800
        Total 68.800
      ''');
      expect(r.total, 68800);
      expect(r.addsUp, isFalse);
    });
  });

  group('tulisan yang kurang rapi', () {
    test('label yang meleset satu huruf tetap dikenali', () {
      final r = _receipt('''
        TOKO SEMBILAN
        ROTI TAWAR 15.000
        TELUR 1 KG 28.000
        SUBTTL 43.000
        *** T8TAI Re43. 000
        CASH 50.000
        CHANCE 7.000
      ''');
      expect(r.items, hasLength(2));
      expect(r.total, 43000);
    });

    test('barang yang namanya mirip label tetap barang', () {
      const names = [
        'Tuna', 'Tuna Sandwich', 'Hash Brown', 'Grande Latte', 'Bayam', //
        'Pot Bunga', 'Jam Dinding', '7UP',
      ];
      final r = _receipt(
        [
          'Kedai Rasa',
          for (final name in names) '$name 5.000',
          'TOTAL 40.000',
        ].join('\n'),
      );
      expect([for (final i in r.items) i.name], names);
      expect(r.total, 40000);
    });

    test('huruf yang bentuknya mirip angka di dalam harga', () {
      final r = _receipt('''
        TOKO SEMBILAN
        TAHU S8,000
        TEMPE I1,00O
        TAS BELANJA
        1 e120,000) 0% 120,000
        TOTAL 189,000.
      ''');
      expect(_lines(r), [
        'Tahu | 1 | 58000',
        'Tempe | 1 | 11000',
        'Tas Belanja | 1 | 120000',
      ]);
      expect(r.total, 189000);
    });

    test('Rp, sen, spasi di tengah angka, dan huruf O sebagai nol', () {
      final r = _receipt('''
        Toko Maju Jaya
        Gula Pasir 1kg Rp 17.500,00
        Minyak Goreng 2L Rp. 36. 900
        Beras 5kg 7O.000
        Telur 20 000
        TOTAL Rp 144, 4D0
      ''');
      expect(_lines(r), [
        'Gula Pasir 1kg | 1 | 17500',
        'Minyak Goreng 2L | 1 | 36900',
        'Beras 5kg | 1 | 70000',
        'Telur | 1 | 20000',
      ]);
      expect(r.total, 144400);
    });

    test('nol terakhir yang hilang dan huruf O di ukuran barang', () {
      final r = _receipt('''
        Warung Bu Sri
        Jam 19.30
        1 Ayam Bakar 32.00
        3 Es Teh Manis 24.00O
        AQUA 60OML 5.000
        Total 61.000
      ''');
      expect(_lines(r), [
        'Ayam Bakar | 1 | 32000',
        'Es Teh Manis | 3 | 8000',
        'Aqua 600ML | 1 | 5000',
      ]);
    });

    test('jumlah yang salah baca dibetulkan dari harga satuan dan total', () {
      final r = _receipt('''
        INDOMARET
        INDOMIE GORENG 8 3100 9,300
        TOTAL 9,300
      ''');
      expect(_lines(r), ['Indomie Goreng | 3 | 3100']);
    });

    test('angka total yang tercetak di baris berikutnya', () {
      final r = _receipt('''
        TOKO SEMBILAN
        ROTI TAWAR 1 15.000 15.000
        TOTAL
        15.000
      ''');
      expect(r.total, 15000);
      expect(r.items, hasLength(1));
    });

    test('total yang tidak terbaca dihitung dari tunai dikurangi kembali', () {
      final r = _receipt('''
        TOKO SEMBILAN
        ROTI TAWAR 15.000
        TELUR 1 KG 28.000
        TUNAI 50.000
        KEMBALI 7.000
      ''');
      expect(r.total, 43000);
    });

    test('total yang salah baca diganti bila tunai dan barang cocok', () {
      final r = _receipt('''
        TOKO SEMBILAN
        ROTI TAWAR 15.000
        TELUR 1 KG 28.000
        TOTAL 48.000
        TUNAI 50.000
        KEMBALI 7.000
      ''');
      expect(r.total, 43000);
    });

    test('tanpa total dan tunai, total dihitung dari barang dan ditandai', () {
      final result = _read('''
        TOKO SEMBILAN
        ROTI TAWAR 15.000
        TELUR 1 KG 28.000
      ''')!;
      expect(result.receipt.total, 43000);
      expect(result.totalFound, isFalse);
      expect(_read('ROTI 5.000\nTOTAL 5.000')!.totalFound, isTrue);
    });

    test('harga tanpa titik ribuan', () {
      final r = _receipt(
        'TOKO A\nROTI 5000\nSUSU 250 1 7000 7000\nTOTAL 12000',
      );
      expect(_lines(r), ['Roti | 1 | 5000', 'Susu 250 | 1 | 7000']);
      expect(r.total, 12000);
    });
  });

  group('tanggal', () {
    Receipt withDate(String row) =>
        _receipt('TOKO A\n$row\nROTI 5.000\nTOTAL 5.000');

    test('mengenali beberapa cara penulisan', () {
      expect(withDate('05/11/26 12:01').date, DateTime(2026, 11, 5));
      expect(withDate('2026-11-05 12:01').date, DateTime(2026, 11, 5));
      expect(withDate('Tanggal: 5 November 2026').date, DateTime(2026, 11, 5));
      expect(withDate('05-Okt-2026').date, DateTime(2026, 10, 5));
      expect(withDate('Tgl16/12/2026').date, DateTime(2026, 12, 16));
    });

    test('angka satu yang terbaca sebagai huruf tidak mengubah tanggal', () {
      expect(withDate('Tanggal: l6/12/2026').date, DateTime(2026, 12, 16));
      expect(withDate('I6-l2-2026').date, DateTime(2026, 12, 16));
    });

    test('tanggal yang mustahil atau belum terjadi diabaikan', () {
      for (final row in [
        '31.02.26',
        '25.12.2026',
        '45/13/2026',
        'POS/2.1.12',
        'S6/12/2026',
        '',
      ]) {
        final result = _read('TOKO A\n$row\nROTI 5.000\nTOTAL 5.000')!;
        expect(result.dateFound, isFalse, reason: row);
        expect(result.receipt.date, _today, reason: row);
      }
    });
  });

  test('nama toko kosong bila yang terbaca hanya alamat dan telepon', () {
    final r = _receipt('''
      JL. MERDEKA NO. 5
      TELP 022-4201234
      ROTI 5.000
      TOTAL 5.000
    ''');
    expect(r.store, '');
  });

  test('angka yang terlalu kecil bukan total', () {
    final result = _read('ROTI 43.636\nTOTAL 46.66')!;
    expect(result.totalFound, isFalse);
    expect(result.receipt.total, 43636);
  });

  test('foto yang bukan struk menghasilkan null', () {
    expect(_read(''), isNull);
    expect(_read('Selamat pagi\nJangan lupa bawa payung\nBab 3'), isNull);
    expect(_read('Sejarah kota\nDibangun tahun 1950'), isNull);
  });

  group('menyusun potongan tulisan menjadi baris', () {
    TextPiece piece(String text, double left, double y) => (
      text: text,
      start: Point(left, y),
      end: Point(left + 80, y),
      height: 20,
    );

    test('kolom kiri dan kanan digabung, urut dari atas', () {
      expect(
        joinRows([
          piece('9.300', 400, 102),
          piece('TOTAL', 20, 140),
          piece('INDOMIE', 20, 100),
          piece('9.300', 400, 141),
        ]),
        ['INDOMIE 9.300', 'TOTAL 9.300'],
      );
    });

    test('kolom harga yang bergeser karena kertas melengkung', () {
      expect(
        joinRows([
          for (final (i, name) in ['ROTI', 'SUSU', 'TOTAL'].indexed) ...[
            piece(name, 20, 100 + i * 28),
            piece('${i + 1}.000', 400, 100 + i * 28 - 12),
          ],
        ]),
        ['ROTI 1.000', 'SUSU 2.000', 'TOTAL 3.000'],
      );
    });

    test('harga dicocokkan dengan ujung kanan namanya', () {
      TextPiece slanted(String text, List<double> at) => (
        text: text,
        start: Point(at[0], at[1]),
        end: Point(at[2], at[3]),
        height: 23,
      );
      expect(
        joinRows([
          slanted('Subtotal', [69, 621.5, 145, 626.5]),
          slanted('PB1', [69.5, 649.5, 155.5, 651.5]),
          slanted('100,909', [418, 636, 490, 633]),
          slanted('10,091', [430, 665.5, 492, 665.5]),
        ]),
        ['Subtotal 100,909', 'PB1 10,091'],
      );
    });

    test('foto yang miring tetap tersusun benar', () {
      const degrees = 6.0;
      const a = degrees * pi / 180;
      Point<double> turn(Point<double> p) =>
          Point(p.x * cos(a) - p.y * sin(a), p.x * sin(a) + p.y * cos(a));
      TextPiece tilted(String text, double x, double y) {
        final p = piece(text, x, y);
        return (
          text: text,
          start: turn(p.start),
          end: turn(p.end),
          height: p.height,
        );
      }

      expect(
        joinRows([
          tilted('INDOMIE', 20, 100),
          tilted('9.300', 600, 100),
          tilted('AQUA', 20, 130),
          tilted('7.000', 600, 130),
        ], degrees: degrees),
        ['INDOMIE 9.300', 'AQUA 7.000'],
      );
    });
  });
}
