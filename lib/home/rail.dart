import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

/// Batang yang menunjukkan kartu keberapa yang terlihat. [page] berupa pecahan
/// selama kartunya bergerak.
class Rail extends StatelessWidget {
  const Rail({super.key, required this.page, required this.count});

  final ValueListenable<double> page;
  final int count;

  @override
  Widget build(BuildContext context) {
    final colors = ColorScheme.of(context);
    const shape = StadiumBorder();
    return Container(
      width: 72,
      height: 6,
      decoration: ShapeDecoration(
        color: colors.surfaceContainerHighest,
        shape: shape,
      ),
      child: ValueListenableBuilder(
        valueListenable: page,
        builder: (context, page, thumb) => Align(
          alignment: Alignment(2 * min(1, page / (count - 1)) - 1, 0),
          child: thumb,
        ),
        child: FractionallySizedBox(
          widthFactor: max(0.2, 1 / count),
          child: DecoratedBox(
            decoration: ShapeDecoration(color: colors.primary, shape: shape),
            child: const SizedBox.expand(),
          ),
        ),
      ),
    );
  }
}
