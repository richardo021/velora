import 'dart:math';

import 'receipt.dart';

/// [dateFound] dan [totalFound] bernilai false bila isinya hanya perkiraan,
/// supaya layar bisa meminta pengguna memeriksanya.
typedef ScanResult = ({Receipt receipt, bool dateFound, bool totalFound});

/// Potongan tulisan di foto. [start] dan [end] adalah titik tengah sisi kiri dan
/// kanannya.
typedef TextPiece = ({
  String text,
  Point<double> start,
  Point<double> end,
  double height,
});

/// Menyusun potongan tulisan menjadi baris struk, urut dari atas.
///
/// Nama barang dan harganya sering terbaca sebagai dua potongan terpisah, dan
/// foto jarang lurus, jadi kemiringan [degrees] diluruskan dulu. Setiap
/// potongan lalu disambung ke tetangga kirinya yang paling sejajar, supaya
/// kertas yang agak melengkung tetap terbaca.
List<String> joinRows(List<TextPiece> pieces, {double degrees = 0}) {
  final a = degrees * pi / 180;
  Point<double> level(Point<double> p) =>
      Point(p.x * cos(a) + p.y * sin(a), p.y * cos(a) - p.x * sin(a));
  final sorted = <TextPiece>[
    for (final p in pieces)
      (
        text: p.text,
        start: level(p.start),
        end: level(p.end),
        height: p.height,
      ),
  ]..sort((a, b) => a.start.x.compareTo(b.start.x));

  final rows = <List<TextPiece>>[];
  for (final p in sorted) {
    double gap(List<TextPiece> row) => (row.last.end.y - p.start.y).abs();
    final nearest = rows.isEmpty
        ? null
        : rows.reduce((a, b) => gap(b) < gap(a) ? b : a);
    if (nearest != null &&
        gap(nearest) < 0.7 * min(p.height, nearest.last.height)) {
      nearest.add(p);
    } else {
      rows.add([p]);
    }
  }
  rows.sort((a, b) => a.first.start.y.compareTo(b.first.start.y));
  return [for (final row in rows) row.map((p) => p.text).join(' ')];
}

