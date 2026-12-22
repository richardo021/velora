import 'dart:ui';

import 'account.dart';

/// Bank dan dompet digital yang punya gambar kartu sendiri di assets/cards.
/// Menambah satu berarti menambah satu baris di sini dan satu gambar dengan
/// nama yang sama.
enum Brand {
  gopay('GoPay', 'go-?pay', Color(0xFF005DD0), kind: AccountKind.wallet),
  jago('Bank Jago', 'jago', Color(0xFFFDC61A), ink: Color(0xFF2B2000)),
  mandiri('Bank Mandiri', 'mandiri', Color(0xFF0F3781)),
  seabank('SeaBank', 'sea ?bank', Color(0xFFBF3502)),
  bri('Bank BRI', 'bri|brimo', Color(0xFF043794));

  const Brand(
    this.title,
    this._pattern,
    this.color, {
    this.kind = AccountKind.bank,
    this.ink = const Color(0xFFFFFFFF),
  });

  final String title;
  final String _pattern;
  final AccountKind kind;

  /// Warna di belakang gambarnya, terlihat selama gambarnya dimuat.
  final Color color;

  /// Warna tulisan di atas gambarnya.
  final Color ink;

  String get art => 'assets/cards/$name.webp';

  // shortcut: hanya dari nama akun, simpan pilihan pengguna bila ada yang mau
  // gambar lain dari namanya.
  static Brand? of(Account account) =>
      account.kind != AccountKind.bank && account.kind != AccountKind.wallet
      ? null
      : values
            .where(
              (brand) => RegExp(
                '\\b(${brand._pattern})\\b',
                caseSensitive: false,
              ).hasMatch(account.name),
            )
            .firstOrNull;
}
