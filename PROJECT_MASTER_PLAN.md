# Bubble Pop Quest: master plan

Last updated 2026-12-23.

| Stage | Status |
|---|---|
| 0 Audit | done |
| 1 Architecture | done, `docs/architecture/` |
| 2 Assets and design | done, `docs/assets/` |
| 3 Bubble engine | done, tested |
| 4 Boosters and special bubbles | done, tested |
| 5 Campaign | done, tested |
| 6 Classic and Arcade | done; rules tested, difficulty not yet play-tested by people |
| 7 Color Rush | done, tested; difficulty not yet play-tested by people |
| 8 UI | done; laid out at 320x568, 393x852 and 820x1180 in English and Hindi |
| 9 Content | done: 16 worlds, 800 levels (50 each), 31 daily boards, all solver-won |
| 10 QA and release | **open**, see below |

## Stage 0 findings
Stock `flutter create` app, no game code or assets. Flutter 3.50.3, Dart 3.14.3, Xcode 27.3, JDK 17. App IDs kept.
The Play Store pages of the two reference games returned no readable text, so the brief's own feature list was used.

## Native configuration changed
- Android: Gradle 8.14 to 9.5.0, AGP 8.11.1 to 9.3.1, Kotlin 2.2.20 to 2.4.20, matching the Flutter template. Required: Flutter 3.50 refuses Gradle below 9.3.1.
- iOS: Flutter's own migrator raised the deployment target from 13 to 15 and added the Podfile.
- Display name and app icons on both platforms.

## Tests run
- `dart analyze`: no issues. `flutter test`: 109 passed.
- Covers grid, physics (guide equals shot on 400 random boards), matching, scoring, boosters, objectives, Color Rush, save migration and corruption,
  rewards, themes (contrast, persistence, instant switching), every screen in light and dark, a level won by touch then relaunch, paid continue.
- Level validation: the solver's winning shots are replayed for all 831 boards, with at least 4 shots to spare and three stars, no boosters.
- On-device play-through (`integration_test/app_test.dart`): see "Release audit" below.

## Release audit, 2026-12-23
- Theme: System, Light and Dark in Settings. Light is pixel-identical to the design before themes, apart from the new picker.
- Signing: release builds use the upload key named in `android/key.properties`. Without that file a release is unsigned, never debug-signed.
- Root `.gitignore` now covers keystores, credentials and `/symbols/`.
- Build: `flutter build appbundle --release --obfuscate --split-debug-info=symbols/<version>`. Keep `symbols/` privately: it is needed to read crash reports.
- Release manifest: no internet permission, not debuggable, R8 on, target SDK 36, libraries aligned for 16 KB pages.
- On devices: the play-through passes on an Android 37 emulator and an iPhone 17e simulator (debug builds). The obfuscated release APK was started,
  played one shot, followed the system theme and kept its save after a force-stop on the emulator; cold start about 1.7 s. No physical phone was used.
- Security: Gitleaks found nothing; 76 locked packages have no advisories in OSV.

## Before release
1. Back up `upload-keystore.jks` and its passwords outside this folder.
2. Play the release build on real phones: sound, vibration, frame rate, difficulty.
3. Play Console: privacy policy link, data safety form, content rating, store listing. Test on the internal track first.
4. iOS: development team, then `flutter build ipa`.
5. Have a Hindi speaker review the Hindi text.

## Deliberately deferred
- Ads, purchases, online leaderboards, cloud sync: only a monetisation interface and a save interface exist. The coin tab lists free ways to earn.
- Notifications: no setting is shown because nothing would send one.
- Line Bomb, Extra Moves, Special Power: art only, no gameplay.
- Parent gate: the app has no external links.
