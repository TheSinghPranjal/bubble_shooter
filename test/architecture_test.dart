import 'dart:io';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final files = Directory('lib').listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart')).toList();
  test('the engine is pure Dart', () {
    for (final f in files.where((f) => f.path.contains('/game_engine/'))) {
      for (final line in f.readAsLinesSync().where((l) => l.startsWith('import'))) {
        final ok = line.contains("'dart:math'") || (line.contains("'../") || !line.contains(':')) && !line.contains('../../');
        expect(ok, isTrue, reason: '${f.path}: $line');
      }
    }
  });
  test('every string key used in code exists', () {
    final en = File('assets/data/l10n/en.json').readAsStringSync();
    final use = RegExp(r"(?:\bt|word|stringsProvider\))\('([a-z_0-9]+)'");
    for (final f in files) {
      for (final m in use.allMatches(f.readAsStringSync())) {
        expect(en, contains('"${m[1]}"'), reason: f.path);
      }
    }
  });
  test('every asset path written in code exists', () {
    for (final f in files) {
      for (final m in RegExp(r"'(assets/images/[a-z_/0-9]+\.\w+)'").allMatches(f.readAsStringSync())) {
        expect(File(m[1]!).existsSync(), isTrue, reason: m[1]);
      }
      for (final m in RegExp(r"img\('([a-z_/0-9]+)'\)").allMatches(f.readAsStringSync())) {
        expect(File('assets/images/${m[1]}.png').existsSync(), isTrue, reason: m[1]);
      }
      for (final m in RegExp(r"(?:GameIcon|GameIconButton|SettingSwitch)\('(\w+)'|icon: '(\w+)'").allMatches(f.readAsStringSync())) {
        expect(File('assets/images/ui/icon_${m[1] ?? m[2]}.png').existsSync(), isTrue, reason: '${f.path} ${m[0]}');
      }
    }
  });
}