/// Mengubah baris tulisan menjadi isi struk, atau null bila bukan struk.
ScanResult? parseReceipt(List<String> rows, DateTime today) {
  final lines = [
    for (final row in rows)
      if (_clean(row) case final line when line.isNotEmpty) line,
  ];
  // Harga tanpa titik ribuan hanya dipercaya bila seluruh struk begitu. Di
  // struk lain, angka seperti itu biasanya ukuran barang atau kode pos.
  final bare = !lines.any((l) => !_noise.hasMatch(l) && _grouped.hasMatch(l));

  int? amountAt(int i) =>
      _amount(lines[i]) ??
      (i + 1 < lines.length && _onlyNumber.hasMatch(lines[i + 1])
          ? _amount(lines[i + 1])
          : null);

  final labels = [for (final line in lines) _label(line)];
  bool isEnd(int i) =>
      !_times.hasMatch(lines[i]) &&
      _endLabels.any((l) => l.hasMatch(labels[i]));
  bool isLabel(int i) =>
      isEnd(i) ||
      _tax.hasMatch(labels[i]) ||
      _discount.hasMatch(labels[i]) ||
      _noise.hasMatch(lines[i]) ||
      _dateIn(lines[i], today) != null;
  ReceiptItem? itemAt(int i) =>
      i < lines.length && !isLabel(i) ? _itemIn(lines[i], bare: bare) : null;
  bool isName(int i) =>
      i >= 0 &&
      i < lines.length &&
      !isLabel(i) &&
      _letters.hasMatch(lines[i]) &&
      itemAt(i) == null;

  // Sebagian struk mencetak angkanya dulu, lalu nama barangnya di bawah.
  final numberRows = [
    for (final (i, line) in lines.indexed)
      if (line.contains(' ') && itemAt(i)?.name == '') i,
  ];
  final nameBelow =
      numberRows.isNotEmpty &&
      !isName(numberRows.first - 1) &&
      numberRows.every((i) => isName(i + 1));

  DateTime? date;
  String? store, waitingName;
  final items = <ReceiptItem>[];
  // Urut dari sebutan yang paling pasti berarti jumlah akhir.
  final totals = List.generate(_totals.length, (_) => <int>[]);
  final subtotals = <int>[], saved = <int>[];
  var itemDiscount = 0, finalDiscount = 0, tax = 0;
  int? paid, change;
  var itemsDone = false;

  for (var i = 0; i < lines.length; i++) {
    final line = lines[i];
    if (_dateIn(line, today) case final found?) {
      date ??= found;
      continue;
    }
    if (_noise.hasMatch(line)) continue;

    final label = labels[i];
    final amount = amountAt(i);
    if (_tax.hasMatch(label) ||
        _service.hasMatch(label) &&
            (itemsDone || label.contains(RegExp('%|charge|chg')))) {
      tax += amount ?? 0;
      continue;
    }
    if (_discount.hasMatch(label) || _negative.hasMatch(line)) {
      itemsDone ? finalDiscount += amount ?? 0 : itemDiscount += amount ?? 0;
      continue;
    }
    if (isEnd(i) || itemsDone && _bank.hasMatch(label)) {
      itemsDone = items.isNotEmpty;
      waitingName = null;
      if (amount == null) continue;
      if (_savedTotal.hasMatch(label)) {
        saved.add(amount);
      } else if (_change.hasMatch(label)) {
        change ??= amount;
      } else if (_payment.hasMatch(label) || _bank.hasMatch(label)) {
        paid ??= amount;
      } else if (_subtotal.hasMatch(label)) {
        subtotals.add(amount);
      } else {
        totals[_totals.indexWhere((t) => t.hasMatch(label))].add(amount);
      }
      continue;
    }
    if (itemsDone) continue;

    final item = itemAt(i);
    final next = itemAt(i + 1);
    if (item == null) {
      if (!_letters.hasMatch(line)) continue;
      waitingName = line;
      if (items.isEmpty && !_notStore.hasMatch(line)) store ??= line;
    } else if (item.name.isNotEmpty) {
      items.add(item);
      waitingName = null;
    } else if (waitingName == null &&
        items.isNotEmpty &&
        items.last.qty == 1 &&
        items.last.total == item.total) {
      // "Nasi Goreng 50.000" lalu "2 x 25.000" di bawahnya.
      items.add(_named(item, items.removeLast().name));
    } else if (next != null &&
        next.name.isNotEmpty &&
        next.total == item.total &&
        _perPiece.hasMatch(line)) {
      // "2 x 25.000" lalu "Nasi Goreng 50.000" di bawahnya.
      items.add(_named(item, next.name));
      i++;
    } else if (nameBelow) {
      items.add(_named(item, lines[++i]));
    } else if (waitingName != null) {
      if (store == waitingName) store = null;
      items.add(_named(item, waitingName));
      waitingName = null;
    }
  }

  final sum = items.fold(0, (sum, item) => sum + item.total);
  final discounts = {
    itemDiscount + finalDiscount,
    finalDiscount,
    itemDiscount,
    ...saved,
  }.where((d) => d > 0).followedBy([0]);
  final printed = [
    ...totals.expand((t) => t),
    if (paid != null && paid > (change ?? 0)) paid - (change ?? 0),
  ];
  if (printed.isEmpty && (items.isEmpty || bare)) return null;
  final choices = [
    ...printed,
    // Setelah pajak atau diskon, subtotal bukan lagi jumlah yang dibayar.
    if (totals.every((t) => t.isEmpty) && tax == 0 && discounts.first == 0)
      ...subtotals,
    // Pajak yang tercetak setelah subtotal ditambahkan ke tagihan.
    if (printed.isEmpty) sum - discounts.first + (subtotals.isEmpty ? 0 : tax),
  ];

  // Struk sering memuat beberapa total dan diskon. Yang benar adalah pasangan
  // yang cocok dengan jumlah harga barang.
  final (total, discount) =
      [
        for (final discount in discounts)
          for (final added in [tax, 0])
            for (final total in choices)
              if ((sum - discount + added - total).abs() <= 100)
                (total, discount),
      ].firstOrNull ??
      (choices.first, discounts.first);

  return (
    receipt: Receipt(
      store: _knownStore(lines) ?? _tidy(store ?? ''),
      date: date ?? DateTime(today.year, today.month, today.day),
      items: items,
      discount: discount,
      tax: tax,
      total: total,
    ),
    dateFound: date != null,
    totalFound: printed.contains(total),
  );
}

