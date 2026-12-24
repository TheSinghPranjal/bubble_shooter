import 'dart:math' as math;
import 'package:bubble_shooter/data/models/game_save.dart';
import 'package:bubble_shooter/shared/theme/theme.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

double _contrast(Color a, Color b) {
  final l = [a.computeLuminance(), b.computeLuminance()]..sort();
  return (l[1] + .05) / (l[0] + .05);
}

void main() {
  test('light keeps the original palette', () {
    const l = GameColors.light;
    expect([l.surface, l.inset, l.outline, l.text, l.muted, l.accent, l.best, l.backdrop], [Palette.cream, Palette.sand, Palette.ink, Palette.ink, Palette.muted, Palette.violet, Palette.pink, null]);
  });
  test('dark text is readable on every dark surface (WCAG AA)', () {
    const d = GameColors.dark;
    for (final surface in [d.surface, d.inset, d.highlight, d.done]) {
      for (final text in [d.text, d.muted]) {
        expect(_contrast(text, surface), greaterThan(4.5), reason: '$text on $surface');
      }
    }
    expect([for (final c in [d.accent, d.coin, d.best]) _contrast(c, d.surface)].reduce(math.min), greaterThan(4.5));
  });
  test('saves from before themes follow the system; unknown values are harmless', () {
    final json = const GameSettings().toJson()..remove('theme');
    expect(GameSettings.fromJson(json).theme, AppThemeMode.system);
    expect(GameSettings.fromJson({...json, 'theme': 'sepia'}).theme, AppThemeMode.system);
    expect(GameSettings.fromJson(const GameSettings(theme: AppThemeMode.dark).toJson()).theme, AppThemeMode.dark);
  });
}
