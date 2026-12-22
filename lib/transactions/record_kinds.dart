import 'package:material_ui/material_ui.dart';

import '../core/app_scope.dart';
import '../core/fields.dart';
import 'transaction.dart';

/// Lima jenis catatan baru. Utang dan piutang diisi di halaman yang lain,
/// tetapi pilihannya tetap sama di kedua halaman.
enum Entry {
  expense,
  income,
  transfer,
  borrow,
  lend;

  static Entry of(Kind kind) => switch (kind) {
    Kind.income => income,
    Kind.transfer => transfer,
    _ => expense,
  };

  Kind get kind => switch (this) {
    income => Kind.income,
    transfer => Kind.transfer,
    _ => Kind.expense,
  };

  bool get isDebt => this == borrow || this == lend;
}

/// Mengganti halaman isian tanpa gerakan, karena yang berganti hanya jenis
/// catatannya. Saat ditutup, halamannya bergerak seperti biasa.
void swapPage(BuildContext context, Widget page) =>
    Navigator.pushReplacement(context, _Swap<void>(page));

class _Swap<T> extends MaterialPageRoute<T> {
  _Swap(Widget page) : super(builder: (_) => page);

  @override
  Duration get transitionDuration => Duration.zero;

  @override
  Duration get reverseTransitionDuration => const Duration(milliseconds: 300);
}

/// Pilihan jenis catatan: uang yang berpindah di baris atas, pinjam-meminjam
/// di baris bawah. Dengan [debtsOnly], hanya baris bawahnya.
class RecordKinds extends StatelessWidget {
  const RecordKinds({
    super.key,
    required this.value,
    required this.onPick,
    this.debtsOnly = false,
  });

  final Entry value;
  final ValueChanged<Entry> onPick;
  final bool debtsOnly;

  @override
  Widget build(BuildContext context) {
    String name(Entry entry) => switch (entry) {
      Entry.expense => context.t('Pengeluaran', 'Expense'),
      Entry.income => context.t('Pemasukan', 'Income'),
      Entry.transfer => 'Transfer',
      Entry.borrow => context.t('Utang', 'Borrow'),
      Entry.lend => context.t('Piutang', 'Lend'),
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 8,
      children: [
        for (final group in [
          if (!debtsOnly) const [Entry.expense, Entry.income, Entry.transfer],
          const [Entry.borrow, Entry.lend],
        ])
          Choices(
            values: group,
            value: group.contains(value) ? value : null,
            name: name,
            onPick: onPick,
          ),
      ],
    );
  }
}
