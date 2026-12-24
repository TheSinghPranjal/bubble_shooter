import '../../game_engine/boosters/booster.dart';

enum AimStyle { dotted, laser, line }

enum AppThemeMode { system, light, dark }

class GameSettings {
  const GameSettings({
    this.music = true, this.sfx = true, this.musicVolume = .6, this.sfxVolume = .9, this.vibration = true, this.aimGuide = true,
    this.aimStyle = AimStyle.dotted, this.colorblind = false, this.reducedMotion = false, this.locale = 'en',
    this.theme = AppThemeMode.system,
  });
  final bool music, sfx, vibration, aimGuide, colorblind, reducedMotion;
  final double musicVolume, sfxVolume;
  final AimStyle aimStyle;
  final String locale;
  final AppThemeMode theme;

  GameSettings copyWith({bool? music, bool? sfx, double? musicVolume, double? sfxVolume, bool? vibration, bool? aimGuide, AimStyle? aimStyle, bool? colorblind, bool? reducedMotion, String? locale, AppThemeMode? theme}) =>
      GameSettings(
        music: music ?? this.music, sfx: sfx ?? this.sfx, musicVolume: musicVolume ?? this.musicVolume, sfxVolume: sfxVolume ?? this.sfxVolume,
        vibration: vibration ?? this.vibration, aimGuide: aimGuide ?? this.aimGuide, aimStyle: aimStyle ?? this.aimStyle,
        colorblind: colorblind ?? this.colorblind, reducedMotion: reducedMotion ?? this.reducedMotion, locale: locale ?? this.locale,
        theme: theme ?? this.theme,
      );
  Map<String, dynamic> toJson() => {
        'music': music, 'sfx': sfx, 'musicVolume': musicVolume, 'sfxVolume': sfxVolume, 'vibration': vibration, 'aimGuide': aimGuide,
        'aimStyle': aimStyle.name, 'colorblind': colorblind, 'reducedMotion': reducedMotion, 'locale': locale, 'theme': theme.name,
      };
  factory GameSettings.fromJson(Map<String, dynamic> j) => GameSettings(
        music: j['music'] as bool, sfx: j['sfx'] as bool, musicVolume: (j['musicVolume'] as num).toDouble(), sfxVolume: (j['sfxVolume'] as num).toDouble(),
        vibration: j['vibration'] as bool, aimGuide: j['aimGuide'] as bool, aimStyle: AimStyle.values.byName(j['aimStyle'] as String),
        colorblind: j['colorblind'] as bool, reducedMotion: j['reducedMotion'] as bool, locale: j['locale'] as String,
        // Absent in saves made before themes existed.
        theme: AppThemeMode.values.asNameMap()[j['theme']] ?? AppThemeMode.system,
      );
}

class LevelProgress {
  const LevelProgress(this.stars, this.best);
  final int stars, best;
}

class LeaderboardEntry {
  const LeaderboardEntry(this.score, this.day);
  final int score, day;
}

/// Counters for a period (a day of missions, a week of an event).
class PeriodProgress {
  const PeriodProgress({this.period = 0, this.counters = const {}, this.claimed = const {}});
  final int period;
  final Map<String, int> counters;
  final Set<String> claimed;
  PeriodProgress forPeriod(int p) => p == period ? this : PeriodProgress(period: p);
  PeriodProgress add(Map<String, int> gains) =>
      PeriodProgress(period: period, claimed: claimed, counters: {...counters, for (final e in gains.entries) e.key: (counters[e.key] ?? 0) + e.value});
  PeriodProgress claim(String id) => PeriodProgress(period: period, counters: counters, claimed: {...claimed, id});
  Map<String, dynamic> toJson() => {'period': period, 'counters': counters, 'claimed': claimed.toList()};
  factory PeriodProgress.fromJson(Map<String, dynamic> j) => PeriodProgress(
      period: j['period'] as int, counters: (j['counters'] as Map).cast<String, int>(), claimed: (j['claimed'] as List).cast<String>().toSet());
}

/// The whole persistent state of the player.
class GameSave {
  const GameSave({
    this.coins = 200, this.boosters = const {BoosterType.bomb: 2, BoosterType.rainbow: 2, BoosterType.fireball: 1, BoosterType.extraShots: 2},
    this.levels = const {}, this.settings = const GameSettings(), this.stats = const {}, this.boards = const {}, this.achievements = const {},
    this.dailyDay = 0, this.dailyStreak = 0, this.challengeDay = 0, this.missions = const PeriodProgress(), this.event = const PeriodProgress(),
    this.onboarded = false, this.tutorialDone = false, this.session,
  });
  final int coins;
  final Map<BoosterType, int> boosters;
  final Map<String, LevelProgress> levels;
  final GameSettings settings;

