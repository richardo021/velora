import 'package:material_ui/material_ui.dart';

import '../core/app_scope.dart';
import '../core/icons.dart';
import '../core/preferences.dart';
import '../core/theme.dart';
import '../core/widgets.dart';
import 'account.dart';
import 'brand.dart';
import 'cash_card.dart';

const _radius = 22.0;

/// Muka kartu tanpa tulisan: gambar banknya, kartu tunai, atau kartu polos.
class _Face extends StatelessWidget {
  const _Face(this.account, {required this.child});

  final Account account;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final brand = Brand.of(account);
    final corner = BorderRadius.circular(_radius);
    if (account.kind == AccountKind.cash) {
      return ClipRRect(
        borderRadius: corner,
        child: CustomPaint(painter: const CashArt(), child: child),
      );
    }
    return DecoratedBox(
      decoration: BoxDecoration(
        color: brand?.color,
        gradient: brand == null
            ? LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: ColorScheme.of(context).hero,
              )
            : null,
        image: brand == null
            ? null
            : DecorationImage(
                image: AssetImage(brand.art),
                fit: BoxFit.cover,
                // Lambangnya di kiri atas, jadi di sana tidak boleh terpotong.
                alignment: Alignment.topLeft,
                // Gambarnya memuat logo bank, jadi tidak ikut di repositori
                // publik. Tanpa gambar, kartunya cukup memakai warna bank.
                onError: (_, _) {},
              ),
        borderRadius: corner,
      ),
      // Tepi yang terkena cahaya.
      child: DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(
          borderRadius: corner,
          border: Border.all(color: Colors.white.withValues(alpha: 0.22)),
        ),
        child: ClipRRect(
          borderRadius: corner,
          child: CustomPaint(
            painter: brand == null ? const _Rings() : null,
            // Gambar bank sudah memuat tanda ini, tetapi di layar sempit sisi
            // kanannya terpotong.
            foregroundPainter: brand == null || isCramped(context)
                ? _Contactless(brand?.ink ?? Colors.white)
                : null,
            child: child,
          ),
        ),
      ),
    );
  }
}

/// Lingkaran samar di kartu polos, supaya tampak sekeluarga dengan kartu bank.
class _Rings extends CustomPainter {
  const _Rings();

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width * 0.88, size.height * 0.3);
    for (final (radius, alpha) in [(0.62, 0.03), (0.42, 0.04), (0.24, 0.05)]) {
      canvas.drawCircle(
        center,
        size.width * radius,
        Paint()..color = Colors.white.withValues(alpha: alpha),
      );
    }
  }

  @override
  bool shouldRepaint(_Rings old) => false;
}

/// Tanda tempel di kanan atas, sebesar dan setempat dengan yang ada di gambar
/// kartu bank.
class _Contactless extends CustomPainter {
  const _Contactless(this.ink);

  /// Pusat lengkungannya dan jari-jari yang terbesar, dibanding lebar kartu.
  static const _center = Offset(0.885, 0.098), _largest = 0.055;

  /// Selebar ini dari tepi kanan, tidak boleh ada tulisan.
  static const room = 0.13;

  final Color ink;

  @override
  void paint(Canvas canvas, Size size) {
    final line = Paint()
      ..color = ink
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = size.width * 0.0066;
    for (var i = 1; i <= 4; i++) {
      canvas.drawArc(
        Rect.fromCircle(
          center: _center * size.width,
          radius: size.width * _largest * i / 4,
        ),
        -0.7,
        1.4,
        false,
        line,
      );
    }
  }

  @override
  bool shouldRepaint(_Contactless old) => old.ink != ink;
}

/// Isi kartu sebuah akun untuk pembaca layar.
String spokenAccount(BuildContext context, Account account) {
  final store = context.store;
  final balance = spokenMoney(context, store.shownBalance(account.balance));
  return '${store.accountName(account)}, $balance';
}

/// Kartu yang bisa ditekan, dengan bayangannya.
class AccountButton extends StatelessWidget {
  const AccountButton(this.account, {super.key, required this.onTap});

  final Account account;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: spokenAccount(context, account),
    onTap: onTap,
    excludeSemantics: true,
    child: Pressable(
      radius: _radius,
      onTap: onTap,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: const .all(.circular(_radius)),
          boxShadow: [
            BoxShadow(
              color: ColorScheme.of(context).shadow.withValues(alpha: 0.22),
              blurRadius: 14,
              offset: const Offset(0, 5),
            ),
          ],
        ),
        child: AccountCard(account),
      ),
    ),
  );
}

/// Kartu rekening dengan saldonya.
class AccountCard extends StatelessWidget {
  const AccountCard(this.account, {super.key});

  static const maxWidth = 420.0;

  final Account account;

  /// Perbandingan lebar dan tinggi. Di layar sempit kartunya lebih tinggi,
  /// supaya tulisannya tidak perlu mengecil.
  static double shape(BuildContext context) => isCramped(context) ? 1.35 : 1.7;

  @override
  Widget build(BuildContext context) => AspectRatio(
    aspectRatio: shape(context),
    child: _Face(
      account,
      child: LayoutBuilder(
        builder: (context, card) {
          final side = card.maxWidth * 0.06;
          return Padding(
            padding: EdgeInsets.all(side),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width:
                      card.maxWidth *
                          (account.kind == AccountKind.cash
                              ? 1
                              : 1 - _Contactless.room) -
                      2 * side,
                  height: card.maxHeight * 0.26,
                  // Di kartu bank, tempat ini sudah berisi lambangnya.
                  child: Brand.of(account) != null
                      ? null
                      : FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.topLeft,
                          child: _header(context),
                        ),
                ),
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.bottomLeft,
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        maxWidth: card.maxWidth - 2 * side,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Yang terlalu panjang mengecil, bukan terpotong.
                          for (final line in _lines(context))
                            FittedBox(fit: BoxFit.scaleDown, child: line),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    ),
  );

  Widget _header(BuildContext context) => Row(
    spacing: 10,
    children: [
      Icon(accountIcon(account.kind), color: Colors.white, size: 28),
      Text(
        context.store.accountName(account),
        style: TextTheme.of(context).titleLarge?.copyWith(color: Colors.white),
      ),
    ],
  );

  /// Nama akunnya sudah ada di atas, sebagai lambang atau tulisan. Lambang yang
  /// sama di dua kartu masih perlu namanya.
  bool _needsName(BuildContext context) {
    final brand = Brand.of(account);
    return brand != null &&
        context.store.accounts.any(
          (other) => other.id != account.id && Brand.of(other) == brand,
        );
  }

  List<Widget> _lines(BuildContext context) {
    final text = TextTheme.of(context);
    final ink = Brand.of(account)?.ink ?? Colors.white;
    final name = context.store.accountName(account);
    return [
      MoneyText(
        _needsName(context)
            ? context.t('Saldo $name', '$name balance')
            : context.t('Saldo', 'Balance'),
        style: text.bodyLarge?.copyWith(color: ink, fontSize: 16),
      ),
      MoneyText(
        context.store.shownBalance(account.balance),
        style: text.headlineSmall?.copyWith(
          color: ink,
          fontSize: 30,
          letterSpacing: -0.3,
        ),
      ),
    ];
  }
}
