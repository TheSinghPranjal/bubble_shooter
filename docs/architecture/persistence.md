# Persistence

One versioned JSON document (`GameSave`) in a Hive box, under `primary` with the prior good copy in `backup`.

- Envelope: `{v, crc, data}`. Load order: primary, backup, defaults. A bad checksum or parse falls through.
- Writes are serialised; the old primary becomes backup before the new one is written.
- Migrations are a list `version n -> n+1` over raw JSON. Unknown newer versions are never overwritten blindly:
  unreadable or newer data is copied to `rejected_primary` or `rejected_backup`.
- Active Campaign, Classic and Arcade games are stored after each shot and offered as Continue. The first shot of a new game replaces the stored one; an unfinished Classic or Arcade score is recorded first. If the stored
  game does not parse, it is discarded and the menu opens normally. Color Rush always returns to the menu.
- Daily state stores day numbers. Moving the clock back only means nothing is claimable until the real day passes.
- `SaveRepository` is an interface, so cloud sync can be added later.
