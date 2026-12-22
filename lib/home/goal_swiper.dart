import 'package:material_ui/material_ui.dart';

import '../accounts/account.dart';
import '../core/widgets.dart';
import '../savings/goal.dart';
import '../savings/goals_page.dart';
import 'rail.dart';

/// Semua tabungan, satu per satu. Digeser ke kiri untuk yang berikutnya, dan ke
/// kanan untuk yang sebelumnya.
class GoalSwiper extends StatefulWidget {
  const GoalSwiper(this.goals, {super.key});

  final List<Account> goals;

  @override
  State<GoalSwiper> createState() => _GoalSwiperState();
}

class _GoalSwiperState extends State<GoalSwiper>
    with AutomaticKeepAliveClientMixin {
  final _scroll = ScrollController();

  /// Tabungan yang terlihat, berupa pecahan selama kartunya bergerak.
  final _page = ValueNotifier(0.0);

  @override
  void dispose() {
    _scroll.dispose();
    _page.dispose();
    super.dispose();
  }

  /// Tabungan yang terlihat tetap sama setelah halaman digulir jauh.
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    // Yang belum tercapai lebih dulu.
    final goals = [
      for (final reached in [false, true])
        ...widget.goals.where((goal) => goal.reached == reached),
    ];
    final many = goals.length > 1;
    return Column(
      spacing: 14,
      children: [
        LayoutBuilder(
          builder: (context, room) => NotificationListener<ScrollNotification>(
            onNotification: (scroll) {
              final place = scroll.metrics;
              _page.value = place.pixels / place.viewportDimension;
              return true;
            },
            child: SingleChildScrollView(
              controller: _scroll,
              scrollDirection: Axis.horizontal,
              physics: const PageScrollPhysics(),
              // Kartu di sebelahnya mengintip di tepi layar.
              clipBehavior: Clip.none,
              // Tabel membuat semua kartunya setinggi yang tertinggi.
              // IntrinsicHeight tidak bisa, karena isinya memakai LayoutBuilder.
              child: Table(
                defaultVerticalAlignment:
                    TableCellVerticalAlignment.intrinsicHeight,
                defaultColumnWidth: FixedColumnWidth(room.maxWidth),
                children: [
                  TableRow(
                    children: [
                      for (final (i, goal) in goals.indexed)
                        Padding(
                          padding: EdgeInsets.only(right: many ? 12 : 0),
                          child: Card(
                            child: TapRow(
                              onTap: () =>
                                  push<void>(context, const GoalsPage()),
                              // Pembaca layar pindah ke kartu yang mengintip.
                              // Tanpa digeser, yang sesudahnya terlewati.
                              child: Semantics(
                                onDidGainAccessibilityFocus: () =>
                                    _scroll.animateTo(
                                      i * room.maxWidth,
                                      duration: const Duration(
                                        milliseconds: 250,
                                      ),
                                      curve: Curves.easeOut,
                                    ),
                                child: GoalView(goal),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
        if (many) Rail(page: _page, count: goals.length),
      ],
    );
  }
}
