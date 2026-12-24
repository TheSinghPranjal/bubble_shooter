import 'dart:io';
import 'package:bubble_shooter/application/providers.dart';
import 'package:bubble_shooter/core/audio/audio_service.dart';
import 'package:bubble_shooter/data/repositories/content_repository.dart';
import 'package:bubble_shooter/data/repositories/save_repository.dart';
import 'package:bubble_shooter/shared/painters/game_images.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class TestClock {
  DateTime now = DateTime(2026, 12, 23, 10);
}

ProviderContainer containerWith(MemorySaveStore store, TestClock clock) => ProviderContainer(overrides: [
      saveStoreProvider.overrideWithValue(() async => store),
      clockProvider.overrideWithValue(() => clock.now),
      audioProvider.overrideWithValue(AudioService(enabled: false)),
      bootProvider.overrideWith((ref) async =>
          Boot(await ContentRepository((p) => File('assets/data/$p').readAsString()).load(['en', 'hi']), SaveRepository(store), GameImages(const {}))),
    ]);
