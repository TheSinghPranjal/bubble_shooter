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
    void info(String title, String body) => showGameDialog<void>(context, builder: (c) => DialogPanel(title: t(title), onClose: () => Navigator.of(c).pop(), children: [Text(t(body, {'app': AppConfig.title, 'version': AppConfig.version}), style: c.bodyStyle)]));
    Widget line() => Container(height: 1.5, margin: const EdgeInsets.symmetric(vertical: 3), color: context.colors.backdrop != null ? context.colors.outline : const Color(0xFFDCCBE0));
    return GameScaffold(
      background: 'assets/images/backgrounds/background_achievements.webp', title: t('settings'), trailing: const SizedBox(),
      banner: Padding(padding: const EdgeInsets.symmetric(horizontal: 56), child: WoodenSign(t('settings'), art: 'ui/settings_sign', height: 80)),
      child: ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 16), children: [
        _Section('music', t('section_audio'), glyph: Palette.gold, children: [
          SettingSwitch('music', t('music'), s.music, (v) => set((x) => x.copyWith(music: v)), tile: true),
          GameSlider(t('music_volume'), s.musicVolume, s.music ? (v) => set((x) => x.copyWith(musicVolume: v)) : null),
          line(),
          SettingSwitch('sound', t('sound'), s.sfx, (v) => set((x) => x.copyWith(sfx: v)), tile: true),
          GameSlider(t('sound_volume'), s.sfxVolume, s.sfx ? (v) => set((x) => x.copyWith(sfxVolume: v)) : null),
          line(),
          SettingSwitch('vibration', t('vibration'), s.vibration, (v) => set((x) => x.copyWith(vibration: v))),
        ]),
        _Section('settings', t('section_gameplay'), children: [
          SettingSwitch('aim', t('aim_guide'), s.aimGuide, (v) => set((x) => x.copyWith(aimGuide: v))),
          if (s.aimGuide)
            _Choices(
              values: AimStyle.values, selected: s.aimStyle, label: (a) => t('aim_${a.name}'), onSelect: (a) => set((x) => x.copyWith(aimStyle: a)),
              picture: (a) => CustomPaint(size: const Size(50, 16), painter: _AimPainter(a)),
            ),
          line(),
          SettingSwitch('eye', t('colorblind'), s.colorblind, (v) => set((x) => x.copyWith(colorblind: v)), art: 'ui/setting_eye'),
          line(),
          SettingSwitch('motion', t('reduced_motion'), s.reducedMotion, (v) => set((x) => x.copyWith(reducedMotion: v))),
        ]),
        _Section('theme', t('section_look'), children: [
          _Caption('palette', t('theme')),
          _Choices(
            values: AppThemeMode.values, selected: s.theme, label: (m) => t('theme_${m.name}'), onSelect: (m) => set((x) => x.copyWith(theme: m)),
            picture: (m) => switch (m) {
              AppThemeMode.system => const GameIcon('monitor', size: 25),
              AppThemeMode.light => const GameIcon('sun', size: 25, color: Color(0xFFFFDC3A)),
              AppThemeMode.dark => const GameIcon('theme', size: 25),
            },
          ),
          line(),
          _Caption('globe', t('language')),
          _Choices(values: AppConfig.locales.keys.toList(), selected: s.locale, label: (l) => AppConfig.locales[l]!, onSelect: (l) => set((x) => x.copyWith(locale: l))),
        ]),
        PopupButton(t('privacy'), icon: 'lock', tone: PopupTone.royal, onTap: () => info('privacy', 'privacy_body')),
        const SizedBox(height: 4),
        PopupButton(t('about'), icon: 'info', tone: PopupTone.royal, onTap: () => info('about', 'about_body')),
      ]),
    );
  }
}

