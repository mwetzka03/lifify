# Changes in 0.7.0

[English](#english) · [Deutsch](#deutsch)

## English

### Overview

Version 0.7.0 makes the data of 0.6.0 safe for every later version: a store
and a backup written by 0.6.0 are test fixtures that must open with all their
data. The list below runs from the largest change to the smallest. Each entry
says what changed, why, and what it does; changes to storage or backup name
their migration and test.

### All changes

- **Store and backup of 0.6.0 as test fixtures.** `store-0.6.0.store` and
  `backup-0.6.0.json` in `LififyTests/Fixtures` were written by the 0.6.0 code
  with fixed identifiers. They hold one record of the main models and every
  link kind whose value is a record (milestone ladders and reached steps,
  walking badges, rebalancing targets, knock-out terms, meal favorites,
  abstinence relapses, exceptions, and notices, own challenge categories) plus
  typical relations. *Why:* from 0.6.0 on, no version may lose data on update
  or through a backup. *Effect:* every later schema or backup change must keep
  this data, or the tests fail. The fixtures are written again for a new
  release by `FixtureWriter`, which runs only with
  `TEST_RUNNER_LIFIFY_WRITE_FIXTURES=<folder>`. *Tests:*
  `storeFromVersion060KeepsAllData`, `migratedStoreFromVersion060OpensAgain`,
  `backupFromVersion060RestoresAllData`.

## Deutsch

### Überblick

Version 0.7.0 sichert die Daten von 0.6.0 für jede spätere Version ab: Ein
Store und ein Backup aus 0.6.0 sind Test-Fixtures, die mit allen Daten öffnen
müssen. Die Liste unten beginnt mit der größten Änderung. Jeder Eintrag sagt,
was sich geändert hat, warum und was es bewirkt; Änderungen an Speicher oder
Backup nennen ihre Migration und ihren Test.

### Alle Änderungen

- **Store und Backup von 0.6.0 als Test-Fixtures.** `store-0.6.0.store` und
  `backup-0.6.0.json` in `LififyTests/Fixtures` hat der Code von 0.6.0 mit
  festen IDs geschrieben. Sie enthalten je einen Datensatz der Hauptmodelle und
  jede Link-Art, deren Wert ein Datensatz ist (Meilenstein-Leitern und
  erreichte Stufen, Lauf-Abzeichen, Rebalancing-Ziele, Knock-out-Daten,
  Lieblingsmahlzeiten, Rückfälle, Ausnahmen und Meldungen der Abstinenz, eigene
  Challenge-Kategorien), dazu typische Beziehungen. *Warum:* Ab 0.6.0 darf
  keine Version Daten verlieren, weder beim Update noch über ein Backup.
  *Auswirkung:* Jede spätere Änderung an Schema oder Backup muss diese Daten
  erhalten, sonst scheitern die Tests. Für ein neues Release schreibt
  `FixtureWriter` die Fixtures neu; er läuft nur mit
  `TEST_RUNNER_LIFIFY_WRITE_FIXTURES=<Ordner>`. *Tests:*
  `storeFromVersion060KeepsAllData`, `migratedStoreFromVersion060OpensAgain`,
  `backupFromVersion060RestoresAllData`.
