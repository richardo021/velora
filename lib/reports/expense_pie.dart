import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../core/app_scope.dart';
import '../core/icons.dart';
import '../core/theme.dart';
import '../core/widgets.dart';
import '../transactions/category.dart';
import 'report.dart';

typedef _Part = ({IconData icon, String name, double share, Color shade});

/// Pembagian pengeluaran berupa lingkaran, dengan nama dan bagian tiap
/// kategorinya.
class ExpensePie extends StatelessWidget {
  const ExpensePie(this.spending, {super.key});

  /// Selebihnya terlalu tipis untuk dilihat, jadi digabung.
  static const _most = 6;

  /// Yang terbesar lebih dulu. Tidak kosong.
  final List<CategoryTotal> spending;

  @override
  Widget build(BuildContext context) {
    final parts = _parts(context);
    final list = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 8,
      children: [for (final part in parts) _PartRow(part)],
    );
    return Panel(
      title: context.t('Pengeluaran per kategori', 'Expenses by category'),
      children: [
        LayoutBuilder(
          builder: (context, room) {
            final left =
                room.maxWidth - 16 - _PartRow.leastWidth(context, parts);
            return left < 88
                ? Column(
                    spacing: 20,
                    children: [_Circle(parts, size: 160), list],
                  )
                : Row(
                    spacing: 16,
                    children: [
                      _Circle(parts, size: min(left, 144)),
                      Expanded(child: list),
                    ],
                  );
          },
        ),
      ],
    );
  }

  List<_Part> _parts(BuildContext context) {
    final store = context.store;
    final colors = ColorScheme.of(context);
    final count = min(spending.length, _most);
    final alone = spending.length > _most ? _most - 1 : count;
    final rest = spending.sublist(alone);
    int sum(List<CategoryTotal> some) =>
        some.fold(0, (sum, one) => sum + one.amount);
    final total = sum(spending);
    return [
      for (final (i, (:category, :amount)) in spending.take(alone).indexed)
        (
          icon: categoryIcon(category.icon),
          name: store.categoryName(category),
          share: amount / total,
          shade: colors.slice(i, count),
        ),
      if (rest.isNotEmpty)
        (
          icon: Icons.more_horiz,
          name: context.t(
            '${rest.length} kategori lain',
            '${rest.length} other categories',
          ),
          share: sum(rest) / total,
          shade: colors.slice(count - 1, count),
        ),
    ];
  }
}

/// Nama dan bagian satu potongan, dengan gambar yang sama seperti di
/// lingkarannya.
class _PartRow extends StatelessWidget {
  const _PartRow(this.part);

  static const _mark = 22.0, _gap = 7.0;

  final _Part part;

  /// Lebar tersempit yang tidak membelah satu kata pun.
  static double leastWidth(BuildContext context, List<_Part> parts) =>
      _mark +
      2 * _gap +
      widest(context, [
        for (final part in parts) part.name,
      ], _nameStyle(context)).word +
      widest(context, [
        for (final part in parts) percentOf(part.share),
      ], _shareStyle(context)).word;

  static TextStyle? _nameStyle(BuildContext context) =>
      TextTheme.of(context).bodyMedium;

  static TextStyle? _shareStyle(BuildContext context) =>
      _nameStyle(context)?.copyWith(fontWeight: FontWeight.w600);

  @override
  Widget build(BuildContext context) {
    return MergeSemantics(
      child: Row(
        spacing: _gap,
        children: [
          CircleAvatar(
            radius: _mark / 2,
            backgroundColor: part.shade,
            child: Icon(
              part.icon,
              size: 14,
              color: ColorScheme.of(context).surfaceContainerLowest,
            ),
          ),
          Expanded(child: Text(part.name, style: _nameStyle(context))),
          Text(percentOf(part.share), style: _shareStyle(context)),
        ],
      ),
    );
  }
}

/// Lingkarannya: dari atas, searah jarum jam.
class _Circle extends StatelessWidget {
  const _Circle(this.parts, {required this.size});

  final List<_Part> parts;
  final double size;

  @override
  Widget build(BuildContext context) {
    final card = ColorScheme.of(context).surfaceContainerLowest;
    final icons = <Widget>[];
    var start = -pi / 2;
    for (final (:icon, name: _, :share, shade: _) in parts) {
      final middle = start + share * pi;
      start += share * 2 * pi;
      // Potongan yang lebih kecil tidak muat gambar.
      if (share < 0.1) continue;
      icons.add(
        Align(
          alignment: share == 1
              ? Alignment.center
              : Alignment(cos(middle), sin(middle)) * 0.72,
          child: Icon(icon, size: size * 0.15, color: card),
        ),
      );
    }
    return TweenAnimationBuilder(
      tween: Tween<double>(begin: 0, end: 1),
      duration: const Duration(milliseconds: 800),
      curve: Curves.easeOutCubic,
      builder: (context, shown, icons) => CustomPaint(
        painter: _Slices(parts, card, shown),
        child: Opacity(opacity: shown, child: icons),
      ),
      child: SizedBox.square(
        dimension: size,
        child: Stack(children: icons),
      ),
    );
  }
}

class _Slices extends CustomPainter {
  const _Slices(this.parts, this.gap, this.shown);

  final List<_Part> parts;

  /// Warna celah di antara potongannya.
  final Color gap;

  /// Seberapa jauh lingkarannya terbuka, dari 0 sampai 1.
  final double shown;

  @override
  void paint(Canvas canvas, Size size) {
    final circle = Offset.zero & size;
    var angle = -pi / 2;
    for (final part in parts) {
      final sweep = part.share * 2 * pi * shown;
      canvas.drawArc(circle, angle, sweep, true, Paint()..color = part.shade);
      angle += sweep;
    }
    if (parts.length == 1) return;
    angle = -pi / 2;
    final line = Paint()
      ..color = gap
      ..strokeWidth = 2.5;
    for (final part in parts) {
      final edge = Offset.fromDirection(angle, size.width / 2 + 1);
      canvas.drawLine(circle.center, circle.center + edge, line);
      angle += part.share * 2 * pi * shown;
    }
  }

  @override
  bool shouldRepaint(_Slices old) =>
      old.gap != gap || old.shown != shown || !listEquals(old.parts, parts);
}
