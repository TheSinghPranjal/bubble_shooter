import 'package:bubble_shooter/game_engine/color_rush/color_rush_engine.dart';
import 'package:bubble_shooter/game_engine/models/bubble.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  FallingItem put(ColorRushEngine e, BubbleColor? c, {double x = 11, double y = 10}) {
    final i = FallingItem(1000 + e.items.length, x, y, c);
    e.items.add(i);
    return i;
  }
  BubbleColor other(ColorRushEngine e) => e.palette.firstWhere((c) => c != e.target);

  test('spawns over time and moves items down', () {
    final e = ColorRushEngine(1);
    for (var i = 0; i < 120; i++) {
      e.tick(1 / 60);
    }
    expect(e.items.length, greaterThan(1));
    final first = e.items.first, y = first.y;
    e.tick(.1);
    expect(first.y, greaterThan(y));
  });
  test('correct taps score and build a multiplier', () {
    final e = ColorRushEngine(1);
    for (var i = 0; i < 11; i++) {
      put(e, e.target);
      expect(e.tap(11.5, 10.5).first.type, RushEventType.correct);
    }
    expect(e.combo, 11);
    expect(e.score, 9 * 10 + 2 * 20);
  });
  test('wrong colour and spikes cost a life and the combo', () {
    final e = ColorRushEngine(1);
    put(e, e.target);
    e.tap(11, 10);
    put(e, other(e));
    expect(e.tap(11, 10).first.type, RushEventType.wrong);
    put(e, null);
    expect(e.tap(11, 10).first.type, RushEventType.hazard);
    expect([e.combo, e.lives, e.wrong, e.hazardsHit], [0, 3, 1, 1]);
  });
  test('tapping empty space is free', () {
    final e = ColorRushEngine(1);
    expect(e.tap(3, 3), isEmpty);
    expect(e.lives, 5);
  });
  test('only a matching bubble hurts at the danger line; others pass', () {
    final e = ColorRushEngine(1);
    put(e, other(e), y: 29.99);
    put(e, null, y: 29.99, x: 3);
    e.tick(.01);
    expect(e.lives, 5);
    put(e, e.target, y: 29.99);
    expect(e.tick(.01).first.type, RushEventType.missed);
    expect([e.lives, e.missed], [4, 1]);
  });
  test('the target changes after enough hits, with a grace period', () {
    final e = ColorRushEngine(1);
    final before = e.target;
    for (var i = 0; i < 6; i++) {
      put(e, e.target);
      e.tap(11, 10);
    }
    expect(e.target, isNot(before));
    put(e, e.target, y: 29.99);
    e.tick(.01);
    expect(e.lives, 5);
  });
  test('speed rises and the game ends at zero lives', () {
    final e = ColorRushEngine(1);
    final v = e.speed;
    e.elapsed = 60;
    expect(e.speed, greaterThan(v));
    for (var i = 0; i < 5; i++) {
      put(e, null);
      e.tap(11, 10);
    }
    expect(e.isOver, isTrue);
    expect(e.tick(1), isEmpty);
    expect(e.tap(11, 10), isEmpty);
  });
}