/// Panel with its name on a slanted violet tab.
class _Section extends StatelessWidget {
  const _Section(this.icon, this.title, {required this.children, this.glyph = Palette.white});
  final String icon, title;
  final Color glyph;
  final List<Widget> children;
  @override
  Widget build(BuildContext context) {
    final dark = context.colors.backdrop != null;
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Stack(children: [
        Container(
          width: double.infinity, margin: const EdgeInsets.only(top: 15), padding: const EdgeInsets.fromLTRB(18, 26, 18, 11),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(26), border: Border.all(color: const Color(0xFF6A2AD0), width: 3),
            gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: dark ? [context.colors.surface, context.colors.surface] : const [Color(0xFFFFF9EE), Color(0xFFFFEEDC)]),
            boxShadow: const [BoxShadow(color: Color(0xFF4A1D9E), offset: Offset(0, 4)), BoxShadow(color: Color(0x40140A3A), offset: Offset(0, 9), blurRadius: 10)],
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
        ),
        Positioned(
          left: 14, top: 0,
          child: Stack(children: [
            Positioned.fill(
              child: Transform(
                alignment: Alignment.center, transform: Matrix4.skewX(-.14),
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: const BorderRadius.only(topLeft: Radius.circular(13), topRight: Radius.circular(17), bottomRight: Radius.circular(13), bottomLeft: Radius.circular(5)),
                    border: Border.all(color: const Color(0xFFD9A8FF), width: 2),
                    gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF9038E8), Color(0xFF5A14B8)]),
                    boxShadow: const [BoxShadow(color: Color(0x59140A3A), offset: Offset(0, 3), blurRadius: 4)],
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 5, 24, 5),
              child: Row(mainAxisSize: MainAxisSize.min, children: [GameIcon(icon, size: 24, color: glyph), const SizedBox(width: 10), Text(title, style: Type.onDark.copyWith(fontSize: 19, height: 1.25, shadows: const [Shadow(color: Color(0xFF2E0458), offset: Offset(0, 2))]))]),
            ),
          ]),
        ),
      ]),
    );
  }
}

/// Name of a choice, lined up with the switches.
class _Caption extends StatelessWidget {
  const _Caption(this.icon, this.label);
  final String icon, label;
  @override
  Widget build(BuildContext context) => SizedBox(
        height: 44,
        child: Row(children: [SizedBox(width: 38, child: GameIcon(icon, size: 30, color: context.colors.accent)), const SizedBox(width: 11), Expanded(child: Text(label, style: context.strongStyle.copyWith(fontSize: 17)))]),
      );
}

/// Row of tiles where one is chosen, each with an optional picture over its name.
class _Choices<T> extends StatelessWidget {
  const _Choices({required this.values, required this.selected, required this.label, required this.onSelect, this.picture});
  final List<T> values;
  final T selected;
  final String Function(T) label;
  final void Function(T) onSelect;
  final Widget Function(T)? picture;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 2, bottom: 7),
        child: Row(children: [
          for (final (i, v) in values.indexed) ...[
            if (i > 0) const SizedBox(width: 8),
            Expanded(
              child: Semantics(
                selected: v == selected,
                child: CandyTile(
                  color: v == selected ? const Color(0xFFF98A08) : const Color(0xFF6A30CC), rim: v == selected ? const Color(0xFFFFF0B0) : const Color(0xFFB08CF0), radius: 16, height: picture == null ? 46 : 60, label: label(v), onTap: () => onSelect(v),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        if (picture != null) picture!(v),
                        Text(label(v), style: Type.onDark.copyWith(height: 1.2, shadows: const [Shadow(color: Color(0x80200A50), offset: Offset(0, 1.5))])),
                      ]),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ]),
      );
}

/// What each aiming guide looks like.
class _AimPainter extends CustomPainter {
  const _AimPainter(this.style);
  final AimStyle style;
  @override
  void paint(Canvas canvas, Size size) {
    final y = size.height / 2, tip = Offset(size.width - 6, y);
    Paint stroke(Color color, double width) => Paint()
      ..color = color
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round;
    switch (style) {
      case AimStyle.dotted:
        for (var i = 0; i < 4; i++) {
          canvas.drawCircle(Offset(4 + i * 9, y), 1.3 + i * .4, Paint()..color = const Color(0xFFFFF3B0));
        }
        canvas.drawCircle(tip, 5, Paint()..color = const Color(0xFFFFF3B0));
      case AimStyle.laser:
        canvas
          ..drawLine(Offset(4, y), tip, stroke(const Color(0x99FF3FA0), 7)..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.5))
          ..drawLine(Offset(4, y), tip, stroke(const Color(0xFFFF6FB8), 3))
          ..drawCircle(tip, 5, Paint()..color = const Color(0xFFFFE0F0));
      case AimStyle.line:
        canvas
          ..drawLine(Offset(4, y), tip, stroke(Palette.white, 2.5))
          ..drawCircle(tip, 5, Paint()..color = Palette.white);
    }
  }

  @override
  bool shouldRepaint(_AimPainter old) => old.style != style;
}

