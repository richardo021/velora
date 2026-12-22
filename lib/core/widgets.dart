import 'dart:math';

import 'package:material_ui/material_ui.dart';

import 'app_scope.dart';
import 'money.dart';

/// Benar bila tulisan terlalu besar untuk lebar layar, sehingga isi yang
/// biasanya berdampingan perlu disusun ke bawah.
bool isCramped(BuildContext context, {double under = 300}) =>
    MediaQuery.sizeOf(context).width /
        MediaQuery.textScalerOf(context).scale(1) <
    under;

/// Lebar kata yang terpanjang dan kalimat yang terpanjang di [texts], persis
/// seperti nanti ditulis.
({double word, double line}) widest(
  BuildContext context,
  Iterable<String> texts,
  TextStyle? style,
) {
  final painter = _painter(context, texts.join('\n'), style)..layout();
  final width = (
    word: painter.minIntrinsicWidth,
    line: painter.maxIntrinsicWidth,
  );
  painter.dispose();
  return width;
}

TextPainter _painter(BuildContext context, String text, TextStyle? style) =>
    TextPainter(
      text: TextSpan(
        text: text,
        // Pengguna bisa menebalkan semua tulisan lewat setelan HP.
        style: MediaQuery.boldTextOf(context)
            ? style?.copyWith(fontWeight: FontWeight.bold)
            : style,
      ),
      textDirection: TextDirection.ltr,
      textScaler: MediaQuery.textScalerOf(context),
    );

Future<T?> push<T>(BuildContext context, Widget page) =>
    Navigator.push<T>(context, MaterialPageRoute(builder: (_) => page));

/// Jarak tepi halaman. Di layar lebar isinya tetap selebar yang enak dibaca,
/// dan bagian bawahnya tidak tertutup tombol navigasi HP.
EdgeInsets pagePadding(BuildContext context) {
  final side = max(
    isCramped(context) ? 12.0 : 20.0,
    (MediaQuery.sizeOf(context).width - 600) / 2,
  );
  final bottom = 32 + MediaQuery.paddingOf(context).bottom;
  return EdgeInsets.fromLTRB(side, 24, side, bottom);
}

/// Jarak isi kartu dari tepinya.
double cardSide(BuildContext context) => isCramped(context) ? 14 : 20;

/// Isi salah satu menu utama: judul besar, lalu isinya.
class MenuPage extends StatelessWidget {
  const MenuPage({super.key, required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => SafeArea(
    bottom: false,
    child: ListView(
      padding: pagePadding(context),
      children: [
        Semantics(
          header: true,
          child: Text(title, style: TextTheme.of(context).headlineSmall),
        ),
        const SizedBox(height: 20),
        ...children,
      ],
    ),
  );
}

/// Uang, yang oleh pembaca layar disebut "16300 rupiah", bukan "Rp16 titik 300".
class Money extends StatelessWidget {
  const Money(this.amount, {super.key, this.style});

  final int amount;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) => MoneyText(rupiah(amount), style: style);
}

/// [text] untuk pembaca layar, dengan uang yang disebut seperti pada [Money].
String spokenMoney(BuildContext context, String text) => text
    .replaceAllMapped(
      RegExp(r'Rp([\d.]*\d)'),
      (money) => '${money[1]!.replaceAll('.', '')} rupiah',
    )
    .replaceAllMapped(hiddenMoney, (_) => context.t('disembunyikan', 'hidden'));

/// Kalimat yang memuat uang, diucapkan dengan cara yang sama seperti [Money].
class MoneyText extends StatelessWidget {
  const MoneyText(this.text, {super.key, this.style, this.align});

  final String text;
  final TextStyle? style;
  final TextAlign? align;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: style,
    textAlign: align,
    semanticsLabel: spokenMoney(context, text),
  );
}

/// Keterangan di kiri dan angka di kanan, atau bertumpuk bila sempit. Angka
/// yang sangat panjang mengecil, supaya tidak terbelah dan tidak mendesak
/// keterangannya.
class Sides extends StatelessWidget {
  const Sides({super.key, required this.left, required this.right});

