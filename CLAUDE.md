# Lifify – Rules

[English](#english) · [Deutsch](#deutsch)

These rules apply to every change in Lifify. Claude Code reads this file at the start of every session.

Current work: version 0.7.1 on the branch `version0.7.1` (small fixes after 0.7.0; changelog in CHANGES-0.7.x.md).
Aktuelle Arbeit: Version 0.7.1 auf dem Branch `version0.7.1` (kleine Verbesserungen nach 0.7.0; Changelog in CHANGES-0.7.x.md).

## English

### Working together

- Check ideas, assumptions, and instructions critically. Name weak spots,
  trade-offs, and risks plainly.
- Ask before building when a central requirement is unclear; do not guess it.
- Own ideas are welcome, but are proposed first (benefit, effort) and built
  only after the owner agrees.
- Document every change: what, why, effect, and side effects.
- Answers to the owner are in German: factual, direct, honest, constructive.
- Do not remove working behavior. Much that looks tangled is intended (see
  Confirmed rules). When in doubt, ask.

### Repository and workflow

- Work on the version branch. One commit per finished step, with a clear
  message. Push only to the version branch, never to `main`.
- Before each commit, build and run the tests of the changed feature (its own
  suites and the suites it touches, such as backup and migration). A step is
  finished only when both are green. The full suite runs once at the end of a
  block of work and before a release.
- Push and delete files outside the agreed work only after asking.
- A new version sets the version everywhere: `MARKETING_VERSION` of both
  targets, `AppVersion.current`, README, and GENERAL.md.
- Each version has its changelog in Documentation: a short overview, then
  one list of all changes, largest first, each with what, why, and effect.
  It names only what changed: no work-plan labels, feedback rounds, or open
  items. A later change to the same topic updates its entry.
- Update README, this file, and the area documents (FINANCE, CHALLENGES,
  HEALTH, GENERAL) with every change that affects them. New calculation rules
  belong in FINANCE.md.
- Business logic lives in the packages (`LififyCore`, `LififyFinance`,
  `LififyChallenges`, `LififyHealth`), never in views. Extensions such as the
  widgets use the same packages.
- The local signing team in the project file is the owner's and is never
  committed.

Build and test (macOS, Xcode):

```bash
xcrun simctl list devices available | grep iPhone
xcodebuild -project Lifify.xcodeproj -scheme Lifify -destination 'platform=iOS Simulator,name=<iPhone>' build
xcodebuild -project Lifify.xcodeproj -scheme Lifify -destination 'platform=iOS Simulator,name=<iPhone>' test
```

The Simulator needs no signing. For the owner's iPhone, the owner's team is
chosen in Xcode. Widgets, the App Group, HealthKit, and Live Activities need
entitlements. The owner's account is a free personal team: profiles last 7
days, and capabilities such as Family Controls are not available. Steps in the
Apple developer account are described to the owner, never guessed.

### Technical guardrails

- iOS 17 or newer, SwiftUI, SwiftData, Swift 6.
- No third-party dependencies and no secrets in the repository.
- Amounts are whole cents.
- No shown text stands in the code. Every text lives in the language files
  `Packages/LififyCore/Sources/LififyCore/Resources/<de|en>.lproj/<Area>.strings`
  (General, Finance, Challenges, Health) and is read through a constant in
  `Strings.<Area>` (`Strings/Strings+<Area>.swift`), such as
  `Strings.Finance.costRatio`; a text with values is a function with
  placeholders `%1$@`, `%2$@`, such as `Strings.Finance.edit(name)`. A new text
  gets the same key in both language files and its constant. Texts keyed by
  data (badges, weekdays, muscles, widgets) are read with `Localizer.text`.
  Only tests write expected texts with `L("Deutsch", "English")`.
- Notifications speak in a playful voice, like Duolingo: short, warm, a
  little cheeky, with one emoji, and always with the fact that matters (what,
  how much, until when). Never shaming, never medical. Several wordings of the
  same notice rotate through `NoticeVoice.pick` with a stable seed. A new
  notification follows this voice.
- Network only where needed: Yahoo Finance, Gemini with the person's key,
  Trade Republic, the ETF holdings files of Xtrackers, VanEck, and
  iShares, and Open Food Facts for barcodes (from 0.7.0). Every external source is named in the README under privacy.
- The database stays in the app's own folder. Widgets read a snapshot in the
  App Group; only the app books. A check-off in the widget books at once
  because its intent (`WidgetCheckOffIntent`, a `LiveActivityIntent`) runs in
  the app's process; the extension never opens the database.

### Confirmed rules (do not change)

**Challenges, time slots, and groups**

- A challenge can have an estimated duration in minutes.
- A calendar event is a time slot. Challenges are assigned to it until its
  minutes are used up (`ChallengeTimeRules.fitCount`, `remaining`).
- Two or more challenges on one event form a group named "Event – Day".
  Groups can also be made and filled by hand.
- Sport and abstinence have no minutes and always take an event alone.
- Only one-time challenges can share an event. A recurring challenge may only
  take an empty event alone.
- When all challenges of an event are checked, the event moves to the real
  duration (end = last check, start = end minus the actual minutes). In the
  iOS calendar the old event is deleted and created anew
  (`ChallengeTimeService.resize`).
- Past days can be checked afterward.
- The direct event link and the event's member list stay separate; only the
  direct link sets the streak target.
- Automatic challenges (calories, steps) cannot be checked by hand or placed
  in a time slot.

**Training, challenge, and event**

- The link is many-to-many on purpose. Several training plans can hang on one
  recurring event; finishing one of them checks the challenge.
- After training, the event is set to the real training time, rounded to five
  minutes (`WorkoutCalendarSync`).
- Past training events without a matching training are deleted, also in the
  iOS calendar (`WorkoutCalendarSync.cleanup`). Intended.
- A sport challenge with a linked training finishes only when the training
  ends, not by hand. Streaks apply.

**Coins and shop**

- Coins are pure gamification.
- The wallet may go below zero. With a negative balance the shop is locked
  until the balance is back at zero or above.
- The automatic fast-food purchase books even while the shop is locked.

**Depot forecast**

- Each future savings plan execution buys amount ÷ today's price. Without the
  return scenario there is no price movement; that stays the default view. The
  return scenario is an extra switch (FINANCE.md).

**Trade Republic**

- The live sign-in through the unofficial web API stays; its risks are known
  and accepted. The PIN and the session are not stored, and nothing is fetched
  automatically. The PDF import stays.

**Shortcuts and URL scheme**

- `lifify://notice?account=…&text=…` and `RecordBankNoticeIntent` stay open on
  purpose, so Apple Shortcuts can turn a bank notice into a booking.

**Setup**

- Closing the app during setup starts setup again and drops the partial data.
  Intended. After setup, all data stays.

### Decisions

- **Not wanted:** savings goals, the saver's allowance, a weight history next
  to the calorie balance, challenge statistics, a weekly review, an automatic
  test run (CI), and the app lock with Screen Time (dropped 24 Nov 2026).
- **Not decided, do not build:** checking a challenge off from its
  notification, sleep from Apple Health, and recipes with import from other
  apps (see Plan for 0.7.0).
- **Proposals first:** more automatic challenges from Health values beyond
  steps, a desktop version, a local dashboard over localhost.
- **Open work:** none from 0.6.0. `DashboardView` and `TransactionsView` read
  screen models, and the 0.6.0 store and backup are test fixtures in
  `LififyTests/Fixtures` (both done in 0.7.0).

### Plan for 0.7.0

Work on the branch `version0.7.0`, created from `main` after 0.6.0. The owner
chose these items on 10 Dec 2026. Each item: clarify where marked, build,
test, update the documents, commit. Part A comes first. Within Part B the
order is a proposal. The numbers in brackets are the owner's numbering from
the proposal list.

**Part A – Code**

- **A1 Real models instead of link rows (1).** Records with their own life
  move from `StoredLink` into `@Model` types in a new schema V5: milestone
  ladders and reached steps, walking and depot badges, rebalancing targets,
  knock-out terms, meal favorites, and every other kind whose value is a
  record rather than a relation. Pure relations stay links. Migration with a
  0.6.0 store fixture and backup round trip (Compatibility). A clean-up
  removes links whose record no longer exists, on launch and after deletes,
  with a test. List each kind and its decision (model or link) in the
  changelog.
- **A2 Split the large files (2).** `FinanceService`, `ChallengesView`,
  `PortfolioView`, `BankImportApplier`, and `DashboardView`, plus
  `TransactionsView` into a screen model (open work from 0.6.0). Methods
  follow the code rules. Behavior and tests stay unchanged.
- **A3 Faster start (3).** Measure with `LaunchTrace` on the owner's data.
  Home loads only what it shows; finance and depot load when first opened;
  prices refresh after the first frame. Target: the main thread is free
  within 1 s on the iPhone. Before and after values go into the changelog.
- **A4 Book widget check-offs at once (4).** A check-off in the widget should
  count right away, the way `RecordBankNoticeIntent` books in the background.
  The rule "only the app books" stays: first check whether the widget's intent
  can run in the app's process. If it cannot without the extension opening the
  database, keep today's behavior and tell the owner why. *Done:* the intent
  runs in the app's process and books at once.
- **A5 Performance tests (7).** Tests with fixed limits for Home, the finance
  summary, and the depot on a large fixture (like the 0.5.5 measurement: 5,000
  bookings, 30 positions). A slower build fails the test. Limits generous
  enough for the Simulator; values in the changelog.
- Before the release: add the 0.6.0 store and backup as fixtures (done).

**Part B – Features**

*Across areas*

- **B1 Insights (11).** Lifify looks for links between areas and shows them as
  short sentences, e.g. "On training days you spend 18 % less on food" or
  "After days under 5,000 steps you order fast food more often". Only links
  with enough data (minimum days on both sides, rule in GENERAL.md); no
  medical claims. Place: a card on Home or under the profile, proposal first.
- **B2 Evening wrap-up (13).** One short flow in the evening: check open
  challenges, confirm automatic assignments, add missing meals, and (with B3)
  rate the day. Started from a notice at a chosen time or from Home. Each
  step can be skipped.
- **B3 Mood and energy (14).** Two one-tap ratings per day (e.g. 1–5), part
  of the wrap-up. They feed the insights ("on days with training your energy
  is higher"). **Clarify first:** the owner liked it but was unsure what it
  is; explain with a mock-up and confirm before building. Stored values go
  into the backup.
- **B4 Control Center controls (19).** Controls for start training, log a
  meal, and remaining budget (iOS 18 controls in the widget extension; on
  iOS 17 they simply do not appear).

*Finance*

- **B5 Contract terms (25).** A fixed cost can carry a minimum term, notice
  period, and renewal date. Lifify reminds a chosen number of days before the
  last day to cancel. Optional fields with defaults.
- **B6 Yearly cost of fixed costs (27).** All fixed costs and subscriptions
  turned into a yearly amount, largest first, with a total.
- **B7 Emergency fund in months (28).** The emergency-fund milestone also
  shows how many months of fixed and variable costs it covers, with a traffic
  light (thresholds in settings, e.g. under 3 red, 3–6 yellow, over 6 green).
- **B8 Split expenses (29).** A booking can be split among people. Lifify keeps
  who owes whom and books the repayment. Builds on the existing debts
  (`DebtsView`); no amount counts twice in budgets.
- **B9 Spending calendar (30).** A month calendar with each day colored by its
  spending; tapping a day lists its bookings.

*Depot*

- **B10 What-if for savings plans (31).** Change a plan's rate or run time as
  a test and see the forecast beside the real one. Nothing is stored unless
  the owner applies it.
- **B11 ETF overlap (32).** A matrix of how far the owner's funds overlap,
  from the deep-analysis holdings (sum of the smaller weight per company).
- **B12 Countries, sectors, currencies (33).** From the holdings files where
  they carry these columns; funds without them are named as missing.
- **B13 Rebalancing with two modes (34).** A switch between **with sales**
  (today: buy and sell amounts) and **through savings rates** (how to split
  the monthly plan money so underweight positions catch up, without selling;
  with the months until the targets are reached).
- **B14 Cost ratio (35).** Weighted TER of all funds, as percent and euros per
  year. TER from the issuer data where available, otherwise entered by hand.
- **B15 Benchmark (37).** The depot's time-weighted return against the MSCI
  World over chosen periods. Index prices from Yahoo Finance like the other
  prices.

*Challenges*

- **B16 Holiday or sick mode (38).** For a date range all streaks pause: no
  break, no freeze used, no coins for missed days. Decided on 10 Dec 2026:
  the calorie challenge pauses too; abstinence and the step challenge keep
  running as usual.

*Training and nutrition*

- **B17 Deload (43).** When an exercise stalls for three sessions, suggest a
  lighter week (e.g. 10 % less weight) instead of the next increase.
- **B18 Volume per muscle group (44).** Weekly volume per muscle group from
  the exercises, with a note on muscles not trained for a long time.
- **B19 Effort per set (45).** Optional RPE or reps in reserve per set. The
  weight suggestion uses it when present.
- **B20 Barcode scanner (47).** The camera reads the barcode on the device
  (VisionKit); nutrition comes from Open Food Facts, a new external source:
  only the barcode is sent. Name it in the README under privacy.
- **B21 Weekly meal plan (49).** Plan meals for the week; their ingredients go
  to the shopping list.

*Not yet decided*

- **Recipes with import from Instagram and other apps (50).** Mentioned only;
  do not build. The proposal (share extension, schema.org recipes from
  websites, screenshots read by Gemini, link only from Instagram) is in the
  chat of 10 Dec 2026 and will be decided later.

### Language

Document a change in English and in German. English comes first. Each version
has its own changelog, as [CHANGES-0.6.0.md](Documentation/CHANGES-0.6.0.md) does for 0.6.0.
Patch versions of one minor version share one file, such as CHANGES-0.7.x.md,
with one section per patch version, newest first. Only README.md and CLAUDE.md stay at the top. Every other document lives in
the Documentation folder and has an English name: the changelogs, and one file
per area that explains what it can do and how it works: FINANCE.md,
CHALLENGES.md, HEALTH.md (training, steps, and nutrition), and GENERAL.md (home,
widgets, Siri, notifications, settings, data, privacy). All of them are
bilingual in the same way.

### Tests

New behavior gets automated tests in `LififyTests`, written with Swift Testing
and grouped by topic. Test real rules, not constants or UI text against
themselves. Tests run through `withTestStore`, which provides an in-memory
database and a private UserDefaults suite, so they never write user data.
Services read UserDefaults through `AppDefaults.store`, never directly. A step
is finished when the build and the tests of the changed feature pass; the full
suite runs once at the end of a block of work and before a release.

### Code

**Small methods, no duplication**

- A method does one thing. Guideline: at most about 30 lines. A longer
  method is split into helpers whose names say what they do, so the outer
  method reads like a short list of steps.
- Logic that appears a second time moves into one shared function or type in
  the right package. Copies are not allowed, including copied view code.
- Reuse goes through **protocols with default implementations** (protocol
  extensions), generics, and composition. This is Swift's form of
  inheritance and works for structs, enums, and classes alike.
- Class inheritance only where it really models an “is a” relationship or a
  framework requires it. SwiftData model inheritance needs iOS 26 and is not
  used while the app supports iOS 17.
- SwiftUI: shared look and behavior go into `ViewModifier`s and small
  subviews, not into repeated modifier chains.
- An `enum` with only static functions is fine as a namespace. Data with
  behavior is a `struct` (or a class where reference semantics are needed)
  that conforms to the right protocols.

**Documentation in the code**

- Every type (struct, class, enum, protocol, extension with its own purpose)
  and every method or property that is not trivially private gets a `///`
  comment above it: one or two sentences on what it does, and why when that
  is not obvious.
- Longer methods (more than about 15 lines) or methods with parameters whose
  meaning is not obvious also list their input and output in DocC form:

  ```swift
  /// Builds the forecast for one finance period.
  ///
  /// - Parameters:
  ///   - period: The salary or calendar period to forecast.
  ///   - entries: All bookings of the selected accounts.
  /// - Returns: Booked and open income and expenses of the period.
  func forecast(for period: FinancePeriod, entries: [LedgerEntry]) -> PeriodForecast
  ```

- Short, self-explanatory methods only get the summary line.
- Comments inside a method explain why, not what. Code comments are in
  English, like the rest of the code.
- Code that is touched for any reason is brought up to these rules in the
  same change.

### Compatibility from 0.6.0

Version 0.6.0 is the base the owner sets up anew. From then on, no version may
damage or lose data, on update or through a backup.

- **Database:** Every change to a stored model gets a new `VersionedSchema`
  and a migration stage. The previous schema is kept as a frozen copy. A store
  file written by the last released version is added as a test fixture and must
  open with all its data.
- **New fields** get a default value, so old stores and old backups fill them.
  Fields are not renamed or reused for another meaning. A field that is no
  longer used is removed only through a migration with a test.
- **Backup format:** A newer app reads every backup written since 0.6.0. New
  entries in a backup are optional when reading; a missing entry keeps today's
  behavior. Existing record layouts, keys, and meanings stay as they are.
- **Round trip:** Export and import of every scope (all, finance, challenges,
  health) must give back the same data. A test covers each new stored value
  in the round trip.
- **Settings and side files:** A new `AppStorage` key or file has a default
  that matches the behavior without it, and goes into the backup when the
  person sets it.
- **Changelog:** Every change to storage or backup names its migration and its
  test in the changelog.

### Design

The selected style is Jade, Ocean, Amethyst, Bordeaux, Brass, Polar light, Sunset, Aurora, or Random, and Appearance is
still System, Light, or Dark. The tab bar, the Home period control, settings
icons, links, highlighted rows, cards, and list or form rows use that style.
Do not leave system blue, or a plain black or white list background, on those
surfaces. Positive amounts stay green and negative amounts stay red. Symbols
the user picked for a challenge, and the icons on finance entries, keep their
own colors. Views read the style colors through `@AppStyle private var style`
(`style.accent`, `style.cardFill`, `style.cardStroke`) or the modifiers
`appAccentTint()` and `appAccentForeground()`, never by repeating the color
scheme and the stored palette.
Type is rounded app-wide. A tile that starts something (create, open a
flow or a page of tools) uses `appActionTile()` with `.buttonStyle(.bouncy)`;
cards that only show figures keep `appGlassCard()`.
Liquid Glass is only for controls that float above content: they use
`liquidGlassSurface()` or `boundedBubble()`, which draw real glass from iOS 26
and a thin material before. Cards, rows, and backgrounds stay solid.
Explanations never stand as small print under a section or a control: they
sit behind an "i" at the right edge of the section title (`InfoHeader`),
right after a row's title (`SettingLabel`, `InfoButton`), or at the end of
a field's row (`infoAccessory`), and open in a small bubble. An "i" never
takes a row of its own, and a section with an "i" always has a title. The
bubble explains in full: what the setting does, its rule, and an example,
each on its own line (`\n` in the language file), with a few key words in
`**bold**` (inline Markdown, read by `InfoText`).
Status, errors, and figures stay visible. Every link to a settings page shows its symbol in a
tinted circle (`SettingsCategoryLabel`), and the links of one page sit
together in one section.

## Deutsch

### Zusammenarbeit

- Ideen, Annahmen und Anweisungen kritisch prüfen. Schwachstellen, Trade-offs
  und Risiken klar benennen.
- Ist eine zentrale Anforderung unklar, vor dem Bauen fragen, nicht raten.
- Eigene Ideen sind erwünscht, werden aber erst vorgeschlagen (Nutzen,
  Aufwand) und nur nach Zustimmung des Eigentümers gebaut.
- Jede Änderung dokumentieren: was, warum, Auswirkung und Nebenwirkungen.
- Antworten an den Eigentümer auf Deutsch: sachlich, direkt, ehrlich,
  konstruktiv.
- Funktionierendes Verhalten nicht entfernen. Vieles wirkt verschachtelt, ist
  aber gewollt (siehe Bestätigte Regeln). Im Zweifel fragen.

### Repository und Arbeitsweise

- Gearbeitet wird auf dem Versions-Branch. Ein Commit pro abgeschlossenem
  Schritt, mit klarer Nachricht. Gepusht wird nur auf den Versions-Branch, nie
  auf `main`.
- Vor jedem Commit bauen und die Tests der geänderten Funktion laufen lassen
  (ihre eigenen Suites und die, die sie berührt, etwa Backup und Migration).
  Ein Schritt ist erst fertig, wenn beides grün ist. Die volle Suite läuft
  einmal am Ende eines Arbeitsblocks und vor einem Release.
- Pushen und Löschen von Dateien außerhalb der vereinbarten Arbeit nur nach
  Rückfrage.
- Eine neue Version setzt die Version überall: `MARKETING_VERSION` beider
  Targets, `AppVersion.current`, README und GENERAL.md.
- Jede Version hat ihren Changelog in Documentation: kurzer Überblick, dann
  eine Liste aller Änderungen, die größte zuerst, je mit was, warum und
  Auswirkung. Er nennt nur, was geändert wurde: keine Arbeitsplan-Kürzel,
  keine Rückmeldungsrunden, nichts Offenes. Eine spätere Änderung am selben
  Thema ergänzt dessen Eintrag.
- README, diese Datei und die Bereichsdokumente (FINANCE, CHALLENGES, HEALTH,
  GENERAL) bei jeder betroffenen Änderung anpassen. Neue Rechenregeln gehören
  nach FINANCE.md.
- Fachlogik liegt in den Packages (`LififyCore`, `LififyFinance`,
  `LififyChallenges`, `LififyHealth`), nie in Views. Erweiterungen wie die
  Widgets nutzen dieselben Packages.
- Das lokale Signier-Team in der Projektdatei gehört dem Eigentümer und wird
  nie committet.

Bauen und testen: die Befehle im englischen Abschnitt oben.

Der Simulator braucht keine Signatur. Fürs iPhone wählt der Eigentümer sein
Team in Xcode. Widgets, App Group, HealthKit und Live Activities brauchen
Entitlements. Das Konto des Eigentümers ist ein kostenloses persönliches Team:
Profile gelten 7 Tage, Berechtigungen wie Family Controls gibt es nicht.
Schritte im Apple-Entwicklerkonto werden dem Eigentümer beschrieben, nie
geraten.

### Technische Leitplanken

- iOS 17 oder neuer, SwiftUI, SwiftData, Swift 6.
- Keine Drittanbieter-Abhängigkeiten und keine Secrets im Repository.
- Beträge sind ganze Cent.
- Kein angezeigter Text steht im Code. Jeder Text liegt in den Sprachdateien
  `Packages/LififyCore/Sources/LififyCore/Resources/<de|en>.lproj/<Bereich>.strings`
  (General, Finance, Challenges, Health) und wird über eine Konstante in
  `Strings.<Bereich>` (`Strings/Strings+<Bereich>.swift`) gelesen, etwa
  `Strings.Finance.costRatio`; ein Text mit Werten ist eine Funktion mit
  Platzhaltern `%1$@`, `%2$@`, etwa `Strings.Finance.edit(name)`. Ein neuer
  Text bekommt denselben Schlüssel in beiden Sprachdateien und seine
  Konstante. Texte, deren Schlüssel aus Daten entsteht (Abzeichen, Wochentage,
  Muskeln, Widgets), liest `Localizer.text`. Nur Tests schreiben erwartete
  Texte mit `L("Deutsch", "English")`.
- Mitteilungen sprechen verspielt, wie Duolingo: kurz, warm, ein wenig frech,
  mit einem Emoji und immer mit dem, was zählt (was, wie viel, bis wann). Nie
  beschämend, nie medizinisch. Mehrere Fassungen derselben Mitteilung wechseln
  über `NoticeVoice.pick` mit festem Seed. Eine neue Mitteilung folgt diesem
  Ton.
- Netzwerk nur, wo nötig: Yahoo Finance, Gemini mit dem Schlüssel der Person,
  Trade Republic, die Bestandslisten von Xtrackers, VanEck und iShares sowie
  Open Food Facts für Barcodes (ab 0.7.0). Jede externe Quelle steht in der README unter Datenschutz.
- Die Datenbank bleibt im App-Ordner. Widgets lesen einen Schnappschuss in der
  App Group; nur die App bucht. Ein Haken im Widget bucht sofort, weil sein
  Intent (`WidgetCheckOffIntent`, ein `LiveActivityIntent`) im Prozess der App
  läuft; die Erweiterung öffnet die Datenbank nie.

### Bestätigte Regeln (nicht ändern)

**Challenges, Zeit-Slots und Gruppen**

- Eine Challenge kann eine geschätzte Dauer in Minuten haben.
- Ein Kalendertermin ist ein Zeit-Slot. Ihm werden Challenges zugewiesen, bis
  seine Minuten aufgebraucht sind (`ChallengeTimeRules.fitCount`, `remaining`).
- Ab zwei Challenges an einem Termin entsteht eine Gruppe „Termin – Tag“.
  Gruppen lassen sich auch von Hand anlegen und füllen.
- Sport und Abstinenz haben keine Minuten und belegen einen Termin immer
  allein.
- Einen Termin teilen können sich nur einmalige Challenges. Eine
  wiederkehrende Challenge darf nur einen leeren Termin allein belegen.
- Sind alle Challenges eines Termins abgehakt, rückt der Termin auf die echte
  Dauer (Ende = letzter Haken, Start = Ende minus Ist-Minuten). Im
  iOS-Kalender wird der alte Termin gelöscht und neu angelegt
  (`ChallengeTimeService.resize`).
- Vergangene Tage sind nachträglich abhakbar.
- Direkte Terminverknüpfung und Mitgliederliste des Termins bleiben getrennt;
  nur die direkte Verknüpfung bestimmt das Streak-Soll.
- Automatische Challenges (Kalorien, Schritte) sind weder von Hand abhakbar
  noch in einen Termin legbar.

**Training, Challenge und Termin**

- Die Verknüpfung ist bewusst n:m. An einem wiederkehrenden Termin können
  mehrere Trainingspläne hängen; wird einer absolviert, ist die Challenge
  abgehakt.
- Nach dem Training wird der Termin auf die echte Trainingszeit gesetzt, auf
  fünf Minuten gerundet (`WorkoutCalendarSync`).
- Vergangene Trainingstermine ohne passendes Training werden gelöscht, auch im
  iOS-Kalender (`WorkoutCalendarSync.cleanup`). Gewollt.
- Eine Sport-Challenge mit verknüpftem Training ist nur durch das Beenden des
  Trainings erledigt, nicht von Hand. Streaks gelten.

**Coins und Shop**

- Coins sind reine Gamification.
- Das Wallet darf ins Minus gehen. Bei negativem Guthaben ist der Shop
  gesperrt, bis es wieder bei null oder darüber liegt.
- Der automatische Fast-Food-Kauf bucht auch bei gesperrtem Shop.

**Depot-Prognose**

- Jede künftige Sparplan-Ausführung kauft Betrag ÷ heutiger Kurs. Ohne
  Renditeszenario gibt es keine Kursentwicklung; das bleibt die
  Standardansicht. Das Renditeszenario ist ein zusätzlicher Schalter
  (FINANCE.md).

**Trade Republic**

- Der Live-Login über die inoffizielle Web-API bleibt; die Risiken sind
  bekannt und akzeptiert. PIN und Sitzung werden nicht gespeichert, nichts wird
  automatisch abgerufen. Der PDF-Import bleibt.

**Kurzbefehle und URL-Schema**

- `lifify://notice?account=…&text=…` und `RecordBankNoticeIntent` bleiben
  bewusst offen, damit Apple Kurzbefehle aus einer Bankmitteilung eine Buchung
  machen.

**Einrichtung**

- Wird die App während der Einrichtung geschlossen, beginnt sie von vorn und
  verwirft die Teildaten. Gewollt. Nach der Einrichtung bleiben alle Daten.

### Entscheidungen

- **Nicht gewünscht:** Sparziele, Sparerpauschbetrag, Gewichtsverlauf neben
  der Kalorienbilanz, Challenge-Statistik, Wochen-Review, automatischer
  Testlauf (CI) und die App-Sperre über Bildschirmzeit (verworfen am
  24.11.2026).
- **Nicht entschieden, nicht bauen:** Abhaken aus der Mitteilung, Schlaf aus
  Apple Health und Rezepte mit Import aus anderen Apps (siehe Plan für 0.7.0).
- **Erst vorschlagen:** weitere automatische Challenges aus Health-Werten über
  Schritte hinaus, eine Desktop-Version, ein lokales Dashboard über localhost.
- **Offene Arbeit:** keine aus 0.6.0. `DashboardView` und `TransactionsView`
  lesen Screen-Modelle, und Store und Backup von 0.6.0 liegen als
  Test-Fixtures in `LififyTests/Fixtures` (beides erledigt in 0.7.0).

### Plan für 0.7.0

Gearbeitet wird auf dem Branch `version0.7.0`, nach 0.6.0 von `main`
abgezweigt. Der Eigentümer hat diese Punkte am 10.12.2026 ausgewählt. Jeder
Punkt: wo markiert klären, bauen, testen, Dokumente anpassen, committen. Teil A
zuerst. In Teil B ist die Reihenfolge ein Vorschlag. Die Nummern in Klammern
sind die Nummern des Eigentümers aus der Vorschlagsliste.

**Teil A – Code**

- **A1 Echte Modelle statt Link-Zeilen (1).** Datensätze mit eigenem
  Lebenszyklus ziehen aus `StoredLink` in `@Model`-Typen eines neuen Schemas V5:
  Meilenstein-Leitern und erreichte Stufen, Lauf- und Depot-Abzeichen,
  Rebalancing-Ziele, Knock-out-Daten, Lieblingsmahlzeiten und jede weitere Art,
  deren Wert ein Datensatz und keine Beziehung ist. Reine Beziehungen bleiben
  Links. Migration mit 0.6.0-Store als Fixture und Backup-Kreislauf
  (Kompatibilität). Eine Aufräumroutine entfernt Links, deren Datensatz nicht
  mehr existiert, beim Start und nach dem Löschen, mit Test. Jede Art und ihre
  Entscheidung (Modell oder Link) steht im Changelog.
- **A2 Große Dateien zerlegen (2).** `FinanceService`, `ChallengesView`,
  `PortfolioView`, `BankImportApplier` und `DashboardView`, dazu
  `TransactionsView` als Screen-Modell (offene Arbeit aus 0.6.0). Methoden nach
  den Code-Regeln. Verhalten und Tests bleiben gleich.
- **A3 Schnellerer Start (3).** Mit `LaunchTrace` auf den Daten des
  Eigentümers messen. Home lädt nur, was es zeigt; Finanzen und Depot laden
  beim ersten Öffnen; Kurse werden nach dem ersten Bild aktualisiert. Ziel: Der
  Hauptthread ist auf dem iPhone nach 1 s frei. Werte vorher und nachher in den
  Changelog.
- **A4 Haken aus dem Widget sofort buchen (4).** Ein Haken im Widget soll
  sofort zählen, so wie `RecordBankNoticeIntent` im Hintergrund bucht. Die
  Regel „nur die App bucht“ bleibt: zuerst prüfen, ob der Intent des Widgets im
  Prozess der App laufen kann. Geht das nicht, ohne dass die Erweiterung die
  Datenbank öffnet, bleibt das heutige Verhalten, und der Eigentümer erfährt
  warum. *Erledigt:* Der Intent läuft im Prozess der App und bucht sofort.
- **A5 Performance-Tests (7).** Tests mit festen Grenzwerten für Home, die
  Finanz-Übersicht und das Depot auf einem großen Fixture (wie bei der Messung
  zu 0.5.5: 5.000 Buchungen, 30 Positionen). Ein langsamerer Stand lässt den
  Test scheitern. Grenzwerte großzügig genug für den Simulator; Werte in den
  Changelog.
- Vor dem Release: 0.6.0-Store und -Backup als Fixtures ablegen (erledigt).

**Teil B – Funktionen**

*Bereichsübergreifend*

- **B1 Erkenntnisse (11).** Lifify sucht Zusammenhänge zwischen den Bereichen
  und zeigt sie als kurze Sätze, z. B. „An Trainingstagen gibst du 18 % weniger
  für Essen aus“ oder „Nach Tagen unter 5.000 Schritten bestellst du öfter Fast
  Food“. Nur Zusammenhänge mit genug Daten (Mindestzahl an Tagen auf beiden
  Seiten, Regel in GENERAL.md); keine medizinischen Aussagen. Platz: eine
  Karte auf Home oder im Profil, erst vorschlagen.
- **B2 Tagesabschluss (13).** Ein kurzer Ablauf am Abend: offene Challenges
  abhaken, automatische Zuordnungen bestätigen, fehlende Mahlzeiten
  nachtragen und (mit B3) den Tag bewerten. Start über eine Mitteilung zur
  gewählten Uhrzeit oder von Home. Jeder Schritt lässt sich überspringen.
- **B3 Stimmung und Energie (14).** Zwei Bewertungen pro Tag mit einem Tipp
  (z. B. 1–5), Teil des Tagesabschlusses. Sie fließen in die Erkenntnisse ein
  („an Trainingstagen ist deine Energie höher“). **Vorher klären:** Der
  Eigentümer fand es gut, war aber unsicher, was es ist; mit einem Entwurf
  erklären und vor dem Bauen bestätigen lassen. Gespeicherte Werte kommen ins
  Backup.
- **B4 Steuerelemente im Kontrollzentrum (19).** Knöpfe für Training starten,
  Mahlzeit eintragen und Restbudget (iOS-18-Controls in der
  Widget-Erweiterung; unter iOS 17 erscheinen sie einfach nicht).

*Finanzen*

- **B5 Vertragsfristen (25).** Eine Fixkosten-Position kann Mindestlaufzeit,
  Kündigungsfrist und Verlängerungsdatum haben. Lifify erinnert eine wählbare
  Zahl von Tagen vor dem letzten Kündigungstag. Optionale Felder mit
  Standardwerten.
- **B6 Jahreskosten der Fixkosten (27).** Alle Fixkosten und Abos auf ein Jahr
  hochgerechnet, die größten zuerst, mit Summe.
- **B7 Notgroschen in Monaten (28).** Der Notgroschen-Meilenstein zeigt
  zusätzlich, wie viele Monate fixer und variabler Kosten er deckt, mit Ampel
  (Schwellen in den Einstellungen, z. B. unter 3 rot, 3–6 gelb, über 6 grün).
- **B8 Ausgaben teilen (29).** Eine Buchung lässt sich auf Personen aufteilen.
  Lifify führt, wer wem was schuldet, und bucht die Rückzahlung. Baut auf den
  bestehenden Schulden auf (`DebtsView`); kein Betrag zählt im Budget doppelt.
- **B9 Ausgaben-Kalender (30).** Ein Monatskalender, jeder Tag nach seinen
  Ausgaben eingefärbt; ein Tipp auf den Tag listet seine Buchungen.

*Depot*

- **B10 Was-wäre-wenn für Sparpläne (31).** Rate oder Laufzeit eines Plans
  testweise ändern und die Prognose neben der echten sehen. Gespeichert wird
  nur, wenn der Eigentümer es übernimmt.
- **B11 Überschneidung der ETFs (32).** Eine Matrix, wie stark sich die Fonds
  überdecken, aus den Bestandslisten der Tiefenanalyse (Summe des kleineren
  Gewichts je Unternehmen).
- **B12 Länder, Sektoren, Währungen (33).** Aus den Bestandslisten, soweit sie
  diese Spalten enthalten; Fonds ohne diese Angaben werden als fehlend
  genannt.
- **B13 Rebalancing mit zwei Modi (34).** Umschalter zwischen **mit Verkauf**
  (wie heute: Kauf- und Verkaufsbeträge) und **über Sparraten** (wie das
  monatliche Sparplan-Geld aufgeteilt wird, damit untergewichtete Positionen
  aufholen, ohne Verkauf; mit den Monaten bis zum Erreichen der Ziele).
- **B14 Kostenquote (35).** Gewichtete TER aller Fonds, in Prozent und Euro pro
  Jahr. TER aus den Anbieterdaten, wo vorhanden, sonst von Hand.
- **B15 Vergleich mit einem Index (37).** Die zeitgewichtete Rendite des Depots
  gegen den MSCI World über wählbare Zeiträume. Indexkurse von Yahoo Finance wie
  die übrigen Kurse.

*Challenges*

- **B16 Urlaubs- oder Krankheitsmodus (38).** Für einen Zeitraum pausieren alle
  Streaks: kein Abbruch, kein Freeze verbraucht, keine Coins für verpasste
  Tage. Entschieden am 10.12.2026: Die Kalorien-Challenge pausiert ebenfalls;
  Abstinenz und Schritt-Challenge laufen normal weiter.

*Training und Ernährung*

- **B17 Deload (43).** Stagniert eine Übung drei Sessions lang, schlägt Lifify
  eine leichtere Woche vor (z. B. 10 % weniger Gewicht) statt der nächsten
  Steigerung.
- **B18 Volumen pro Muskelgruppe (44).** Wochenvolumen je Muskelgruppe aus den
  Übungen, mit Hinweis auf lange nicht trainierte Muskeln.
- **B19 Anstrengung pro Satz (45).** Optional RPE oder Wiederholungen in
  Reserve pro Satz. Der Gewichtsvorschlag nutzt sie, wenn vorhanden.
- **B20 Barcode-Scanner (47).** Die Kamera liest den Barcode auf dem Gerät
  (VisionKit); die Nährwerte kommen von Open Food Facts, einer neuen externen
  Quelle: gesendet wird nur der Barcode. In der README unter Datenschutz
  nennen.
- **B21 Wochenplan fürs Essen (49).** Mahlzeiten für die Woche planen; ihre
  Zutaten kommen auf den Einkaufszettel.

*Noch nicht entschieden*

- **Rezepte mit Import aus Instagram und anderen Apps (50).** Nur erwähnt;
  nicht bauen. Der Vorschlag (Share Extension, schema.org-Rezepte von
  Webseiten, Screenshots über Gemini, von Instagram nur der Link) steht im
  Chat vom 10.12.2026 und wird später entschieden.

### Sprache

Eine Änderung wird auf Englisch und auf Deutsch dokumentiert. Englisch steht
zuerst. Jede Version hat ihr eigenes Änderungsprotokoll, so wie
[CHANGES-0.6.0.md](Documentation/CHANGES-0.6.0.md) für 0.6.0. Patch-Versionen einer Minor-Version teilen sich eine Datei, etwa
CHANGES-0.7.x.md, mit einem Abschnitt je Patch-Version, die neueste zuerst. Nur
README.md und CLAUDE.md bleiben oben. Alle übrigen Dokumente liegen im Ordner Documentation
und haben englische Namen: die Changelogs und je Bereich eine Datei, die
erklärt, was er kann und wie er funktioniert: FINANCE.md, CHALLENGES.md,
HEALTH.md (Training, Schritte und Ernährung) und GENERAL.md (Home, Widgets,
Siri, Mitteilungen, Einstellungen, Daten, Datenschutz). Alle sind auf dieselbe
Weise zweisprachig.

### Tests

Neues Verhalten bekommt automatische Tests in `LififyTests`, geschrieben mit
Swift Testing und nach Thema gruppiert. Getestet werden echte Regeln, nicht
Konstanten oder UI-Texte gegen sich selbst. Tests laufen über `withTestStore`,
das eine In-Memory-Datenbank und eine eigene UserDefaults-Suite bereitstellt.
Sie schreiben also nie Nutzerdaten. Services lesen UserDefaults über
`AppDefaults.store`, nie direkt. Ein Schritt ist fertig, wenn Build und die
Tests der geänderten Funktion grün sind; die volle Suite läuft einmal am Ende
eines Arbeitsblocks und vor einem Release.

### Code

**Kleine Methoden, keine Doppelungen**

- Eine Methode erledigt eine Aufgabe. Richtwert: höchstens etwa 30 Zeilen.
  Eine längere Methode wird in Hilfsmethoden zerlegt, deren Namen sagen, was
  sie tun, so dass die äußere Methode wie eine kurze Liste von Schritten
  lesbar ist.
- Logik, die ein zweites Mal vorkommt, wandert in eine gemeinsame Funktion
  oder einen gemeinsamen Typ im passenden Package. Kopien sind nicht erlaubt,
  auch kein kopierter View-Code.
- Wiederverwendung läuft über **Protokolle mit Standard-Implementierungen**
  (Protocol Extensions), Generics und Komposition. Das ist die Swift-Form der
  Vererbung und funktioniert für Structs, Enums und Klassen gleichermaßen.
- Klassenvererbung nur, wo sie wirklich eine „ist ein“-Beziehung abbildet
  oder ein Framework sie verlangt. Vererbung bei SwiftData-Modellen braucht
  iOS 26 und wird nicht genutzt, solange die App iOS 17 unterstützt.
- SwiftUI: Gemeinsames Aussehen und Verhalten gehört in `ViewModifier` und
  kleine Unter-Views, nicht in wiederholte Modifier-Ketten.
- Ein `enum` nur mit statischen Funktionen ist als Namensraum in Ordnung.
  Daten mit Verhalten sind ein `struct` (oder eine Klasse, wo
  Referenzsemantik nötig ist), das die passenden Protokolle erfüllt.

**Dokumentation im Code**

- Jeder Typ (Struct, Klasse, Enum, Protokoll, Extension mit eigenem Zweck)
  und jede Methode oder Eigenschaft, die nicht trivial privat ist, bekommt
  darüber einen `///`-Kommentar: ein bis zwei Sätze, was sie tut, und warum,
  wenn das nicht offensichtlich ist.
- Längere Methoden (mehr als etwa 15 Zeilen) oder Methoden mit Parametern,
  deren Bedeutung nicht offensichtlich ist, nennen zusätzlich Eingabe und
  Ausgabe im DocC-Format (`- Parameters:`, `- Returns:`, ggf. `- Throws:`),
  wie im englischen Beispiel oben.
- Kurze, selbsterklärende Methoden bekommen nur die Zusammenfassung.
- Kommentare innerhalb einer Methode erklären das Warum, nicht das Was.
  Code-Kommentare sind wie der übrige Code auf Englisch.
- Code, der aus irgendeinem Grund angefasst wird, wird in derselben Änderung
  auf diese Regeln gebracht.

### Kompatibilität ab 0.6.0

Version 0.6.0 ist die Grundlage, die der Eigentümer neu einrichtet. Ab dann
darf keine Version Daten beschädigen oder verlieren, weder beim Update noch
über ein Backup.

- **Datenbank:** Jede Änderung an einem gespeicherten Modell bekommt ein neues
  `VersionedSchema` und eine Migrationsstufe. Das vorige Schema bleibt als
  eingefrorene Kopie erhalten. Eine Store-Datei der zuletzt ausgelieferten
  Version kommt als Test-Fixture dazu und muss mit allen Daten öffnen.
- **Neue Felder** bekommen einen Standardwert, damit alte Stores und alte
  Backups sie füllen. Felder werden nicht umbenannt und nicht für eine andere
  Bedeutung wiederverwendet. Ein nicht mehr genutztes Feld entfällt nur über
  eine Migration mit Test.
- **Backup-Format:** Eine neuere App liest jedes Backup seit 0.6.0. Neue
  Einträge im Backup sind beim Lesen optional; fehlt einer, bleibt das heutige
  Verhalten. Bestehende Satzaufbauten, Schlüssel und Bedeutungen bleiben, wie
  sie sind.
- **Hin und zurück:** Export und Import jedes Bereichs (alles, Finanzen,
  Challenges, Gesundheit) müssen dieselben Daten ergeben. Ein Test deckt jeden
  neuen gespeicherten Wert in diesem Kreislauf ab.
- **Einstellungen und Nebendateien:** Ein neuer `AppStorage`-Schlüssel oder eine
  neue Datei hat einen Standard, der dem Verhalten ohne ihn entspricht, und
  kommt ins Backup, sobald die Person ihn setzt.
- **Changelog:** Jede Änderung an Speicher oder Backup nennt im Changelog ihre
  Migration und ihren Test.

### Design

Der gewählte Stil ist Jade, Ozean, Amethyst, Bordeaux, Messing, Polarlicht, Sunset, Aurora oder Zufällig, und das
Erscheinungsbild bleibt System, Hell oder Dunkel. Die Tableiste, die
Zeitraumwahl auf Home, die Symbole in den Einstellungen, Links, hervorgehobene
Zeilen, Karten und die Zeilen von Listen oder Formularen nutzen diesen Stil.
Auf diesen Flächen bleibt kein Systemblau und kein schwarz-weißer
Listenhintergrund übrig. Positive Beträge bleiben grün, negative rot. Symbole,
die man für eine Challenge gewählt hat, und die Symbole an Finanzbuchungen
behalten ihre eigene Farbe. Views lesen die Stilfarben über
`@AppStyle private var style` (`style.accent`, `style.cardFill`,
`style.cardStroke`) oder die Modifier `appAccentTint()` und
`appAccentForeground()`, nie durch wiederholtes Farbschema und gespeicherte
Palette.
Die Schrift ist überall rund. Eine Kachel, die etwas startet (anlegen,
einen Ablauf oder eine Werkzeugseite öffnen), nutzt `appActionTile()` mit
`.buttonStyle(.bouncy)`; Karten, die nur Zahlen zeigen, bleiben bei
`appGlassCard()`.
Liquid Glass gibt es nur für Bedienelemente, die über dem Inhalt schweben:
Sie nutzen `liquidGlassSurface()` oder `boundedBubble()`, die ab iOS 26 echtes
Glas zeichnen und davor ein dünnes Material. Karten, Zeilen und Hintergründe
bleiben fest. Erklärungen stehen nie als Kleingedrucktes unter einem Abschnitt
oder Bedienelement: Sie liegen hinter einem „i“ am rechten Rand der
Abschnittsüberschrift (`InfoHeader`), direkt nach dem Titel einer Zeile
(`SettingLabel`, `InfoButton`) oder am Ende der Zeile eines Felds
(`infoAccessory`) und öffnen sich in einer kleinen Blase. Ein „i“ belegt nie
eine eigene Zeile, und ein Abschnitt mit „i“ hat immer eine Überschrift. Die
Blase erklärt vollständig: was die Einstellung tut, ihre Regel und ein
Beispiel, jeweils in einer eigenen Zeile (`\n` in der Sprachdatei), mit
einigen Stichworten in `**fett**` (Inline-Markdown, gelesen von `InfoText`). Status, Fehler und Zahlen bleiben sichtbar. Jeder Link auf eine Einstellungsseite zeigt sein Symbol in
einem getönten Kreis (`SettingsCategoryLabel`), und die Links einer Seite
stehen zusammen in einem Abschnitt.
