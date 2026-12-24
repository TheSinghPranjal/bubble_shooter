import 'package:flutter/widgets.dart';
import '../../game_engine/models/bubble.dart';

abstract final class Palette {
  static const ink = Color(0xFF2B1B5A), cream = Color(0xFFFFF7E8), white = Color(0xFFFFFFFF), sand = Color(0xFFF1E2C6), muted = Color(0xFF75689C);
  static const tangerine = Color(0xFFFF8A1F), teal = Color(0xFF12A896), pink = Color(0xFFF23D85), gold = Color(0xFFFFC93C), violet = Color(0xFF6A45D8), grey = Color(0xFF9A93B5);
  static const scrim = Color(0xB31A0F40);

  static const _bubbles = [
    Color(0xFFFF4D5E), Color(0xFF2F8CFF), Color(0xFF2FC46A), Color(0xFFFFC21F), Color(0xFF9A55F2), Color(0xFF25D3E6), Color(0xFFFF8A2B), Color(0xFFFF7EC2),
  ];
  static Color bubble(BubbleColor c) => _bubbles[c.index];
  static Color darker(Color c, [double k = .28]) => Color.lerp(c, const Color(0xFF14083A), k)!;
}

abstract final class Metrics {
  static const margin = 16.0, topBar = 56.0, iconButton = 48.0, button = 56.0, radius = 22.0, dialogWidth = 420.0, contentWidth = 560.0;
  static const page = Duration(milliseconds: 250), dialog = Duration(milliseconds: 220);
}

abstract final class Type {
  static TextStyle _s(double size, double w, Color c, [double h = 1.15]) =>
      TextStyle(fontFamily: 'Baloo2', fontSize: size, height: h, color: c, fontVariations: [FontVariation('wght', w)], fontWeight: w >= 700 ? FontWeight.w700 : FontWeight.w500, decoration: TextDecoration.none);
  static final display = _s(36, 800, Palette.white, 1.0).copyWith(shadows: const [Shadow(color: Palette.ink, offset: Offset(0, 3)), Shadow(color: Color(0x662B1B5A), blurRadius: 8, offset: Offset(0, 4))]);
  static final title = _s(24, 800, Palette.ink);
  static final body = _s(16, 500, Palette.ink, 1.25);
  static final strong = _s(16, 700, Palette.ink);
  static final label = _s(13, 600, Palette.muted);
  static final onDark = _s(16, 700, Palette.white);
}

/// Colours of panels and the text on them. Light keeps the original palette; artwork, buttons and bubbles are the same in both.
class GameColors {
  const GameColors._({
    required this.surface, required this.inset, required this.outline, required this.text, required this.muted, required this.accent,
    required this.coin, required this.best, required this.highlight, required this.done, required this.locked, this.backdrop,
  });
  static const light = GameColors._(
    surface: Palette.cream, inset: Palette.sand, outline: Palette.ink, text: Palette.ink, muted: Palette.muted, accent: Palette.violet,
    coin: Color(0xFF9A5B00), best: Palette.pink, highlight: Color(0xFFFFF0B8), done: Color(0xFFD9F2E4), locked: Color(0xCC9A93B5),
  );
  static const dark = GameColors._(
    surface: Color(0xFF261C47), inset: Color(0xFF372A63), outline: Color(0xFF66559F), text: Color(0xFFF5F0FF), muted: Color(0xFFBDB2DE), accent: Color(0xFFBBA3FF),
    coin: Palette.gold, best: Color(0xFFFF86B6), highlight: Color(0xFF54431C), done: Color(0xFF1D4A42), locked: Color(0xD93E3560), backdrop: Color(0x990B0620),
  );

  final Color surface, inset, outline, text, muted, accent, coin, best, highlight, done, locked;

  /// Laid over background art; null leaves it untouched.
  final Color? backdrop;

  /// A world's accent colour, made readable on [surface].
  Color onSurface(Color accent) => backdrop == null ? Palette.darker(accent) : Color.lerp(accent, Palette.white, .45)!;
}

/// Sits above the navigator, so screens, dialogs and overlays all switch together.
class GameTheme extends InheritedWidget {
  const GameTheme({super.key, required this.colors, required super.child});
  final GameColors colors;
  @override
  bool updateShouldNotify(GameTheme old) => old.colors != colors;
}

extension GameThemeContext on BuildContext {
  GameColors get colors => dependOnInheritedWidgetOfExactType<GameTheme>()?.colors ?? GameColors.light;

  /// Text styles for use on panels.
  TextStyle get titleStyle => Type.title.copyWith(color: colors.text);
  TextStyle get bodyStyle => Type.body.copyWith(color: colors.text);
  TextStyle get strongStyle => Type.strong.copyWith(color: colors.text);
  TextStyle get labelStyle => Type.label.copyWith(color: colors.muted);
}
