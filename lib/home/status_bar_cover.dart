import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

import '../core/widgets.dart';

/// Latar halaman di balik jam HP, supaya isi yang bergulir ke sana tidak
/// bertabrakan dengannya. Yang ditulis sebelum sliver ini tetap terlihat,
/// karena dilukis di atasnya.
class StatusBarCover extends StatelessWidget {
  const StatusBarCover({super.key});

  @override
  Widget build(BuildContext context) => SliverLayoutBuilder(
    builder: (context, page) => _ScreenTop(
      child: SizedBox(
        height: MediaQuery.paddingOf(context).top,
        child: ClipRect(
          // Potongan atas dari cahaya yang sama dengan di balik halamannya.
          child: OverflowBox(
            alignment: Alignment.topCenter,
            maxHeight: page.viewportMainAxisExtent,
            child: const Glow(child: SizedBox.expand()),
          ),
        ),
      ),
    ),
  );
}

/// Menahan [child] di tepi atas layar tanpa mengambil tempat di halamannya.
class _ScreenTop extends SingleChildRenderObjectWidget {
  const _ScreenTop({super.child});

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderScreenTop();
}

class _RenderScreenTop extends RenderSliverSingleBoxAdapter {
  @override
  void performLayout() {
    child!.layout(constraints.asBoxConstraints(), parentUsesSize: true);
    final height = child!.size.height;
    geometry = SliverGeometry(
      paintOrigin:
          constraints.remainingPaintExtent - constraints.viewportMainAxisExtent,
      paintExtent: height,
      maxPaintExtent: height,
      layoutExtent: 0,
      // Isi yang dituju pembaca layar digulir sampai ke bawahnya, bukan ke
      // baliknya.
      maxScrollObstructionExtent: height,
    );
  }

  @override
  double childMainAxisPosition(RenderBox child) => 0;
}