RegExp _words(String pattern) => RegExp(pattern, caseSensitive: false);

final _noise = _words(
  r'^(jl|jln|jalan|telp?|tlp|phone|npwp|kasir|cashier|operator|no|nomor|'
  r'member|poin|point|saldo|sms|call|www|dpp(?!.*ppn)|'
  r'layanan (konsumen|pelanggan)|(jam|pukul|waktu|time)\W*\d+)\b',
);
final _notStore = _words(
  r'^(struk|nota|bon|invoice|receipt|order|meja|table|selamat|welcome|tgl|'
  r'tanggal|pelanggan|customer|shift|pos|kota|kab|kec|kel|rt)\b|'
  r'nama barang|qty|harga|jumlah|@|www',
);
final _letters = _words(r'[a-z].*[a-z].*[a-z]');

final _tax = _words(r'\b(ppn|pb[ -]?[1il]|pbjt|pajak|tax|vat)\b');
final _service = _words(r'^(serv(ice|is)?|srv|svc|biaya layanan|layanan)\b');
final _discount = _words(
  r'^(\d+ )?(disc|disk|potongan|pot\W*(harga|member|\d))',
);
final _negative = RegExp(r'((^|\s)-\d[\d.,]*|\(\d[\d.,]*\)|\d-)$');

final _savedTotal = _words(
  r'^(total |anda |kamu )(dis\b|disc|disk|pot|hemat)|^hemat',
);
final _change = _words(r'^(total\W+)?(uang )?(kembali|change)');
final _payment = _words(
  r'^(pay )?(tunai|cash|(di)?bayar|pembayaran|debit|debet|kredit|qris|gopay|'
  r'ovo|shopeepay|transfer|edc)\b',
);

/// Sebelum daftar barang selesai, nama bank biasanya promo: "BCA PROMO UDON".
final _bank = _words(r'^(bca|bri|bni|mandiri)\b');
final _subtotal = _words(
  r'^((su[b68]|nett?)[ .-]*total|harga jual|[\d.,x ]*(item|qty)|'
  r'(total|jumlah)[ .:]+(item|qty|barang|pcs|produk))',
);
final _totals = [
  _words(r'^grand ?total|\bdue\b'),
  _words(r'^total (belanja|tagihan|harga|penjualan|pembelian|transaksi|akhir)'),
  _words(r'^total\b(?! (di)?bayar| pembayaran)'),
  _words(r'^(total (di)?bayar|total pembayaran|jumlah\b)'),
];

/// Baris yang muncul setelah daftar barang selesai.
final _endLabels = [_savedTotal, _change, _payment, _subtotal, ..._totals];

const _labelWords = [
  'total', 'subtotal', 'grandtotal', 'tunai', 'change', 'kembali', //
  'kembalian', 'jumlah', 'diskon', 'discount', 'service', 'charge', 'pajak',
  'items',
];

/// Tulisan [line] untuk mengenali jenis barisnya. Huruf yang meleset pada label
/// dibetulkan: "SUBTTL", "T8TAL", "CHANCE". Baris yang memuat kata lain
/// dibiarkan, karena mungkin nama barang.
String _label(String line) {
  final text = line
      .toLowerCase()
      .replaceAll(RegExp(r'^\W+'), '')
      .replaceAll(RegExp(r'\bt ?[o0] ?t ?a ?[l1i]\b'), 'total')
      // "2 TOTAL 25.000" berarti total dua barang.
      .replaceFirst(RegExp(r'^\d+ (?=total)'), '');
  var onlyLabels = true;
  final label = text.replaceAllMapped(RegExp(r'(?=\d*[a-z])[a-z\d]{4,}'), (m) {
    final word = m[0]!
        .replaceAll(RegExp('[08]'), 'o')
        .replaceAll('1', 'l')
        .replaceAll('5', 's')
        .replaceAll('6', 'b');
    final match = _labelWords.contains(word)
        ? word
        : _labelWords
              .where((l) => _distance(word, l) <= (l.length < 8 ? 1 : 2))
              .firstOrNull;
    if (match == null || word == 'tuna') onlyLabels = false;
    return match ?? word;
  });
  return onlyLabels ? label : text;
}

