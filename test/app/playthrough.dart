import 'dart:convert';
import 'dart:math' as math;
import 'package:bubble_shooter/application/providers.dart';
import 'package:bubble_shooter/application/shooter_notifier.dart';
import 'package:bubble_shooter/features/gameplay/board_view.dart';
import 'package:bubble_shooter/features/gameplay/result_dialogs.dart';
import 'package:bubble_shooter/game_engine/levels/level_solver.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// Shared by the widget tests and the on-device integration test.
Future<void> settle(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 80));
  }
}

/// Drags to an aim angle on the real board and releases.
Future<void> fire(WidgetTester tester, double angle) async {
  final box = tester.getRect(find.byType(BoardView)), v = BoardViewport(box.size);
  Offset at(double d) => box.topLeft + v.offset + Offset(11 + math.sin(angle) * d, 29.4 - math.cos(angle) * d) * v.scale;
  final reach = math.min(20.0, 10.5 / math.max(.01, math.sin(angle).abs()));
  final g = await tester.startGesture(at(3));
  await g.moveTo(at(reach));
  await tester.pump(const Duration(milliseconds: 30));
  await g.up();
  for (var i = 0; i < 150; i++) {
    await tester.pump(const Duration(milliseconds: 16));
  }
}

/// Home -> preview -> plays level 1 to victory with gestures -> next level.
Future<void> playCampaignLoop(WidgetTester tester, ProviderContainer c, {Future<void> Function(String name)? shot}) async {
  final level = c.read(contentProvider).worlds.first.levels.first;
  await tester.tap(find.textContaining('· 1'));
  await settle(tester);
  await shot?.call('flow_5_preview');
  await tester.tap(find.text('Play'));
  await settle(tester);
  final sub = c.listen(shooterProvider, (_, _) {});
  for (final (i, angle) in LevelSolver.solve(level)!.angles.indexed) {
    await fire(tester, angle);
    if (c.read(shooterProvider)?.stats case final s?) expect(s.shots, i + 1, reason: 'shot ${i + 1} was not fired');
  }
  for (var i = 0; i < 40 && find.byType(VictoryDialog).evaluate().isEmpty; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  expect(find.byType(VictoryDialog), findsOneWidget);
  await tester.pump(const Duration(milliseconds: 1400));
  await shot?.call('flow_6_victory');
  final save = c.read(saveProvider);
  expect(save.levels[level.id]!.stars, 3);
  expect(save.coins, greaterThan(200));
  expect(save.session, isNull, reason: jsonEncode(save.session));
  await tester.tap(find.text('Next level'));
  await settle(tester);
  expect(c.read(shooterProvider)!.levelId, 'world_01_level_002');
  sub.close();
}
