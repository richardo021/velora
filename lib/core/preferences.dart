import 'package:material_ui/material_ui.dart';

import 'money.dart';
import 'store.dart';

enum Language { id, en }

enum TextSize {
  normal(1),
  large(1.2),
  extraLarge(1.45);

  const TextSize(this.scale);

  final double scale;
}

/// Cara aplikasi tampil. Nilai yang tidak dikenal dianggap belum dipilih.
extension Preferences on Store {
  Language get language => _read('language', Language.values, Language.id);

  TextSize get textSize => _read('textSize', TextSize.values, TextSize.normal);

  ThemeMode get theme => _read('theme', ThemeMode.values, ThemeMode.system);

  /// Saldo dan isi kartu akun ditutup, misalnya karena ada orang di dekatnya.
  bool get hidesBalance => setting('hideBalance') != null;

  /// [amount] seperti yang boleh terlihat di layar.
  String shownBalance(int amount) =>
      hidesBalance ? hiddenMoney : rupiah(amount);

  T _read<T extends Enum>(String key, List<T> values, T fallback) =>
      values.asNameMap()[setting(key)] ?? fallback;
}