/// Banyaknya huruf yang harus diganti, ditambah, atau dibuang agar [a] sama
/// dengan [b].
int _distance(String a, String b) {
  var row = List.generate(b.length + 1, (j) => j);
  for (var i = 0; i < a.length; i++) {
    final next = [i + 1];
    for (var j = 0; j < b.length; j++) {
      next.add(
        [
          next[j] + 1,
          row[j + 1] + 1,
          row[j] + (a[i] == b[j] ? 0 : 1),
        ].reduce(min),
      );
    }
    row = next;
  }
  return row.last;
}

/// Nama yang dikenal orang, dicari juga dari nama perusahaan di struknya karena
/// logo toko sering tidak terbaca.
final _stores = {
  'Indomaret': _words('indomaret|indomarco'),
  'Alfamart': _words('alfamart|sumber alfaria'),
  'Alfamidi': _words('alfamidi|midi utama'),
  'Superindo': _words('super ?indo'),
  'Hypermart': _words('hypermart|matahari putra'),
  'Transmart': _words('transmart|trans retail'),
};

String? _knownStore(List<String> lines) => _stores.entries
    .where((store) => lines.any(store.value.hasMatch))
    .map((store) => store.key)
    .firstOrNull;

const _shortMonths = {
  'jan': 1, 'feb': 2, 'mar': 3, 'apr': 4, 'mei': 5, 'may': 5, 'jun': 6, //
  'jul': 7, 'agu': 8, 'ags': 8, 'agt': 8, 'aug': 8, 'sep': 9, 'okt': 10,
  'oct': 10, 'nov': 11, 'des': 12, 'dec': 12,
};

/// Satu angka yang menempel pada huruf ditolak, karena hurufnya bisa jadi angka
/// yang salah baca: "S6/12" mungkin 16 Desember, bukan 6 Desember.
const _day = r'(?<d>(?<!\d)\d{2}|(?<!\w)\d)';

final _datePatterns = [
  RegExp(r'(?<!\d)(?<y>\d{4})[-./](?<m>\d{1,2})[-./](?<d>\d{1,2})(?!\d)'),
  RegExp('$_day ?[-./] ?(?<m>\\d{1,2}) ?[-./] ?(?<y>\\d{4}|\\d{2})(?!\\d)'),
  _words(
    '$_day[-./ ]*(?<m>${_shortMonths.keys.join('|')})'
    '(uar[iy]|ruar[iy]|et|ch|il|[iey]|s?tus|ust(us)?|t|t?ember|ober)?'
    "[-./,' ]+(?<y>\\d{4}|\\d{2})(?!\\d)",
  ),
];

DateTime? _dateIn(String line, DateTime today) {
  for (final pattern in _datePatterns) {
    for (final m in pattern.allMatches(line)) {
      final day = int.parse(m.namedGroup('d')!);
      final monthText = m.namedGroup('m')!;
      final month =
          int.tryParse(monthText) ?? _shortMonths[monthText.toLowerCase()]!;
      var year = int.parse(m.namedGroup('y')!);
      if (year < 100) year += 2000;
      final date = DateTime(year, month, day);
      // DateTime menggeser tanggal mustahil: 31 Februari menjadi 3 Maret.
      // Kode kasir seperti "2.1.12" juga mirip tanggal, tetapi terlalu lama.
      if (date.month == month &&
          date.day == day &&
          !date.isAfter(today) &&
          year >= today.year - 5) {
        return date;
      }
    }
  }
  return null;
}

final _grouped = RegExp(r'\d[.,]\d{3}(?!\d)');
final _onlyNumber = RegExp(r'^\d[\d.,]*$');
final _moneyText = RegExp(r'^(\d{1,3}(?:[.,]\d{3})+|\d{1,7})(?:[.,]\d{1,2})?$');

