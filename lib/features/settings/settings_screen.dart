import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../application/providers.dart';
import '../../core/config/app_config.dart';
import '../../data/models/game_save.dart';
import '../../shared/theme/theme.dart';
import '../../shared/widgets/components.dart';
import '../../shared/widgets/popup.dart';
import '../progression/records_screens.dart';

class LanguagePicker extends ConsumerWidget {
  const LanguagePicker({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) => Tabs(
        values: AppConfig.locales.keys.toList(), selected: ref.watch(settingsProvider).locale, label: (l) => AppConfig.locales[l]!,
        onSelect: (l) => ref.read(saveProvider.notifier).updateSettings((s) => s.copyWith(locale: l)),
      );
}

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(stringsProvider), s = ref.watch(settingsProvider);
    void set(GameSettings Function(GameSettings) f) => ref.read(saveProvider.notifier).updateSettings(f);
    Widget panel(List<Widget> c) => Padding(padding: const EdgeInsets.only(bottom: 14), child: GamePanel(child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: c)));
    void info(String title, String body) => showGameDialog<void>(context, builder: (c) => DialogPanel(title: t(title), onClose: () => Navigator.of(c).pop(), children: [Text(t(body, {'app': AppConfig.title, 'version': AppConfig.version}), style: c.bodyStyle)]));
    return GameScaffold(
      background: 'assets/images/backgrounds/background_classic.webp', title: t('settings'), trailing: const SizedBox(),
      child: ListView(padding: const EdgeInsets.all(16), children: [
        panel([
          SettingSwitch('music', t('music'), s.music, (v) => set((x) => x.copyWith(music: v))),
          GameSlider(t('music_volume'), s.musicVolume, s.music ? (v) => set((x) => x.copyWith(musicVolume: v)) : null),
          SettingSwitch('sound', t('sound'), s.sfx, (v) => set((x) => x.copyWith(sfx: v))),
          GameSlider(t('sound_volume'), s.sfxVolume, s.sfx ? (v) => set((x) => x.copyWith(sfxVolume: v)) : null),
          SettingSwitch('vibration', t('vibration'), s.vibration, (v) => set((x) => x.copyWith(vibration: v))),
        ]),
        panel([
          SettingSwitch('aim', t('aim_guide'), s.aimGuide, (v) => set((x) => x.copyWith(aimGuide: v))),
          if (s.aimGuide) Tabs(values: AimStyle.values, selected: s.aimStyle, label: (a) => t('aim_${a.name}'), onSelect: (a) => set((x) => x.copyWith(aimStyle: a))),
          SettingSwitch('eye', t('colorblind'), s.colorblind, (v) => set((x) => x.copyWith(colorblind: v))),
          SettingSwitch('motion', t('reduced_motion'), s.reducedMotion, (v) => set((x) => x.copyWith(reducedMotion: v))),
        ]),
        panel([
          Row(children: [GameIcon('theme', color: context.colors.accent), const SizedBox(width: 12), Text(t('theme'), style: context.strongStyle)]),
          const SizedBox(height: 6),
          Tabs(values: AppThemeMode.values, selected: s.theme, label: (m) => t('theme_${m.name}'), onSelect: (m) => set((x) => x.copyWith(theme: m))),
        ]),
        panel([Row(children: [GameIcon('globe', color: context.colors.accent), const SizedBox(width: 12), Text(t('language'), style: context.strongStyle)]), const SizedBox(height: 6), const LanguagePicker()]),
        GameButton(t('privacy'), icon: 'info', color: Palette.violet, onTap: () => info('privacy', 'privacy_body')),
        const SizedBox(height: 8),
        GameButton(t('about'), icon: 'info', color: Palette.violet, onTap: () => info('about', 'about_body')),
      ]),
    );
  }
}

class SettingSwitch extends StatelessWidget {
  const SettingSwitch(this.icon, this.label, this.value, this.onChanged, {super.key});
  final String icon, label;
  final bool value;
  final void Function(bool) onChanged;
  @override
  Widget build(BuildContext context) => MergeSemantics(
        child: Semantics(
          toggled: value,
          child: Pressable(
            onTap: () => onChanged(!value), label: label,
            builder: (_, _) => SizedBox(
              height: 52,
              child: Row(children: [
                GameIcon(icon, color: context.colors.accent), const SizedBox(width: 12),
                Expanded(child: ExcludeSemantics(child: Text(label, style: context.strongStyle))),
                AnimatedContainer(
                  duration: const Duration(milliseconds: 150), width: 58, height: 32, padding: const EdgeInsets.all(3), alignment: value ? Alignment.centerRight : Alignment.centerLeft,
                  decoration: BoxDecoration(color: value ? Palette.teal : Palette.grey, borderRadius: BorderRadius.circular(16), border: Border.all(color: Palette.ink, width: 2)),
                  child: Container(width: 22, decoration: const BoxDecoration(color: Palette.white, shape: BoxShape.circle)),
                ),
              ]),
            ),
          ),
        ),
      );
}

class GameSlider extends StatefulWidget {
  const GameSlider(this.label, this.value, this.onChanged, {super.key});
  final String label;
  final double value;

  /// Called once, when the drag or tap ends. Null disables the slider.
  final void Function(double)? onChanged;
  @override
  State<GameSlider> createState() => _GameSliderState();
}

class _GameSliderState extends State<GameSlider> {
  double? _drag;
  @override
  Widget build(BuildContext context) {
    final on = widget.onChanged != null, v = _drag ?? widget.value;
    void nudge(double d) => widget.onChanged!((widget.value + d).clamp(0, 1).toDouble());
    return Semantics(
      slider: true, label: widget.label, value: '${(v * 100).round()}%', increasedValue: '${((v + .1).clamp(0, 1) * 100).round()}%', decreasedValue: '${((v - .1).clamp(0, 1) * 100).round()}%',
      onIncrease: on ? () => nudge(.1) : null, onDecrease: on ? () => nudge(-.1) : null,
      child: LayoutBuilder(builder: (_, c) {
        void update(double x) => setState(() => _drag = ((x - 16) / (c.maxWidth - 32)).clamp(0, 1).toDouble());
        void commit() {
          if (_drag != null) widget.onChanged!(_drag!);
          setState(() => _drag = null);
        }

        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapUp: on ? (d) { update(d.localPosition.dx); commit(); } : null,
          onHorizontalDragUpdate: on ? (d) => update(d.localPosition.dx) : null, onHorizontalDragEnd: on ? (_) => commit() : null,
          child: Opacity(
            opacity: on ? 1 : .4,
            child: SizedBox(
              height: 44, width: double.infinity,
              child: Stack(alignment: Alignment.centerLeft, children: [
                Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: GameProgressBar(v, height: 14)),
                Positioned(left: v * (c.maxWidth - 32), child: Container(width: 32, height: 32, decoration: BoxDecoration(color: Palette.gold, shape: BoxShape.circle, border: Border.all(color: Palette.ink, width: 2.5)))),
              ]),
            ),
          ),
        );
      }),
    );
  }
}