  final Widget left;
  final Widget right;

  @override
  Widget build(BuildContext context) => isCramped(context)
      ? Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 4,
          children: [
            left,
            FittedBox(fit: BoxFit.scaleDown, child: right),
          ],
        )
      : LayoutBuilder(
          builder: (context, room) => Row(
            spacing: 16,
            children: [
              Expanded(child: left),
              ConstrainedBox(
                constraints: BoxConstraints(maxWidth: room.maxWidth * 0.6),
                child: FittedBox(fit: BoxFit.scaleDown, child: right),
              ),
            ],
          ),
        );
}

/// Baris yang bisa ditekan di seluruh lebarnya dan dibacakan sebagai satu
/// tombol.
class TapRow extends StatelessWidget {
  const TapRow({super.key, required this.onTap, required this.child});

  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Semantics(
      button: true,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: cardSide(context),
            vertical: 14,
          ),
          child: child,
        ),
      ),
    ),
  );
}

/// Mengecil sedikit selama ditekan. [child] boleh bergambar, karena kilaunya
/// tampil di atasnya.
class Pressable extends StatefulWidget {
  const Pressable({
    super.key,
    required this.onTap,
    required this.radius,
    required this.child,
  });

  final VoidCallback onTap;
  final double radius;
  final Widget child;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  var _pressed = false;

  @override
  Widget build(BuildContext context) => AnimatedScale(
    scale: _pressed ? 0.96 : 1,
    duration: const Duration(milliseconds: 140),
    curve: Curves.easeOut,
    child: Stack(
      fit: StackFit.passthrough,
      children: [
        widget.child,
        Positioned.fill(
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              borderRadius: BorderRadius.circular(widget.radius),
              onTap: widget.onTap,
              onHighlightChanged: (pressed) =>
                  setState(() => _pressed = pressed),
            ),
          ),
        ),
      ],
    ),
  );
}

/// Cahaya lembut di balik bagian atas menu utama.
class Glow extends StatelessWidget {
  const Glow({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = ColorScheme.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          stops: const [0, 0.5],
          colors: [
            // Di latar gelap, cahaya yang sama terasa menyilaukan.
            Color.lerp(
              colors.surface,
              colors.primaryContainer,
              colors.brightness == Brightness.light ? 1 : 0.55,
            )!,
            colors.surface,
          ],
        ),
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: RadialGradient(
            center: const Alignment(1.1, -1.1),
            radius: 1.1,
            colors: [
              colors.primary.withValues(alpha: 0.1),
              colors.primary.withValues(alpha: 0),
            ],
          ),
        ),
        child: child,
      ),
    );
  }
}

/// Satu kartu dengan garis tipis di antara barisnya.
class CardList extends StatelessWidget {
  const CardList({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Card(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, child) in children.indexed) ...[
          if (i > 0) const Divider(),
          child,
        ],
      ],
    ),
  );
}

/// Kartu dengan judul, untuk grafik dan ringkasan.
class Panel extends StatelessWidget {
  const Panel({super.key, required this.title, required this.children});

  /// Lebih sempit dari kartu lain, supaya grafiknya lega.
  static const side = 14.0;

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.fromLTRB(side, 20, side, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text(title, style: TextTheme.of(context).titleLarge),
          ),
          const SizedBox(height: 14),
          ...children,
        ],
      ),
    ),
  );
}

/// Judul sebuah bagian, dengan tombol di kanannya atau di bawahnya bila sempit.
class Heading extends StatelessWidget {
  const Heading(this.title, {super.key, this.action});

  final String title;
  final ({String label, VoidCallback onPressed})? action;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 28, bottom: 8),
    child: Wrap(
      spacing: 16,
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Semantics(
          header: true,
          child: Text(title, style: TextTheme.of(context).titleLarge),
        ),
        if (action case (:final label, :final onPressed))
          TextButton(
            // Rata dengan tepi kartu di bawahnya.
            style: TextButton.styleFrom(padding: EdgeInsets.zero),
            onPressed: onPressed,
            child: Text(label),
          ),
      ],
    ),
  );
}

