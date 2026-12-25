# Bubble Pop Quest

An original offline bubble shooter in Flutter: a 5,000-level campaign (100 worlds of 50), Classic, Arcade, Color Rush and a daily challenge.

- Plan and status: `PROJECT_MASTER_PLAN.md`
- Architecture: `docs/architecture/overview.md`
- Assets: `docs/assets/ASSET_BIBLE.md`

```sh
flutter run
flutter test                                             # one run; it parallelises across files
flutter test integration_test -d <device>                # full flow on a device or simulator

dart run tool/generate_levels.dart 1 2 3                 # regenerate and solve worlds (or: daily)
python3 tool/assets/gen_scenes.py                        # backgrounds   (needs rsvg-convert, Pillow)
python3 tool/assets/gen_sprites.py                       # icons, boosters, characters, app icon
python3 tool/assets/gen_audio.py                         # sounds, music (needs numpy, ffmpeg)
python3 tool/assets/verify_assets.py                     # checks files, rewrites the inventory
```

After changing engine rules or scoring, regenerate the levels: tests replay a stored winning game for every one.
