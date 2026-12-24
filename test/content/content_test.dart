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

  test('16 worlds of 50 levels, in order, plus 31 daily boards', () {
    expect(content.worlds.length, 16);
    for (final (i, w) in content.worlds.indexed) {
      expect(w.id, i + 1);
      expect([for (final l in w.levels) l.levelNumber], [for (var n = 1; n <= 50; n++) n]);
      expect(w.levels.every((l) => l.worldId == w.id), isTrue);
      expect(File(w.background).existsSync() && File(w.medallion).existsSync(), isTrue);
    }
    expect(content.daily.length, 31);
    expect({for (final l in all) l.id}.length, 831);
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
      for (final e in content.events) ...['event_${e.id}', 'goal_${e.metric}'], for (final o in ObjectiveType.values) 'obj_${o.id}',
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
