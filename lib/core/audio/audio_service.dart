import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import '../../data/models/game_save.dart';

enum Sfx {
  launch('launch'), bounce('bounce'), attach('attach'), pop('pop'), multiPop('multi_pop'), fall('fall'), bomb('bomb'), fireball('fireball'),
  boosterSelect('booster_select'), chargeReady('charge_ready'), levelComplete('level_complete'), levelFailed('level_failed'), star('star'),
  coin('coin'), button('button'), dailyReward('daily_reward'), wrong('wrong'), shatter('shatter'), unlock('unlock'), danger('danger');

  const Sfx(this.file);
  final String file;
}

enum Music {
  menu('theme_main'), campaign('music_campaign'), classic('ambience_classic'), arcade('music_arcade'), colorRush('music_color_rush');

  const Music(this.file);
  final String file;
}

enum Haptic { light, medium, heavy }

/// Sound, music and vibration. Failures are logged and never reach gameplay.
class AudioService {
  AudioService({this.enabled = true});

  /// False in tests, where there is no audio plugin.
  final bool enabled;
  GameSettings _settings = const GameSettings();
  AudioPlayer? _music;
  Music? _track;

  /// Track the player really holds; differs from [_track] when a change arrived in the background.
  Music? _loaded;
  bool _inBackground = false;
  final Map<Sfx, Future<AudioPool>> _pools = {};

  /// Plays alongside the player's own music. iOS `ambient` also obeys the silent switch; Android uses the media volume.
  static AudioContext context() => AudioContext(
        iOS: AudioContextIOS(category: AVAudioSessionCategory.ambient),
        android: const AudioContextAndroid(contentType: AndroidContentType.music, usageType: AndroidUsageType.game, audioFocus: AndroidAudioFocus.none),
      );

  /// Most recent failure, checked by the on-device test.
  Object? lastError;

  Future<void> init() => _guard(() async {
        await AudioPlayer.global.setAudioContext(context());
        // No position updates: they would cost a platform call on every frame and nothing reads them.
        _music = AudioPlayer(playerId: 'music')..positionUpdater = null;
        await _music!.setReleaseMode(ReleaseMode.loop);
      });

  void apply(GameSettings s) {
    final was = _settings;
    _settings = s;
    if (was.music != s.music) {
      _restart();
    } else if (was.musicVolume != s.musicVolume) {
      _guard(() async => _music?.setVolume(s.musicVolume));
    }
  }

  void playMusic(Music track) {
    if (_track == track) return;
    _track = track;
    _restart();
  }

  void _restart() => _guard(() async {
        final player = _music, track = _track;
        if (player == null || track == null) return;
        await player.stop();
        _loaded = null;
        if (_settings.music && !_inBackground && track == _track) {
          await player.play(AssetSource('audio/music/${track.file}.m4a'), volume: _settings.musicVolume);
          _loaded = track;
        }
      });

  void setBackground(bool value) {
    if (_inBackground == value) return;
    _inBackground = value;
    _guard(() async {
      if (value) {
        await _music?.pause();
      } else if (_settings.music) {
        _loaded == _track ? await _music?.resume() : _restart();
      }
    });
  }

  void play(Sfx s) {
    if (!_settings.sfx || _inBackground) return;
    _guard(() async {
      final pool = await (_pools[s] ??= AudioPool.createFromAsset(path: 'audio/sfx/${s.file}.wav', maxPlayers: 3));
      await pool.start(volume: _settings.sfxVolume);
    });
  }

  void haptic(Haptic h) {
    if (!enabled || !_settings.vibration) return;
    switch (h) {
      case Haptic.light: HapticFeedback.lightImpact();
      case Haptic.medium: HapticFeedback.mediumImpact();
      case Haptic.heavy: HapticFeedback.heavyImpact();
    }
  }

  Future<void> dispose() => _guard(() async {
        await _music?.dispose();
        _music = null;
        for (final pool in _pools.values.toList()) {
          await (await pool).dispose();
        }
        _pools.clear();
      });

  Future<void> _guard(Future<void> Function() action) async {
    if (!enabled) return;
    try {
      await action();
    } catch (e) {
      lastError = e;
      if (kDebugMode) debugPrint('Audio: $e');
    }
  }
}