/// Baris menu: gambar, judul, dan keterangannya.
class MenuRow extends StatelessWidget {
  const MenuRow({
    super.key,
    required this.icon,
    required this.title,
    this.detail,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String? detail;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = TextTheme.of(context);
    final muted = ColorScheme.of(context).onSurfaceVariant;
    return TapRow(
      onTap: onTap,
      child: Row(
        spacing: 14,
        children: [
          CircleIcon(icon),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 2,
              children: [
                Text(title, style: text.titleMedium),
                if (detail case final detail?)
                  MoneyText(
                    detail,
                    style: text.bodyMedium?.copyWith(color: muted),
                  ),
              ],
            ),
          ),
          if (!isCramped(context)) Icon(Icons.chevron_right, color: muted),
        ],
      ),
    );
  }
}

/// Gambar kecil di depan baris. Hanya hiasan, jadi mengalah bila sempit.
class CircleIcon extends StatelessWidget {
  const CircleIcon(this.icon, {super.key});

  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final colors = ColorScheme.of(context);
    final image = Icon(icon, color: colors.primary, size: 24);
    return isCramped(context, under: 240)
        ? image
        : CircleAvatar(
            radius: 22,
            backgroundColor: colors.secondaryContainer,
            child: image,
          );
  }
}

/// Batang yang terisi menurut [share]. Artinya selalu tertulis di dekatnya.
class Meter extends StatelessWidget {
  const Meter(this.share, {super.key, this.color});

  final double share;
  final Color? color;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: TweenAnimationBuilder(
      tween: Tween<double>(begin: 0, end: share.clamp(0, 1).toDouble()),
      duration: const Duration(milliseconds: 700),
      curve: Curves.easeOutCubic,
      builder: (context, share, _) => LinearProgressIndicator(
        value: share,
        color: color,
        backgroundColor: ColorScheme.of(context).surfaceContainerHighest,
        minHeight: 10,
        borderRadius: const .all(.circular(5)),
      ),
    ),
  );
}

/// Berpindah ke waktu sebelum atau sesudahnya.
class StepBar extends StatelessWidget {
  const StepBar({
    super.key,
    required this.label,
    required this.onBack,
    required this.onForward,
  });

  final String label;
  final VoidCallback onBack;

  /// Kosong bila sudah yang terakhir.
  final VoidCallback? onForward;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      IconButton.outlined(
        tooltip: context.t('Sebelumnya', 'Previous'),
        onPressed: onBack,
        icon: const Icon(Icons.chevron_left),
      ),
      Expanded(
        child: Semantics(
          liveRegion: true,
          child: Text(
            label,
            style: TextTheme.of(context).titleLarge,
            textAlign: TextAlign.center,
          ),
        ),
      ),
      IconButton.outlined(
        tooltip: context.t('Berikutnya', 'Next'),
        onPressed: onForward,
        icon: const Icon(Icons.chevron_right),
      ),
    ],
  );
}

class DeleteButton extends StatelessWidget {
  const DeleteButton({super.key, required this.label, required this.onPressed});

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => TextButton.icon(
    style: TextButton.styleFrom(foregroundColor: ColorScheme.of(context).error),
    onPressed: onPressed,
    icon: const Icon(Icons.delete_outline),
    label: Text(label),
  );
}

enum Mood { good, check, problem }

/// Kabar yang perlu dilihat pengguna. Langsung dibacakan pembaca layar.
class Message extends StatelessWidget {
  const Message({
    super.key,
    required this.mood,
    required this.title,
    this.body,
    this.action,
  });

  final Mood mood;
  final String title;
  final String? body;
  final ({String label, VoidCallback onPressed})? action;

