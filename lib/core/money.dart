import 'package:intl/intl.dart';

final _number = NumberFormat.decimalPattern('id');

String rupiah(int amount) =>
    '${amount < 0 ? '-' : ''}Rp${_number.format(amount.abs())}';

/// Pengganti jumlah uang yang sedang disembunyikan. Panjangnya selalu sama,
/// supaya besarnya tidak tertebak.
const hiddenMoney = 'Rp••••••';

int parseMoney(String text) =>
    int.tryParse(text.replaceAll(RegExp(r'\D'), '')) ?? 0;

String formatQty(double qty) => _number.format(qty);

/// "0,5" dan "0.5" berarti setengah, sedangkan "1.500" seribu lima ratus.
double? parseQty(String text) => double.tryParse(
  text.replaceAll(RegExp(r'(?<!^0)\.(?=\d{3}(\D|$))'), '').replaceAll(',', '.'),
);