  /// Lifetime counters and records by name.
  final Map<String, int> stats;

  /// Local top ten per mode.
  final Map<String, List<LeaderboardEntry>> boards;
  final Set<String> achievements;
  final int dailyDay, dailyStreak, challengeDay;
  final PeriodProgress missions, event;
  final bool onboarded, tutorialDone;

  /// A shooter game in progress, as engine JSON.
  final Map<String, dynamic>? session;

  int get totalStars => levels.values.fold(0, (n, l) => n + l.stars);
  int starsIn(int world) => levels.entries.where((e) => e.key.startsWith('world_${'$world'.padLeft(2, '0')}_')).fold(0, (n, e) => n + e.value.stars);
  int best(String board) => boards[board]?.firstOrNull?.score ?? 0;

  GameSave copyWith({
    int? coins, Map<BoosterType, int>? boosters, Map<String, LevelProgress>? levels, GameSettings? settings, Map<String, int>? stats,
    Map<String, List<LeaderboardEntry>>? boards, Set<String>? achievements, int? dailyDay, int? dailyStreak, int? challengeDay, PeriodProgress? missions,
    PeriodProgress? event, bool? onboarded, bool? tutorialDone, Map<String, dynamic>? session, bool clearSession = false,
  }) => GameSave(
        coins: coins ?? this.coins, boosters: boosters ?? this.boosters, levels: levels ?? this.levels, settings: settings ?? this.settings,
        stats: stats ?? this.stats, boards: boards ?? this.boards, achievements: achievements ?? this.achievements, dailyDay: dailyDay ?? this.dailyDay,
        dailyStreak: dailyStreak ?? this.dailyStreak, challengeDay: challengeDay ?? this.challengeDay, missions: missions ?? this.missions, event: event ?? this.event,
        onboarded: onboarded ?? this.onboarded, tutorialDone: tutorialDone ?? this.tutorialDone, session: clearSession ? null : session ?? this.session,
      );

  Map<String, dynamic> toJson() => {
        'coins': coins, 'boosters': {for (final e in boosters.entries) e.key.name: e.value},
        'levels': {for (final e in levels.entries) e.key: [e.value.stars, e.value.best]}, 'settings': settings.toJson(), 'stats': stats,
        'boards': {for (final e in boards.entries) e.key: [for (final x in e.value) [x.score, x.day]]}, 'achievements': achievements.toList(),
        'dailyDay': dailyDay, 'dailyStreak': dailyStreak, 'challengeDay': challengeDay, 'missions': missions.toJson(), 'event': event.toJson(),
        'onboarded': onboarded, 'tutorialDone': tutorialDone, 'session': session,
      };

  factory GameSave.fromJson(Map<String, dynamic> j) {
    final save = GameSave(
      coins: j['coins'] as int, boosters: {for (final e in (j['boosters'] as Map).entries) BoosterType.values.byName(e.key as String): e.value as int},
      levels: {for (final e in (j['levels'] as Map).entries) e.key as String: LevelProgress((e.value as List)[0] as int, (e.value as List)[1] as int)},
      settings: GameSettings.fromJson((j['settings'] as Map).cast()), stats: (j['stats'] as Map).cast<String, int>(),
      boards: {for (final e in (j['boards'] as Map).entries) e.key as String: [for (final x in e.value as List) LeaderboardEntry((x as List)[0] as int, x[1] as int)]},
      achievements: (j['achievements'] as List).cast<String>().toSet(), dailyDay: j['dailyDay'] as int, dailyStreak: j['dailyStreak'] as int,
      challengeDay: j['challengeDay'] as int, missions: PeriodProgress.fromJson((j['missions'] as Map).cast()), event: PeriodProgress.fromJson((j['event'] as Map).cast()),
      onboarded: j['onboarded'] as bool, tutorialDone: j['tutorialDone'] as bool, session: (j['session'] as Map?)?.cast<String, dynamic>(),
    );
    if (save.coins < 0 || save.boosters.values.any((n) => n < 0) || save.levels.values.any((l) => l.stars < 1 || l.stars > 3)) {
      throw const FormatException('Save contains impossible values');
    }
    return save;
  }
}
