import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/audio/audio_service.dart';
import '../core/config/app_config.dart';
import '../core/monetization/monetization_service.dart';
import '../data/models/content.dart';
import '../data/models/game_save.dart';
import '../data/repositories/content_repository.dart';
import '../data/repositories/hive_save_store.dart';
import '../data/repositories/save_repository.dart';
import '../shared/painters/game_images.dart';
import 'save_notifier.dart';

export 'save_notifier.dart';

/// Everything that must exist before the first real screen.
class Boot {
  const Boot(this.content, this.repository, this.images);
  final GameContent content;
  final SaveRepository repository;
  final GameImages images;
}

final saveStoreProvider = Provider<Future<SaveStore> Function()>((_) => HiveSaveStore.open);
final clockProvider = Provider<DateTime Function()>((_) => DateTime.now);
final monetizationProvider = Provider<MonetizationService>((_) => const NoMonetization());
final audioProvider = Provider<AudioService>((ref) {
  final audio = AudioService();
  ref.onDispose(audio.dispose);
  return audio;
});

final bootProvider = FutureProvider<Boot>((ref) async {
  final content = ContentRepository((p) => rootBundle.loadString('assets/data/$p')).load(AppConfig.locales.keys);
  final images = GameImages.load();
  final store = await ref.read(saveStoreProvider)();
  await ref.read(audioProvider).init();
  return Boot(await content, SaveRepository(store), await images);
}, retry: (_, _) => null);

final contentProvider = Provider<GameContent>((ref) => ref.watch(bootProvider).requireValue.content);
final imagesProvider = Provider<GameImages>((ref) => ref.watch(bootProvider).requireValue.images);
final saveProvider = NotifierProvider<SaveNotifier, GameSave>(SaveNotifier.new);

final settingsProvider = Provider<GameSettings>((ref) => ref.watch(saveProvider.select((s) => s.settings)));
final coinsProvider = Provider<int>((ref) => ref.watch(saveProvider.select((s) => s.coins)));
final inventoryProvider = Provider((ref) => ref.watch(saveProvider.select((s) => s.boosters)));

typedef Translate = String Function(String key, [Map<String, Object> args]);

final stringsProvider = Provider<Translate>((ref) {
  final all = ref.watch(contentProvider).strings;
  final table = all[ref.watch(settingsProvider.select((s) => s.locale))] ?? all['en']!;
  return (key, [args = const {}]) {
    var text = table[key] ?? all['en']![key] ?? key;
    args.forEach((k, v) => text = text.replaceAll('{$k}', '$v'));
    return text;
  };
});
