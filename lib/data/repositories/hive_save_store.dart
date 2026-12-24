import 'package:hive_ce/hive.dart';
import 'package:path_provider/path_provider.dart';
import 'save_repository.dart';

class HiveSaveStore implements SaveStore {
  HiveSaveStore._(this._box);
  final Box<String> _box;

  static Future<HiveSaveStore> open() async {
    Hive.init((await getApplicationSupportDirectory()).path);
    return HiveSaveStore._(await Hive.openBox<String>('bubble_pop_quest'));
  }

  @override
  String? read(String key) => _box.get(key);
  @override
  Future<void> write(String key, String value) => _box.put(key, value);
}
