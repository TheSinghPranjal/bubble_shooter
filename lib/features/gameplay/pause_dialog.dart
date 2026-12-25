import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../application/providers.dart';
import '../../shared/theme/theme.dart';
import '../../shared/widgets/components.dart';
import '../../shared/widgets/popup.dart';

enum PauseChoice { resume, restart, quit }

/// Used by the shooter and by Color Rush.
class PauseDialog extends ConsumerWidget {
  const PauseDialog({super.key, this.savesGame = true});
  final bool savesGame;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(stringsProvider), s = ref.watch(settingsProvider), save = ref.read(saveProvider.notifier);
    void close(PauseChoice c) => Navigator.of(context).pop(c);
    return DialogPanel(title: t('paused'), mascot: 'pip_happy', children: [
      Row(mainAxisAlignment: MainAxisAlignment.center, children: [
        GameIconButton(s.music ? 'music' : 'music_off', size: 56, round: true, color: s.music ? const Color(0xFF1F6BFF) : Palette.grey, label: t('music'), onTap: () => save.updateSettings((x) => x.copyWith(music: !x.music))),
        const SizedBox(width: 14),
        GameIconButton(s.sfx ? 'sound' : 'sound_off', size: 56, round: true, color: s.sfx ? const Color(0xFF1F6BFF) : Palette.grey, label: t('sound'), onTap: () => save.updateSettings((x) => x.copyWith(sfx: !x.sfx))),
        const SizedBox(width: 14),
        GameIconButton('eye', size: 56, round: true, color: s.colorblind ? const Color(0xFF1F6BFF) : Palette.grey, label: t('colorblind'), onTap: () => save.updateSettings((x) => x.copyWith(colorblind: !x.colorblind))),
      ]),
      const SizedBox(height: 16),
      PopupButton(t('resume'), icon: 'play', onTap: () => close(PauseChoice.resume)),
      const SizedBox(height: 8),
      PopupButton(t('restart'), icon: 'restart', tone: PopupTone.violet, onTap: () => close(PauseChoice.restart)),
      const SizedBox(height: 8),
      PopupButton(t('quit'), icon: 'home', tone: PopupTone.pink, onTap: () => close(PauseChoice.quit)),
      const SizedBox(height: 8),
      Text(t(savesGame ? 'quit_saved' : 'quit_lost'), textAlign: TextAlign.center, style: context.labelStyle),
    ]);
  }
}
