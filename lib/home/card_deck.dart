import 'dart:math';
import 'dart:ui' show clampDouble;

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../accounts/account.dart';
import '../accounts/account_card.dart';
import '../accounts/account_page.dart';
import '../core/app_scope.dart';
import '../core/widgets.dart';

/// Kartu di beranda sedang disembunyikan sebagai percobaan. Ubah menjadi `true`
/// untuk menampilkannya lagi. Di daftar akun, kartunya selalu tampil.
/// Bukan const, supaya tes tetap bisa memeriksa kartunya.
bool showsCardsOnHome = false;

/// Kartu semua akun, bertumpuk. Digeser ke atas untuk kartu berikutnya, dan ke
/// bawah untuk yang sebelumnya.
class CardDeck extends StatefulWidget {
  const CardDeck(this.accounts, {super.key});

  final List<Account> accounts;

  @override
  State<CardDeck> createState() => _CardDeckState();
}

class _CardDeckState extends State<CardDeck>
    with SingleTickerProviderStateMixin, AutomaticKeepAliveClientMixin {
  /// Berapa kartu yang mengintip di balik yang terdepan, dan setinggi apa.
  static const _behind = 2;
  static const _peek = 14.0;

  /// Kartu yang terdepan, berupa pecahan selama kartunya bergerak.
  late final _page = AnimationController.unbounded(
    vsync: this,
    // Mengikuti pilihan "hapus animasi" di HP.
    animationBehavior: AnimationBehavior.normal,
  );
  var _front = 0;
  var _cardHeight = 1.0;

  int get _last => widget.accounts.length - 1;

  @override
  void didUpdateWidget(CardDeck old) {
    super.didUpdateWidget(old);
    if (_front > _last) _page.value = (_front = _last).toDouble();
  }

  @override
  void dispose() {
    _page.dispose();
    super.dispose();
  }

  void _show(int index) {
    if (index != _front) {
      HapticFeedback.selectionClick();
      setState(() => _front = index);
    }
    _page.animateTo(
      index.toDouble(),
      duration: const Duration(milliseconds: 380),
      curve: Curves.easeOutCubic,
    );
  }

  void _drag(DragUpdateDetails finger) => _page.value = clampDouble(
    _page.value - finger.primaryDelta! / _cardHeight,
    max(0, _front - 1),
    min(_last, _front + 1).toDouble(),
  );

  void _release(DragEndDetails finger) {
    final moved = _page.value - _front;
    final speed = -finger.primaryVelocity!;
    // Dilempar balik berarti batal.
    final far = speed.abs() > 300 ? moved * speed > 0 : moved.abs() > 0.3;
    _show(far ? _front + moved.sign.toInt() : _front);
  }

  void _open() =>
      push<void>(context, AccountPage(account: widget.accounts[_front]));

  String _spoken(int index) => [
    spokenAccount(context, widget.accounts[index]),
    context.t(
      '${index + 1} dari ${widget.accounts.length}',
      '${index + 1} of ${widget.accounts.length}',
    ),
  ].join(', ');

  /// Kartu terdepan tetap sama setelah halaman digulir jauh.
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final hasNext = _front < _last, hasPrevious = _front > 0;
    return Semantics(
      container: true,
      label: context.t('Kartu akun', 'Account cards'),
      value: _spoken(_front),
      increasedValue: hasNext ? _spoken(_front + 1) : null,
      decreasedValue: hasPrevious ? _spoken(_front - 1) : null,
      onIncrease: hasNext ? () => _show(_front + 1) : null,
      onDecrease: hasPrevious ? () => _show(_front - 1) : null,
      onTap: _open,
      excludeSemantics: true,
      child: LayoutBuilder(
        builder: (context, room) {
          final width = min(room.maxWidth, AccountCard.maxWidth);
          _cardHeight = width / AccountCard.shape(context);
          return Center(
            child: RawGestureDetector(
              gestures: {
                _CardDrag: GestureRecognizerFactoryWithHandlers<_CardDrag>(
                  _CardDrag.new,
                  (drag) => drag
                    ..canMove = ((down) => down ? _front > 0 : _front < _last)
                    ..gestureSettings = MediaQuery.gestureSettingsOf(context)
                    ..onUpdate = _drag
                    ..onEnd = _release,
                ),
              },
              child: ClipRect(
                clipper: const _TopEdge(),
                child: SizedBox(
                  width: width,
                  height: _cardHeight + min(_last, _behind) * _peek,
                  child: _stack(),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _stack() {
    final cards = [
      for (final (i, account) in widget.accounts.indexed)
        RepaintBoundary(
          child: AccountButton(
            account,
            // Kartu yang mengintip maju ke depan.
            onTap: i == _front ? _open : () => _show(_front + 1),
          ),
        ),
    ];
    return AnimatedBuilder(
      animation: _page,
      builder: (context, _) {
        final page = _page.value;
        final top = page.floor();
        return Stack(
          clipBehavior: Clip.none,
          children: [
            // Dari yang paling belakang.
            for (var i = min(_last, (page + _behind).ceil()); i >= top; i--)
              _placed(i, i - page, cards[i]),
          ],
        );
      },
    );
  }

  /// [depth] adalah jarak dari kartu terdepan. Yang negatif sedang keluar ke
  /// atas.
  Widget _placed(int index, double depth, Widget card) => Positioned(
    key: ValueKey(index),
    top: depth * (depth < 0 ? _cardHeight : _peek),
    left: 0,
    right: 0,
    child: Opacity(
      opacity: clampDouble(_behind + 1 - depth, 0, 1),
      child: Transform.scale(
        alignment: Alignment.bottomCenter,
        scale: depth < 0 ? 1 : 1 - 0.06 * depth,
        child: card,
      ),
    ),
  );
}

/// Menggeser kartu hanya bila masih ada kartu ke arah itu. Kalau tidak,
/// gerakannya dibiarkan menggulir halaman.
class _CardDrag extends VerticalDragGestureRecognizer {
  late bool Function(bool down) canMove;

  @override
  bool hasSufficientGlobalDistanceToAccept(
    PointerDeviceKind pointerDeviceKind,
    double? deviceTouchSlop,
  ) =>
      super.hasSufficientGlobalDistanceToAccept(
        pointerDeviceKind,
        deviceTouchSlop,
      ) &&
      canMove(globalDistanceMoved > 0);
}

/// Kartu yang keluar menghilang di tepi atas, tetapi bayangannya boleh melewati
/// tepi yang lain.
class _TopEdge extends CustomClipper<Rect> {
  const _TopEdge();

  @override
  Rect getClip(Size size) =>
      Rect.fromLTRB(-40, 0, size.width + 40, size.height + 40);

  @override
  bool shouldReclip(_TopEdge old) => false;
}