int? _money(String text) {
  final whole = _moneyText.firstMatch(text)?[1];
  return whole == null ? null : int.parse(whole.replaceAll(RegExp('[.,]'), ''));
}

/// Angka terakhir yang cukup besar untuk berupa uang.
int? _amount(String line) {
  final last = RegExp(r'\d[\d.,]*\d')
      .allMatches(line.replaceAll(RegExp(r'\d+([.,]\d+)? ?%'), ''))
      .map((m) => m[0]!)
      .where((text) => text.replaceAll(RegExp('[.,]'), '').length >= 3)
      .map(_money)
      .lastOrNull;
  return last != null && last >= 100 ? last : null;
}

/// Huruf yang bentuknya mirip angka.
const _digitLike = {
  'O': '0', 'o': '0', 'Q': '0', 'D': '0', 'I': '1', 'l': '1', '|': '1', //
  'Z': '2', 'S': '5', 'b': '6', 'G': '6', 'B': '8',
};

String _digits(String text) =>
    text.split('').map((c) => _digitLike[c] ?? c).join();

String _clean(String row) => row
    .replaceAll(RegExp(r'\s+'), ' ')
    .trim()
    // "Rp" juga sering terbaca "Rr" atau "Re".
    .replaceAll(
      _words(r'\b((rp|idr)[. ]*(?=[-(\d])|r[er](?=\d{1,3}[.,] ?\d{3}))'),
      '',
    )
    // "36. 900" dan "36 000" menjadi "36.900" dan "36.000".
    .replaceAllMapped(
      RegExp(r'(\d) ?([.,]) ?([\dOoQD]{3})(?!\w)'),
      (m) => '${m[1]}${m[2]}${m[3]}',
    )
    .replaceAllMapped(RegExp(r'(\d) 000(?!\S)'), (m) => '${m[1]}.000')
    // "S8,00O" menjadi "58,000", dan "l6/12/2026" menjadi "16/12/2026".
    .replaceAllMapped(
      RegExp(
        r'(?<!\S)(?=(\D*\d){2})[\dOoQDIl|ZSbGB]{1,3}'
        r'([.,][\dOoQDIl|ZSbGB]{3})+(?!\w)',
      ),
      (m) => _digits(m[0]!),
    )
    .replaceAllMapped(
      RegExp(r'(?<!\S)(?=\S*\d)(?=\S*[-./,])[\dOoIl|./,:-]+(?!\S)'),
      (m) => _digits(m[0]!),
    )
    // "60OML" menjadi "600ML".
    .replaceAllMapped(_words(r'(\d) ?o(?=(ml|gr?|kg|l)\b)'), (m) => '${m[1]}0')
    // "32.00" menjadi "32.000". Harga rupiah tidak memakai sen setelah titik
    // ribuan, jadi nol terakhirnya pasti terpotong.
    .replaceAllMapped(
      RegExp(r'(?<![\d.,])[1-9]\d{1,2}[.,]\d0$'),
      (m) => '${m[0]}0',
    )
    .replaceAllMapped(RegExp(r'(\d{3})[.,]+(?= |$)'), (m) => m[1]!)
    // "1 PCS x 14.500" dan "2X @5.000" menjadi "1 x 14.500" dan "2 x 5.000".
    .replaceAllMapped(
      _words(r'(\d) ?([a-z]{1,4}\.? )?[x@*][x@* ]*(?=[\d.,]{3,}( |$))'),
      (m) => '${m[1]} x ',
    )
    // "Kopi Susu x2 36.000" menjadi "Kopi Susu 2 36.000".
    .replaceAllMapped(
      _words(r'([a-z)]) x ?(\d{1,2})(?= )'),
      (m) => '${m[1]} ${m[2]}',
    )
    // Nomor kode batang dan nomor urut.
    .replaceAll(RegExp(r'(?<!\S)\d{8,14}(?!\S)'), '')
    .replaceAll(RegExp(r'^ *\d{1,2}[.)] (?=\D)'), '')
    .trim();

final _times = RegExp(
  r'^(.*?) ?(\d[\d.,]*) x (\d[\d.,]*)(?: =? ?(\d[\d.,]*))?$',
);
final _perPiece = RegExp(r'^\d[\d.,]* x \d[\d.,]*$');
final _filler = _words(r'^([:=-]|pcs|pc|bh|buah)$');

