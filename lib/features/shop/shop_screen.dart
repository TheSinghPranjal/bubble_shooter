import 'dart:math' as math;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../application/providers.dart';
import '../../core/audio/audio_service.dart';
import '../../shared/theme/theme.dart';
import '../../shared/widgets/components.dart';
import '../../shared/widgets/popup.dart';

class ShopScreen extends ConsumerStatefulWidget {
  const ShopScreen({super.key});
  @override
  ConsumerState<ShopScreen> createState() => _ShopScreenState();
}

class _ShopScreenState extends ConsumerState<ShopScreen> {
  String _tab = 'boosters';
  @override
  Widget build(BuildContext context) {
    final t = ref.watch(stringsProvider), save = ref.watch(saveProvider), stall = _Stall.of(context);
    return GameScaffold(
      background: 'assets/images/backgrounds/background_shop.webp', backdrop: _StallFront(stall), light: .25,
      child: Column(children: [
        SizedBox(
          height: stall.window,
          child: Padding(
            padding: EdgeInsets.fromLTRB(Metrics.margin, stall.overhang + 6, Metrics.margin, 0),
            child: Stack(alignment: Alignment.topCenter, children: [
              // Always in the middle, whatever the width of the coin counter.
              Padding(padding: EdgeInsets.symmetric(horizontal: MediaQuery.sizeOf(context).width < 360 ? 82 : 62), child: Transform.translate(offset: const Offset(0, -10), child: WoodenSign(t('shop'), art: 'ui/shop_sign', height: stall.sign + 4))),
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                GameIconButton('back', label: t('back'), onTap: () => context.canPop() ? context.pop() : context.go('/home')),
                const CoinDisplay(tappable: false),
              ]),
            ]),
          ),
        ),
        const SizedBox(height: _Stall.shelf + 7),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 15),
          child: Row(children: [
            for (final (i, (tab, art)) in const [('boosters', 'ui/tab_rocket'), ('coins', 'ui/popup_coins')].indexed) ...[
              if (i > 0) const SizedBox(width: 5),
              Expanded(child: _Tab(t(tab), art: art, selected: tab == _tab, onTap: () => setState(() => _tab = tab))),
            ],
          ]),
        ),
        Flexible(
          child: _Cupboard(
            child: ListView(
              key: ValueKey(_tab), shrinkWrap: true, padding: const EdgeInsets.fromLTRB(8, 12, 8, 4),
              children: _tab == 'boosters'
                  ? [
                      for (final b in ref.watch(contentProvider).boosters.values)
                        _Goods(
                          image: b.image, title: t('booster_${b.type.name}'), body: t('booster_${b.type.name}_body'), note: t('owned', {'n': save.boosters[b.type] ?? 0}),
                          action: CandyTile(
                            color: const Color(0xFF239E12), rim: const Color(0xFFD6F5C0), radius: 23, height: 46, label: '${t('booster_${b.type.name}')}, ${grouped(b.price)}',
                            onTap: save.coins < b.price ? null : () {
                              if (ref.read(saveProvider.notifier).buyBooster(b.type)) ref.read(audioProvider).play(Sfx.coin);
                            },
                            child: Padding(padding: const EdgeInsets.symmetric(horizontal: 8), child: FittedBox(fit: BoxFit.scaleDown, child: CoinAmount(b.price, style: Type.onDark.copyWith(fontSize: 20, height: 1.1, shadows: const [Shadow(color: Color(0x99103A08), offset: Offset(0, 1.5))])))),
                          ),
                        ),
                    ]
                  : [
                      _Goods(image: img('rewards/chest'), title: t('coins'), body: t('earn_coins')),
                      for (final (art, key, route) in const [('rewards/gift', 'daily_rewards', '/daily'), ('ui/dock_challenge', 'missions', '/missions'), ('rewards/medal', 'achievements', '/achievements')])
                        Padding(
                          padding: const EdgeInsets.only(bottom: 4),
                          child: Stack(alignment: Alignment.centerLeft, children: [
                            PopupButton(t(key), tone: PopupTone.royal, onTap: () => context.push(route)),
                            Positioned(left: 13, top: 6, bottom: 11, child: IgnorePointer(child: Image.asset(img(art), width: 38, excludeFromSemantics: true, filterQuality: FilterQuality.medium))),
                          ]),
                        ),
                    ],
            ),
          ),
        ),
        const SizedBox(height: 12),
      ]),
    );
  }
}

/// Sizes of the stall's upper part, shared by the art behind the screen and the content over it.
class _Stall {
  const _Stall({required this.top, required this.overhang, required this.sign, required this.goods});
  factory _Stall.of(BuildContext context) {
    final low = MediaQuery.sizeOf(context).height < 640;
    return _Stall(top: MediaQuery.paddingOf(context).top, overhang: low ? 16 : 22, sign: low ? 58 : 72, goods: low ? 54 : 80);
  }
  static const shelf = 15.0;
  final double top, overhang, sign, goods;

