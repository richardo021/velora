import 'package:flutter_test/flutter_test.dart';
import 'package:money_app/core/money.dart';

void main() {
  test('rupiah ditulis dengan titik ribuan', () {
    expect(rupiah(0), 'Rp0');
    expect(rupiah(45000), 'Rp45.000');
    expect(rupiah(1250000), 'Rp1.250.000');
    expect(rupiah(-500), '-Rp500');
  });

  test('jumlah barang ditulis tanpa nol yang tidak perlu', () {
    expect(formatQty(3), '3');
    expect(formatQty(0.532), '0,532');
  });

  test('jumlah yang diketik dibaca sama dengan yang ditampilkan', () {
    for (final qty in [3.0, 0.5, 0.532, 1500.0, 1250.5]) {
      expect(parseQty(formatQty(qty)), qty);
    }
    expect(parseQty('0.532'), 0.532);
    expect(parseQty('1.5'), 1.5);
    expect(parseQty(''), isNull);
  });

  test('uang yang diketik dibaca tanpa titik ribuan', () {
    expect(parseMoney('1.250.000'), 1250000);
    expect(parseMoney(''), 0);
  });
}
