import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:money_app/scan/scanner.dart';

import 'fake_phone.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late FakePhone phone;
  setUp(() => phone = FakePhone());

  test('nama dan harga dari kolom berbeda disatukan menjadi barang', () async {
    phone.blocks = [
      textBlock([textLine('TOKO MAJU', 20, 0), textLine('ROTI', 20, 40)]),
      textBlock([textLine('5.000', 300, 42), textLine('5.000', 300, 80)]),
      textBlock([textLine('TOTAL', 20, 78)]),
    ];
    final result = await readReceipt('struk.jpg');
    expect(result!.receipt.store, 'Toko Maju');
    expect(result.receipt.items.single.name, 'Roti');
    expect(result.receipt.total, 5000);
    expect(phone.readerCalls.last, 'vision#closeTextRecognizer');
  });

  test('foto tanpa tulisan menghasilkan null', () async {
    expect(await readReceipt('kosong.jpg'), isNull);
  });

  test('pembaca tetap ditutup saat gagal', () async {
    phone.readerBroken = true;
    await expectLater(
      readReceipt('rusak.jpg'),
      throwsA(isA<PlatformException>()),
    );
    expect(phone.readerCalls.last, 'vision#closeTextRecognizer');
  });
}