class SettingSwitch extends StatelessWidget {
  const SettingSwitch(this.icon, this.label, this.value, this.onChanged, {super.key, this.tile = false, this.art});
  final String icon, label;
  final bool value;
  final void Function(bool) onChanged;

  /// Shows the glyph in white on a violet tile.
  final bool tile;

  /// Full-colour picture instead of the glyph.
  final String? art;
  @override
  Widget build(BuildContext context) => MergeSemantics(
        child: Semantics(
          toggled: value,
          child: Pressable(
            onTap: () => onChanged(!value), label: label,
            builder: (_, _) => SizedBox(
              height: 48,
              child: Row(children: [
                Container(
                  width: 38, height: 34, alignment: Alignment.center,
                  decoration: tile ? BoxDecoration(
                    borderRadius: BorderRadius.circular(11), border: Border.all(color: const Color(0xFFCDB0FA), width: 1.5), gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF9A5CF0), Color(0xFF6A2AD0)]),
                    boxShadow: const [BoxShadow(color: Color(0x40140A3A), offset: Offset(0, 2), blurRadius: 2)],
                  ) : null,
                  child: art != null ? Image.asset(img(art!), width: 36, excludeFromSemantics: true, filterQuality: FilterQuality.medium) : GameIcon(icon, size: tile ? 23 : 32, color: tile ? Palette.white : context.colors.accent),
                ),
                const SizedBox(width: 11),
                Expanded(child: ExcludeSemantics(child: Text(label, style: context.strongStyle.copyWith(fontSize: 17)))),
                AnimatedContainer(
                  duration: const Duration(milliseconds: 150), width: 60, height: 32, padding: const EdgeInsets.all(3), alignment: value ? Alignment.centerRight : Alignment.centerLeft,
                  decoration: BoxDecoration(color: value ? const Color(0xFF16A81A) : const Color(0xFF9A8CC4), borderRadius: BorderRadius.circular(16), border: Border.all(color: value ? const Color(0xFF0A5A1E) : const Color(0xFF4A3A80), width: 2)),
                  child: Container(width: 22, decoration: const BoxDecoration(color: Palette.white, shape: BoxShape.circle, boxShadow: [BoxShadow(color: Color(0x59140A3A), offset: Offset(0, 1.5), blurRadius: 2)])),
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
      child: Row(children: [SizedBox(width: 38, child: Align(alignment: Alignment.centerRight, child: GameIcon('sound', size: 22, color: context.colors.accent))), Expanded(child: LayoutBuilder(builder: (_, c) {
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
                Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: SizedBox(
                  height: 13,
                  child: Stack(fit: StackFit.expand, children: [
                    DecoratedBox(decoration: BoxDecoration(color: const Color(0xFFA594CC), borderRadius: BorderRadius.circular(7))),
                    FractionallySizedBox(
                      alignment: Alignment.centerLeft, widthFactor: v,
                      child: DecoratedBox(decoration: BoxDecoration(borderRadius: BorderRadius.circular(7), border: Border.all(color: const Color(0xFF0A6A1E), width: 1.5), gradient: const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF7AF04A), Color(0xFF17A01A)]))),
                    ),
                  ]),
                )),
                Positioned(left: v * (c.maxWidth - 32), child: Container(width: 32, height: 32, decoration: BoxDecoration(shape: BoxShape.circle, border: Border.all(color: const Color(0xFFA8480C), width: 2.5), gradient: const RadialGradient(center: Alignment(-.3, -.4), radius: .9, colors: [Color(0xFFFFF08A), Color(0xFFFFC21A), Color(0xFFF59A00)]), boxShadow: const [BoxShadow(color: Color(0x59140A3A), offset: Offset(0, 2), blurRadius: 3)]))),
              ]),
            ),
          ),
        );
      }))]),
    );
  }
}
