class ReceiptItem {
  const ReceiptItem({required this.name, this.qty = 1, required this.price});

  factory ReceiptItem.fromJson(Map<String, dynamic> json) => ReceiptItem(
    name: json['name'] as String,
    qty: (json['qty'] as num).toDouble(),
    price: json['price'] as int,
  );

  final String name;
  final double qty;

  /// Harga satu barang, dalam rupiah.
  final int price;

  int get total => (qty * price).round();
}

/// Isi struk belanja.
class Receipt {
  const Receipt({
    this.store = '',
    required this.date,
    this.items = const [],
    this.discount = 0,
    this.tax = 0,
    required this.total,
  });

  /// Bentuk yang dipakai versi pertama aplikasi.
  factory Receipt.fromJson(Map<String, dynamic> json) => Receipt(
    store: json['store'] as String,
    date: DateTime.parse(json['date'] as String),
    items: [
      for (final item in json['items'] as List)
        ReceiptItem.fromJson(item as Map<String, dynamic>),
    ],
    discount: json['discount'] as int,
    tax: json['tax'] as int,
    total: json['total'] as int,
  );

  final String store;
  final DateTime date;
  final List<ReceiptItem> items;
  final int discount;
  final int tax;
  final int total;

  int get itemsTotal => items.fold(0, (sum, item) => sum + item.total);

  /// Pajak di struk kadang sudah termasuk di harga barang, kadang ditambahkan.
  /// Yang dipilih adalah yang paling dekat dengan [total].
  bool get taxIncluded {
    final withoutTax = itemsTotal - discount;
    return (withoutTax - total).abs() < (withoutTax + tax - total).abs();
  }

  /// Total menurut daftar barang.
  int get expectedTotal => itemsTotal - discount + (taxIncluded ? 0 : tax);

  /// Selisih sampai seratus rupiah wajar karena kasir membulatkan.
  bool get addsUp => items.isEmpty || (expectedTotal - total).abs() <= 100;

  Receipt copyWith({
    String? store,
    DateTime? date,
    List<ReceiptItem>? items,
    int? discount,
    int? tax,
    int? total,
  }) => Receipt(
    store: store ?? this.store,
    date: date ?? this.date,
    items: items ?? this.items,
    discount: discount ?? this.discount,
    tax: tax ?? this.tax,
    total: total ?? this.total,
  );
}