  /// From the safe area's top to the shelf.
  double get window => overhang + sign + goods;
}

/// Awning, open window with lamps, and the shelf with its goods.
class _StallFront extends StatelessWidget {
  const _StallFront(this.stall);
  final _Stall stall;
  @override
  Widget build(BuildContext context) {
    final dim = context.colors.backdrop, shelfTop = stall.top + stall.window, awning = stall.top + stall.overhang, k = stall.goods / 80;
    Widget pic(String name, double width, {bool flip = false}) => Transform.flip(flipX: flip, child: Image.asset(img('ui/$name'), width: width, excludeFromSemantics: true, filterQuality: FilterQuality.medium));
    return IgnorePointer(
      child: LayoutBuilder(builder: (_, c) {
        // The goods keep together in the middle of wide screens.
        final edge = math.max(0.0, (c.maxWidth - Metrics.contentWidth) / 2), inner = c.maxWidth - edge * 2;
        return Stack(children: [
          Positioned(left: 0, right: 0, top: 0, height: shelfTop + _Stall.shelf + 4, child: CustomPaint(painter: _WindowPainter(shelfTop))),
          for (final (left, drop) in const [(.21, 6.0), (.79, 28.0)]) Positioned(left: edge + inner * left - 21 * k, top: awning - 8 + drop * k, child: pic('shop_lamp', 42 * k)),
          Positioned(left: 0, right: 0, top: shelfTop - 105 * k, height: 130 * k, child: const LightRays(color: Color(0x73FFF3B0))),
          for (final flip in const [false, true]) ...[
            Positioned(left: flip ? null : edge + inner * .115, right: flip ? edge + inner * .115 : null, top: shelfTop - 57 * k, child: pic('shop_gift', 62 * k)),
            Positioned(left: flip ? null : edge - 20 * k, right: flip ? edge - 20 * k : null, top: shelfTop - 82 * k, child: pic('shop_plant', 86 * k, flip: flip)),
          ],
          Positioned(left: 0, right: 0, top: shelfTop - 77 * k, child: Center(child: pic('shop_chest', 168 * k))),
          Positioned(left: 0, right: 0, top: 0, height: awning + 6, child: const CustomPaint(painter: _AwningPainter())),
          if (dim != null) Positioned(left: 0, right: 0, top: 0, height: shelfTop + _Stall.shelf + 4, child: ColoredBox(color: dim.withValues(alpha: dim.a * .7))),
        ]);
      }),
    );
  }
}

class _WindowPainter extends CustomPainter {
  const _WindowPainter(this.shelf);
  final double shelf;
  @override
  void paint(Canvas canvas, Size size) {
    Paint shade(Rect r, List<Color> colors) => Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: colors).createShader(r);
    final sky = Rect.fromLTWH(0, 0, size.width, shelf);
    canvas.drawRect(sky, shade(sky, const [Color(0xFF0B5FE0), Color(0xFF2F93F8), Color(0xFF8AD0FF)]));
    for (final x in [0.0, size.width - 15]) {
      final post = Rect.fromLTWH(x, 0, 15, shelf);
      canvas
        ..drawRect(post, shade(post, const [Color(0xFF8A4A20), Color(0xFFC47A3C)]))
        ..drawRect(Rect.fromLTWH(x == 0 ? 13 : x, 0, 2, shelf), Paint()..color = const Color(0xFF5A2A10));
    }
    final board = Rect.fromLTWH(0, shelf - 2, size.width, _Stall.shelf);
    canvas
      ..drawRect(board.shift(const Offset(0, 6)), Paint()..color = const Color(0x4D2A1004))
      ..drawRect(board, shade(board, const [Color(0xFFF2B06A), Color(0xFFC67A38), Color(0xFF8E4E1E)]))
      ..drawRect(Rect.fromLTWH(0, board.top, size.width, 2), Paint()..color = const Color(0xB3FFE6B8));
  }

  @override
  bool shouldRepaint(_WindowPainter old) => old.shelf != shelf;
}

