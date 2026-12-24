import 'package:bubble_shooter/app/app.dart';
import 'package:bubble_shooter/application/providers.dart';
import 'package:bubble_shooter/data/repositories/hive_save_store.dart';
import 'package:bubble_shooter/data/repositories/save_repository.dart';
import 'package:bubble_shooter/features/gameplay/board_view.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import '../test/app/playthrough.dart';

/// Real app, real plugins, real storage. Uses its own save keys so it never touches a player's progress.
class _TestStore implements SaveStore {
  _TestStore(this._inner, this._run);
  final SaveStore _inner;
  final String _run;
  @override
  String? read(String key) => _inner.read('test_${_run}_$key');
  @override
  Future<void> write(String key, String value) => _inner.write('test_${_run}_$key', value);
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('install, onboard, win level 1, continue to level 2, relaunch with progress', (tester) async {
    final run = '${DateTime.now().millisecondsSinceEpoch}';
    Future<ProviderContainer> launch() async {
      final c = ProviderContainer(overrides: [saveStoreProvider.overrideWithValue(() async => _TestStore(await HiveSaveStore.open(), run))]);
      await tester.pumpWidget(UncontrolledProviderScope(container: c, child: const BubblePopApp()));
      for (var i = 0; i < 100 && !c.read(bootProvider).hasValue; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      await settle(tester);
      return c;
    }

    final c = await launch();
    await tester.tap(find.text('Skip'));
    await settle(tester);
    await playCampaignLoop(tester, c);
    expect(find.byType(BoardView), findsOneWidget);
    expect(c.read(audioProvider).lastError, isNull);
    await tester.pumpWidget(const SizedBox());
    c.dispose();
    // Players close asynchronously; the next launch reuses the same player id.
    await tester.pump(const Duration(seconds: 1));

    final again = await launch();
    expect(again.read(saveProvider).levels['world_01_level_001']!.stars, 3);
    expect(find.textContaining('· 2'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    again.dispose();
    await tester.pump(const Duration(seconds: 1));
  });
}
