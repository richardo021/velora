import 'package:flutter_test/flutter_test.dart';
import 'package:money_app/scan/receipt.dart';

Receipt _receipt({int total = 16300, int discount = 0, int tax = 0}) => Receipt(
  store: 'Indomaret',
  date: DateTime(2026, 12, 18),
  items: const [
    ReceiptItem(name: 'Indomie', qty: 3, price: 3100),
    ReceiptItem(name: 'Aqua', qty: 2, price: 3500),
  ],
  discount: discount,
  tax: tax,
  total: total,
);

void main() {
  test('cocok bila pajak sudah termasuk maupun ditambahkan', () {
    expect(_receipt().addsUp, isTrue);
    expect(_receipt(tax: 1615).addsUp, isTrue);
    expect(_receipt(tax: 1630, total: 17930).addsUp, isTrue);
    expect(_receipt(discount: 300, total: 16000).addsUp, isTrue);
  });

  test('pembulatan kasir sampai seratus rupiah dianggap cocok', () {
    expect(_receipt(total: 16350).addsUp, isTrue);
  });

  test('tidak cocok bila selisihnya besar', () {
    expect(_receipt(total: 26300).addsUp, isFalse);
  });

  test('total menurut barang mengikuti cara pajak dicantumkan', () {
    expect(_receipt(tax: 1615, total: 16000).expectedTotal, 16300);
    expect(_receipt(tax: 1630, total: 18000).expectedTotal, 17930);
    expect(_receipt(discount: 300, total: 50000).expectedTotal, 16000);
  });

  test('total tanpa rincian barang tidak dianggap salah', () {
    expect(Receipt(date: DateTime(2026), total: 5000).addsUp, isTrue);
  });
}
