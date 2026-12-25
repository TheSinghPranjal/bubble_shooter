import 'package:bubble_shooter/application/shooter_notifier.dart';
import 'package:bubble_shooter/data/models/content.dart';
import 'package:bubble_shooter/data/models/game_save.dart';
import 'package:bubble_shooter/features/campaign/level_preview.dart';
import 'package:bubble_shooter/features/gameplay/pause_dialog.dart';
import 'package:bubble_shooter/features/gameplay/result_dialogs.dart';
import 'package:bubble_shooter/features/progression/daily_screen.dart';
import 'package:bubble_shooter/application/providers.dart';
import 'package:bubble_shooter/game_engine/boosters/booster.dart';
import 'package:bubble_shooter/game_engine/modes/shooter_engine.dart';
import 'package:bubble_shooter/game_engine/modes/shooter_state.dart';
import 'package:bubble_shooter/shared/widgets/components.dart';
import 'package:bubble_shooter/shared/widgets/popup.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'screen_support.dart';

/// Opens every popup on a home screen and fails on any layout error.
void main() {
  setUpAll(loadFonts);
  for (final (name, size, locale, theme) in [
    ('small_en', const Size(320, 568), 'en', AppThemeMode.light),
    ('small_hi', const Size(320, 568), 'hi', AppThemeMode.light),
    ('phone_dark', const Size(393, 852), 'en', AppThemeMode.dark),
    ('tablet_en', const Size(820, 1180), 'en', AppThemeMode.light),
  ]) {
    testWidgets('every popup lays out: $name', (tester) async {
      final c = await launch(tester, size, richSave(locale, theme));
      final sub = c.listen(shooterProvider, (_, _) {});
      final level = c.read(contentProvider).level('world_02_level_007')!;
      c.read(shooterProvider.notifier).start(PlayRequest.level(level.id));
      final played = ShooterEngine.startLevel(level).copyWith(score: 12160), arcade = ShooterEngine.startArcade(1).copyWith(score: 123450, stage: 12, status: SessionStatus.overflowed);
      const best = RunResult(score: 12160, best: 12160, isNewBest: true, coins: 52, stars: 2), usual = RunResult(score: 12160, best: 999999, isNewBest: false, coins: 0, stars: 1);
      final popups = <String, Widget>{
        'victory': VictoryDialog(played.copyWith(status: SessionStatus.won), best), 'victory_usual': VictoryDialog(played.copyWith(status: SessionStatus.won), usual),
        'failed': FailedDialog(played.copyWith(shotsLeft: 0, status: SessionStatus.outOfShots)), 'overflow': FailedDialog(played.copyWith(status: SessionStatus.overflowed)),
        'arcade': ArcadeResultDialog(arcade, best), 'world': const WorldCompleteDialog(3), 'pause': const PauseDialog(), 'preview': LevelPreviewDialog(level), 'challenge': LevelPreviewDialog(c.read(contentProvider).dailyLevel(c.read(saveProvider.notifier).today)),
        'reward': const RewardPopup(DailyReward(coins: 250, booster: BoosterType.fireball, count: 1)),
      };
      for (final MapEntry(key: id, value: popup) in popups.entries) {
        final home = tester.element(find.byType(GameScaffold).first);
        showGameDialog<void>(home, builder: (_) => popup);
        await settle(tester);
        await tester.pump(const Duration(milliseconds: 1500));
        expect(tester.takeException(), isNull, reason: '$name $id');
        if (popup is LevelPreviewDialog) expect(tester.getRect(find.byType(PopupButton)).bottom, lessThanOrEqualTo(size.height), reason: '$name $id: Play is in view');
        await shot(tester, 'popup_${name}_$id');
        Navigator.of(tester.element(find.byWidget(popup))).pop();
        await settle(tester);
      }
      sub.close();
      await tester.pumpWidget(const SizedBox());
    });
  }
}
