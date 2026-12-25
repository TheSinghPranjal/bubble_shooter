import 'dart:convert';
import 'dart:io';
import 'package:bubble_shooter/core/audio/audio_service.dart';
import 'package:bubble_shooter/data/models/content.dart';
import 'package:bubble_shooter/data/repositories/content_repository.dart';
import 'package:bubble_shooter/game_engine/levels/level_validator.dart';
import 'package:bubble_shooter/game_engine/models/level.dart';
import 'package:bubble_shooter/game_engine/modes/shooter_engine.dart';
import 'package:bubble_shooter/game_engine/modes/shooter_state.dart';
import 'package:bubble_shooter/game_engine/scoring/scoring.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late GameContent content;
  late List<LevelDefinition> all;
  setUpAll(() async {
    content = await ContentRepository((p) => File('assets/data/$p').readAsString()).load(['en', 'hi']);
    all = [for (final w in content.worlds) ...w.levels, ...content.daily];
  });

  test('100 worlds of 50 levels, in order, plus 31 daily boards', () {
    expect(content.worlds.length, 100);
    for (final (i, w) in content.worlds.indexed) {
      expect(w.id, i + 1);
      expect([for (final l in w.levels) l.levelNumber], [for (var n = 1; n <= 50; n++) n]);
      expect(w.levels.every((l) => l.worldId == w.id), isTrue);
      expect(File(w.background).existsSync() && File(w.medallion).existsSync() && File(w.island).existsSync(), isTrue);
    }
    expect(content.daily.length, 31);
    expect({for (final l in all) l.id}.length, 5031);
  });
  test('every world has its own name and its own look, and never the look of its neighbour', () {
    for (final s in content.strings.values) {
      expect({for (final w in content.worlds) s['world_${w.key}']}.length, 100);
    }
    expect({for (final w in content.worlds) '${w.art} ${w.recolor}'}.length, 100);
    for (final (i, w) in content.worlds.indexed) {
      if (i > 0) expect(w.art, isNot(content.worlds[i - 1].art), reason: w.key);
      if (w.recolor case final m?) {
        expect(m.length, 9);
        for (var r = 0; r < 3; r++) {
          expect(m[r * 3] + m[r * 3 + 1] + m[r * 3 + 2], inInclusiveRange(w.key == 'firefly_garden' ? .5 : .995, 1.005), reason: '${w.key} keeps white white');
        }
      }
    }
  });
  test('levels are found by id without a table', () {
    for (final l in all) {
      expect(identical(content.level(l.id), l), isTrue, reason: l.id);
      if (l.worldId > 0) expect(content.worlds[l.worldId - 1].levelId(l.levelNumber), l.id);
    }
    for (final id in ['', 'world_00_level_001', 'world_101_level_001', 'world_01_level_051', 'daily_99']) {
      expect(content.level(id), isNull, reason: id);
    }
  });
  test('no two levels share a board', () => expect({for (final l in all) l.board.toRows().join('|')}.length, all.length));
  test('every level passes structural validation', () => expect([for (final l in all) ...LevelValidator.validate(l)], isEmpty));
  test('the solver witness wins every level within its shots, with three stars', () {
    final witness = <String, List<double>>{
      for (final f in Directory('tool/solutions').listSync().whereType<File>())
        for (final e in (jsonDecode(f.readAsStringSync()) as Map).entries) e.key as String: [for (final a in e.value as List) (a as num).toDouble()],
    };
    for (final l in all) {
      var s = ShooterEngine.startLevel(l);
      for (final a in witness[l.id]!) {
        s = ShooterEngine.shoot(s, a)!.after;
      }
      expect(s.status, SessionStatus.won, reason: l.id);
      expect(s.shotsLeft, greaterThanOrEqualTo(4), reason: l.id);
      expect(StarCalculator.stars(completed: true, score: s.score, shotsLeft: s.shotsLeft!, targets: l.starTargets), 3, reason: l.id);
    }
  });
  test('levels survive a JSON round trip', () {
    final l = all[250];
    expect(jsonEncode(LevelDefinition.fromJson(jsonDecode(jsonEncode(l.toJson())) as Map<String, dynamic>).toJson()), jsonEncode(l.toJson()));
  });
  test('next level crosses worlds and stops at the end', () {
    expect(content.next(content.worlds[0].levels.last)!.id, 'world_02_level_001');
    expect(content.next(content.worlds.last.levels.last), isNull);
    expect(content.next(content.daily.first), isNull);
  });
  test('both languages have the same keys and placeholders, and content names exist', () {
    final en = content.strings['en']!, hi = content.strings['hi']!;
    expect(hi.keys.toSet(), en.keys.toSet());
    final slot = RegExp(r'\{\w+\}');
    for (final k in en.keys) {
      expect({for (final m in slot.allMatches(hi[k]!)) m[0]}, {for (final m in slot.allMatches(en[k]!)) m[0]}, reason: k);
    }
    for (final k in [
      for (final w in content.worlds) 'world_${w.key}', for (final g in [...content.achievements, ...content.missions]) 'goal_${g.metric}',
      for (final o in ObjectiveType.values) 'obj_${o.id}',
      for (final b in content.boosters.keys) ...['booster_${b.name}', 'booster_${b.name}_body'],
    ]) {
      expect(en, contains(k));
    }
  });
  test('the audio session is valid on both platforms', () => expect(AudioService.context, returnsNormally));
  test('every sound and track is a real file', () {
    for (final s in Sfx.values) {
      expect(File('assets/audio/sfx/${s.file}.wav').lengthSync(), greaterThan(1000));
    }
    for (final m in Music.values) {
      expect(File('assets/audio/music/${m.file}.m4a').lengthSync(), greaterThan(100000));
    }
  });
}