/// Barang di satu baris, atau null bila barisnya tidak memuat harga. Namanya
/// kosong bila baris hanya berisi angka.
ReceiptItem? _itemIn(String line, {required bool bare}) {
  if (_times.firstMatch(line) case final m?) {
    final price = _money(m[3]!);
    if (price == null) return null;
    final total = _money(m[4] ?? '');
    final choices = _quantities(m[2]!);
    final qty = choices.firstWhere(
      (qty) => total != null && _near(qty * price, total),
      orElse: () => choices.first,
    );
    return ReceiptItem(name: _tidy(m[1]!), qty: qty, price: price);
  }

  final words = line.split(' ');
  final numbers = <String>[];
  while (words.isNotEmpty &&
      (_money(words.last) != null || _filler.hasMatch(words.last))) {
    final word = words.removeLast();
    if (!_filler.hasMatch(word)) numbers.insert(0, word);
  }
  if (numbers.isEmpty) return null;

  ReceiptItem item(int used, double qty, int price) => _withLeadingQty(
    ReceiptItem(
      name: _tidy([...words, ...numbers.take(numbers.length - used)].join(' ')),
      qty: qty,
      price: price,
    ),
  );

  final total = _money(numbers.last)!;
  if (numbers.length >= 3) {
    final price = _money(numbers[numbers.length - 2])!;
    final printed = _quantities(numbers[numbers.length - 3]);
    for (final qty in printed) {
      if (price > 0 && _near(qty * price, total)) return item(3, qty, price);
    }
    // Jumlah yang salah baca dihitung ulang dari harga satuan dan totalnya.
    if (price >= 100 && printed.first <= 99 && total % price == 0) {
      return item(3, total / price, price);
    }
  }
  if (!bare && !_grouped.hasMatch(numbers.last)) return null;
  if (numbers.length >= 2) {
    final other = _money(numbers[numbers.length - 2])!;
    if (other > 0 &&
        other <= 99 &&
        total % other == 0 &&
        total / other >= 100) {
      return item(2, other.toDouble(), total ~/ other);
    }
    if (other >= 100 && total % other == 0 && total / other <= 99) {
      return item(2, total / other, other);
    }
  }
  return total >= 500 ? item(1, 1, total) : null;
}

/// "2 Nasi Goreng 50.000" berarti dua porsi.
ReceiptItem _withLeadingQty(ReceiptItem item) {
  final m = _words(r'^(\d{1,2}) ?x? (?=[a-z])').firstMatch(item.name);
  if (m == null) return item;
  final count = int.parse(m[1]!);
  final name = item.name.substring(m.end);
  if (item.qty == count) {
    return ReceiptItem(name: name, qty: item.qty, price: item.price);
  }
  if (item.qty != 1 || count == 0 || item.price % count != 0) return item;
  return ReceiptItem(
    name: name,
    qty: count.toDouble(),
    price: item.price ~/ count,
  );
}

/// "0,532" bisa berarti 0,532 kg atau 532 buah, jadi keduanya dicoba.
List<double> _quantities(String text) => [
  ?double.tryParse(text.replaceAll(',', '.')),
  ?_money(text)?.toDouble(),
];

bool _near(double a, int b) => (a - b).abs() <= 50;

ReceiptItem _named(ReceiptItem item, String name) =>
    ReceiptItem(name: _tidy(name), qty: item.qty, price: item.price);

/// "INDOMIE GRG 85G" menjadi "Indomie Grg 85G". Kosong bila [text] bukan kata.
String _tidy(String text) {
  final name = text.replaceAll(RegExp(r'^[^\w(]+|[^\w)]+$'), '');
  if (!name.contains(_words('[a-z]{2}'))) return '';
  if (name.contains(RegExp('[a-z]'))) return name;
  return name.replaceAllMapped(
    RegExp(r'\b(?!(?:PT|CV|UD|TB|RM)\b)[A-Z]{2,}\b'),
    (m) => m[0]![0] + m[0]!.substring(1).toLowerCase(),
  );
}
