# Lifify – Rules

These rules apply to every change in Lifify. Claude Code reads this file at the start of every session.

Current work: version 0.7.2 on the branch `version0.7.2` (Yummai meals and the Ultron connection; changelog in CHANGES-0.7.x.md).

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
- Network only where needed: Yahoo Finance, Yummai with the person's key,
  Trade Republic, the ETF holdings files of Xtrackers, VanEck, and
  iShares, and Open Food Facts for barcodes (from 0.7.0). Every external source is named in the README under privacy.
  Ultron is no network source of Lifify: the two sides exchange encrypted files in a folder of iCloud Drive that
  the person picks (`Lifify.box`, `Eingang/<id>.box`); the code stays in the Keychain, and the key of Yummai and
  the Ultron code never go into the repository, a test, a backup, or a log.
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