/// Red and white cloth with a scalloped edge, as many stripes as the width needs.
class _AwningPainter extends CustomPainter {
  const _AwningPainter();
  @override
  void paint(Canvas canvas, Size size) {
    // An odd number, so both ends are red.
    final count = (size.width / 48).round() ~/ 2 * 2 + 1, w = size.width / count, edge = size.height - w * .42 - 4;
    Path strip(int i) => Path()
      ..moveTo(i * w, 0)
      ..lineTo((i + 1) * w, 0)
      ..lineTo((i + 1) * w, edge)
      ..arcToPoint(Offset(i * w, edge), radius: Radius.elliptical(w / 2, w * .42))
      ..close();
    for (var i = 0; i < count; i++) {
      canvas.drawPath(strip(i).shift(const Offset(0, 5)), Paint()..color = const Color(0x40100A3A));
    }
    for (var i = 0; i < count; i++) {
      final red = i.isEven, r = Rect.fromLTWH(i * w, 0, w, size.height);
      canvas
        ..drawPath(strip(i), Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: red ? const [Color(0xFFC81E30), Color(0xFFF04048), Color(0xFFD42A3A)] : const [Color(0xFFE8D4DC), Color(0xFFFFFAF6), Color(0xFFF2DCDC)], stops: const [0, .7, 1]).createShader(r))
        ..drawPath(
            Path()
              ..moveTo((i + 1) * w, edge)
              ..arcToPoint(Offset(i * w, edge), radius: Radius.elliptical(w / 2, w * .42)),
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 2
              ..color = red ? const Color(0xFF9A1222) : const Color(0xFFD0A8B0));
    }
    canvas.drawRect(Rect.fromLTWH(0, edge - 5, size.width, 5), Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x00500818), Color(0x40500818)]).createShader(Rect.fromLTWH(0, edge - 5, size.width, 5)));
  }

  @override
  bool shouldRepaint(_AwningPainter old) => false;
}

class _Tab extends StatelessWidget {
  const _Tab(this.text, {required this.art, required this.selected, required this.onTap});
  final String text, art;
  final bool selected;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Semantics(
        selected: selected,
        child: Stack(clipBehavior: Clip.none, alignment: Alignment.bottomCenter, children: [
          if (selected) Positioned(bottom: -3, child: Transform.rotate(angle: math.pi / 4, child: Container(width: 20, height: 20, color: const Color(0xFFFFD94D)))),
          CandyTile(
            color: selected ? const Color(0xFFF98A08) : const Color(0xFF7A35E0), rim: selected ? const Color(0xFFFFE468) : const Color(0xFFC9A0FF), radius: 19, height: 50, label: text, onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 9),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Image.asset(img(art), width: 38, height: 36, excludeFromSemantics: true, filterQuality: FilterQuality.medium),
                  const SizedBox(width: 7),
                  Text(text, style: Type.display.copyWith(fontSize: 21, height: 1.15, shadows: [Shadow(color: selected ? const Color(0xFF8A3A00) : const Color(0xFF35107A), offset: const Offset(0, 2))])),
                ]),
              ),
            ),
          ),
        ]),
      );
}

/// Recess in the wall that holds the goods.
class _Cupboard extends StatelessWidget {
  const _Cupboard({required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.fromLTRB(6, 4, 6, 0), padding: const EdgeInsets.all(5),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22), gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFE09A54), Color(0xFFB26A30)]),
          boxShadow: const [BoxShadow(color: Color(0x662A1004), offset: Offset(0, 5), blurRadius: 7)],
        ),
        child: Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(borderRadius: BorderRadius.circular(18), gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF5E2E12), Color(0xFF85461E)], stops: [0, .12])),
          child: child,
        ),
      );
}

/// One article: picture on a lilac tile, words, and what can be done with it.
class _Goods extends StatelessWidget {
  const _Goods({required this.image, required this.title, required this.body, this.note, this.action});
  final String image, title, body;
  final String? note;
  final Widget? action;
  @override
  Widget build(BuildContext context) {
    final dark = context.colors.backdrop != null;
    return Container(
      margin: const EdgeInsets.only(bottom: 10), padding: const EdgeInsets.all(9),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20), border: Border.all(color: dark ? context.colors.outline : const Color(0xE6FFFFFF), width: 2),
        gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: dark ? [context.colors.surface, context.colors.surface] : const [Color(0xFFFFF8EA), Color(0xFFFFE9D0)]),
        boxShadow: const [BoxShadow(color: Color(0xFFC99A78), offset: Offset(0, 3)), BoxShadow(color: Color(0x592A1004), offset: Offset(0, 7), blurRadius: 7)],
      ),
      child: Row(children: [
        Container(
          width: 66, height: 66, padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16), border: Border.all(color: const Color(0xCCFFFFFF), width: 2),
            gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFFDCC8FF), Color(0xFFAE86F2)]),
          ),
          child: Image.asset(image, excludeFromSemantics: true, filterQuality: FilterQuality.medium),
        ),
        const SizedBox(width: 11),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title, style: context.strongStyle.copyWith(fontSize: 18, height: 1.15, fontVariations: const [FontVariation('wght', 800)])),
          Text(body, style: context.labelStyle.copyWith(height: 1.15, color: context.colors.text)),
          if (note != null)
            Container(
              margin: const EdgeInsets.only(top: 4), padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 1.5),
              decoration: BoxDecoration(color: dark ? context.colors.inset : const Color(0xFFD9BEFA), borderRadius: BorderRadius.circular(11)),
              child: FittedBox(fit: BoxFit.scaleDown, child: Text(note!, maxLines: 1, style: context.labelStyle.copyWith(height: 1.2, color: context.colors.text, fontVariations: const [FontVariation('wght', 700)]))),
            ),
        ])),
        if (action != null) ...[const SizedBox(width: 8), SizedBox(width: 98, child: action)],
      ]),
    );
  }
}