  @override
  Widget build(BuildContext context) {
    final colors = ColorScheme.of(context);
    final text = TextTheme.of(context);
    final (background, color, icon) = switch (mood) {
      Mood.good => (
        colors.secondaryContainer,
        colors.onSecondaryContainer,
        Icons.check_circle_outline,
      ),
      Mood.check => (
        colors.tertiaryContainer,
        colors.onTertiaryContainer,
        Icons.info_outline,
      ),
      Mood.problem => (
        colors.errorContainer,
        colors.onErrorContainer,
        Icons.error_outline,
      ),
    };
    return Card(
      color: background,
      elevation: 0,
      // Di dalam kartu, supaya tanda dan tulisannya menyatu. Bila terpisah,
      // Android tidak mengucapkannya.
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Semantics(
              liveRegion: true,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 14,
                children: [
                  Icon(icon, color: color, size: 28),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 4,
                      children: [
                        Text(
                          title,
                          style: text.titleMedium?.copyWith(
                            color: color,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        if (body case final body?)
                          MoneyText(
                            body,
                            style: text.bodyMedium?.copyWith(color: color),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            if (action case (:final label, :final onPressed))
              Padding(
                padding: const EdgeInsets.only(top: 8, left: 30),
                child: TextButton(
                  style: TextButton.styleFrom(foregroundColor: color),
                  onPressed: onPressed,
                  child: Text(
                    label,
                    style: const TextStyle(
                      decoration: TextDecoration.underline,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Halaman yang belum punya isi.
class EmptyNote extends StatelessWidget {
  const EmptyNote({
    super.key,
    this.icon,
    required this.title,
    required this.body,
  });

  /// Kosong berarti gambar struk.
  final IconData? icon;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    final text = TextTheme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 28),
      child: Column(
        spacing: 8,
        children: [
          if (icon case final icon?)
            CircleAvatar(
              radius: 44,
              backgroundColor: ColorScheme.of(context).secondaryContainer,
              child: Icon(
                icon,
                size: 44,
                color: ColorScheme.of(context).primary,
              ),
            )
          else
            const ReceiptArt(),
          const SizedBox(height: 8),
          Text(title, style: text.titleLarge, textAlign: TextAlign.center),
          Text(
            body,
            style: text.bodyLarge?.copyWith(
              color: ColorScheme.of(context).onSurfaceVariant,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}

/// Bertanya sebelum sesuatu hilang. [stay] adalah pilihan yang aman. Tulisan
/// dan kedua tombolnya selebar dialognya. Tanpa [go], dialog ini hanya
/// memberi tahu. [warning] salah bila [go] tidak membuang apa pun. [icon]
/// tampil besar di atas judulnya, dan [detail] di atas [body].
Future<bool> confirm(
  BuildContext context, {
  required String title,
  required String body,
  required String stay,
  required String? go,
  bool warning = true,
  ({IconData icon, Color color})? icon,
  Widget? detail,
}) async =>
    await showDialog<bool>(
      context: context,
      builder: (context) {
        const most = 440.0;
        final side = cardSide(context);
        // Dialog mengukur isinya lebih dulu, jadi LayoutBuilder tidak bisa
        // dipakai di sini.
        final room =
            min(MediaQuery.sizeOf(context).width - 40, most) - 2 * side;
        return AlertDialog(
          scrollable: true,
          constraints: const BoxConstraints(maxWidth: most),
          // Jarak tepi bawaan mengecil saat tulisannya besar, sehingga tidak
          // lagi sejajar dengan tombolnya.
          titlePadding: EdgeInsets.zero,
          title: Padding(
            padding: EdgeInsets.fromLTRB(side, 24, side, 10),
            child: icon == null
                ? Text(title)
                : Column(
                    spacing: 16,
                    children: [
                      Container(
                        width: 72,
                        height: 72,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: icon.color.withValues(alpha: 0.14),
                        ),
                        child: Icon(icon.icon, size: 38, color: icon.color),
                      ),
                      Text(title, textAlign: TextAlign.center),
                    ],
                  ),
          ),
          contentPadding: EdgeInsets.zero,
          content: Container(
            width: most,
            padding: EdgeInsets.symmetric(horizontal: side),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 20,
              children: [
                ?detail,
                _EvenText(body, room: room),
              ],
            ),
          ),
          actionsPadding: EdgeInsets.fromLTRB(side, 36, side, side),
          actions: [
            TwoButtons(
              room: room,
              other: go == null
                  ? null
                  : (go, () => Navigator.pop(context, true)),
              main: (stay, () => Navigator.pop(context, false)),
              warning: warning,
            ),
          ],
        );
      },
    ) ??
    false;

/// Kalimat yang rata di kiri dan kanan [room].
///
/// Bila hanya diratakan, katanya bisa sangat renggang. Maka ukuran tulisannya
/// dipilih dari 16 sampai 18, yang barisnya paling penuh. Bila tidak ada yang
/// pas, tepi kanannya dibiarkan tidak rata.
class _EvenText extends StatelessWidget {
  const _EvenText(this.text, {required this.room});

  final String text;
  final double room;

  @override
  Widget build(BuildContext context) {
    final style = DialogTheme.of(context).contentTextStyle;
    var best = (size: 18.0, gap: double.infinity);
    for (var size = 18.0; size >= 16; size -= 0.5) {
      final painter = _painter(context, text, style?.copyWith(fontSize: size))
        ..layout(maxWidth: room);
      final lines = painter.computeLineMetrics();
      // Tambahan jarak antar kata yang terbesar. Baris terakhir tidak diratakan.
      var gap = 0.0;
      for (final line in lines.take(lines.length - 1)) {
        final start = painter.getPositionForOffset(Offset(0, line.baseline));
        final words = painter.getLineBoundary(start).textInside(text).trim();
        final spaces = ' '.allMatches(words).length;
        gap = max(gap, (room - line.width) / max(spaces, 1));
      }
      painter.dispose();
      if (gap < best.gap) best = (size: size, gap: gap);
      // Sudah rapat, jadi tidak perlu tulisan yang lebih kecil.
      if (gap <= 5) break;
    }
    return MoneyText(
      text,
      style: style?.copyWith(fontSize: best.size),
      align: best.gap < 12 ? TextAlign.justify : TextAlign.start,
    );
  }
}

/// Dua tombol sama besar yang penuh dari tepi kiri sampai tepi kanan [room].
/// Bila tulisannya tidak muat bersebelahan, [main] di atas [other]. Tanpa
/// [other], [main] memenuhi barisnya.
class TwoButtons extends StatelessWidget {
  const TwoButtons({
    super.key,
    required this.room,
    required this.other,
    required this.main,
    this.warning = false,
    this.small = false,
  });

  final double room;
  final (String, VoidCallback)? other;
  final (String, VoidCallback) main;

  /// Benar bila [other] membuang sesuatu.
  final bool warning;

  /// Untuk di dalam daftar. Yang bisa ditekan tetap setinggi 48.
  final bool small;

  @override
  Widget build(BuildContext context) {
    const gap = 12.0;
    final padding = EdgeInsets.symmetric(
      horizontal: 12,
      vertical: small ? 8 : 14,
    );
    final text = TextTheme.of(context).labelLarge
        ?.copyWith(fontSize: small ? 16 : null);
    final size = small ? const Size(64, 42) : null;
    final shape = small
        ? const RoundedRectangleBorder(borderRadius: .all(.circular(14)))
        : null;
    final colors = ColorScheme.of(context);
    final color = warning ? colors.error : colors.primary;
    final other = this.other;
    final buttons = [
      if (other != null)
        OutlinedButton(
          style: OutlinedButton.styleFrom(
            padding: padding,
            textStyle: text,
            minimumSize: size,
            shape: shape,
            foregroundColor: color,
            side: BorderSide(color: color, width: 1.5),
          ),
          onPressed: other.$2,
          child: Text(other.$1),
        ),
      FilledButton(
        style: FilledButton.styleFrom(
          padding: padding,
          textStyle: text,
          minimumSize: size,
          shape: shape,
        ),
        onPressed: main.$2,
        child: Text(main.$1),
      ),
    ];
    final name = widest(context, [?other?.$1, main.$1], text);
    if (name.line + padding.horizontal <= (room - gap) / 2) {
      return Row(
        spacing: gap,
        children: [for (final button in buttons) Expanded(child: button)],
      );
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      verticalDirection: VerticalDirection.up,
      spacing: gap,
      children: buttons,
    );
  }
}

/// Kertas struk dengan tepi bawah bergerigi.
class Paper extends StatelessWidget {
  const Paper({super.key, required this.child, this.tooth = 14});

  final Widget child;
  final double tooth;

  @override
  Widget build(BuildContext context) => PhysicalShape(
    clipper: _TornEdge(tooth),
    clipBehavior: Clip.antiAlias,
    color: ColorScheme.of(context).surfaceContainerLowest,
    elevation: 1.5,
    shadowColor: ColorScheme.of(context).shadow.withValues(alpha: 0.35),
    child: Material(type: MaterialType.transparency, child: child),
  );
}

class _TornEdge extends CustomClipper<Path> {
  const _TornEdge(this.tooth);

  final double tooth;

  @override
  Path getClip(Size size) {
    final step = size.width / (size.width / tooth).round();
    final valley = size.height - step / 2;
    final corner = Radius.circular(tooth);
    final path = Path()
      ..moveTo(0, valley)
      ..lineTo(0, tooth)
      ..arcToPoint(Offset(tooth, 0), radius: corner)
      ..lineTo(size.width - tooth, 0)
      ..arcToPoint(Offset(size.width, tooth), radius: corner)
      ..lineTo(size.width, valley);
    for (var x = size.width; x > step / 2; x -= step) {
      path
        ..lineTo(x - step / 2, size.height)
        ..lineTo(x - step, valley);
    }
    return path..close();
  }

  @override
  bool shouldReclip(_TornEdge old) => old.tooth != tooth;
}

/// Garis putus-putus seperti di struk.
class DashedLine extends StatelessWidget {
  const DashedLine({super.key});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
    child: CustomPaint(
      size: const Size(double.infinity, 2),
      painter: _Dashes(ColorScheme.of(context).outline),
    ),
  );
}

class _Dashes extends CustomPainter {
  const _Dashes(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color.withValues(alpha: 0.6)
      ..strokeWidth = 1.5;
    for (var x = 0.0; x < size.width; x += 9) {
      canvas.drawLine(Offset(x, 1), Offset(min(x + 5, size.width), 1), paint);
    }
  }

  @override
  bool shouldRepaint(_Dashes old) => old.color != color;
}

/// Gambar struk di dalam bingkai foto, hanya hiasan.
class ReceiptArt extends StatelessWidget {
  const ReceiptArt({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = ColorScheme.of(context);
    Widget bar(double width, Color color, [double height = 6]) => Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(3),
      ),
    );
    return ExcludeSemantics(
      child: CustomPaint(
        painter: _Corners(colors.primary),
        child: SizedBox(
          width: 150,
          height: 150,
          child: Center(
            child: Paper(
              tooth: 10,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 16, 14, 20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 9,
                  children: [
                    bar(30, colors.onSurface),
                    const SizedBox(height: 1),
                    bar(52, colors.outlineVariant),
                    bar(52, colors.outlineVariant),
                    bar(52, colors.outlineVariant),
                    bar(52, colors.primary, 10),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Corners extends CustomPainter {
  const _Corners(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    const arm = 26.0, radius = 14.0;
    final corner = Path()
      ..moveTo(0, arm)
      ..lineTo(0, radius)
      ..arcToPoint(const Offset(radius, 0), radius: const .circular(radius))
      ..lineTo(arm, 0);
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;
    for (final (x, y) in [(1.0, 1.0), (-1.0, 1.0), (1.0, -1.0), (-1.0, -1.0)]) {
      canvas
        ..save()
        ..translate(x < 0 ? size.width : 0, y < 0 ? size.height : 0)
        ..scale(x, y)
        ..drawPath(corner, paint)
        ..restore();
    }
  }

  @override
  bool shouldRepaint(_Corners old) => old.color != color;
}
