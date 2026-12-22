import 'account.dart';

/// Bank dan dompet digital yang bisa dipilih langsung di halaman akun, cukup
/// namanya. Kartunya tidak memakai logo atau warna bank, karena itu milik
/// banknya. Menambah satu berarti menambah satu baris di sini.
enum Brand {
  gopay('GoPay', 'go-?pay', kind: AccountKind.wallet),
  jago('Bank Jago', 'jago'),
  mandiri('Bank Mandiri', 'mandiri'),
  seabank('SeaBank', 'sea ?bank'),
  bri('Bank BRI', 'bri|brimo');

  const Brand(this.title, this._pattern, {this.kind = AccountKind.bank});

  final String title;
  final String _pattern;
  final AccountKind kind;

  // shortcut: hanya dari nama akun, simpan pilihan pengguna bila ada yang mau
  // jenis lain dari namanya.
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
