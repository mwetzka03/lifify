# Changes in 0.6.0

[English](#english) · [Deutsch](#deutsch)

## English

### Overview

Version 0.6.0 turns challenges into an achievements system with levels, ranks,
milestones, and badges; connects Apple Health and steps; brings one widget in
three sizes and a workout Live Activity; lets bookings be assigned
automatically by rules; adds a PayPal account; extends the depot with deep
analysis, return scenario, rebalancing, and dividends; and starts much faster.
Many smaller fixes and refinements follow. The list below runs from the
largest change to the smallest. Each entry says what changed, why, and what it
does; changes to storage or backup name their migration and test.

### All changes

- **Achievements with XP, levels, and gem ranks.** Every check-off earns XP:
  base coins of the challenge's difficulty (very easy to very hard, suggesting
  5/10/25/50/100 coins) times a factor of 0.4–0.9, so coins stay above XP. Each
  further check-off of a recurring challenge pays 2 % less, down to 30 %.
  Steps and calorie days, abstinence days, and milestones pay XP too. Level n
  needs 20 × (n − 1)^1.6 XP. Ranks are Bronze, Silver, Gold, Platinum, Emerald,
  Sapphire, Ruby, Diamond, and Legend, each with tiers IV to I, its own color,
  and its own symbol. New levels pay 5 coins, a new rank 100–5,000 extra; levels
  reached before the first start pay nothing. Each week a tenth of the
  challenges (at least one) earns double XP. Levels, ranks, and milestone
  steps send a notification. *Why:* challenges should feel like progress, like
  ranks in games. *Effect:* XP are counted from all past check-offs, so nothing
  has to be entered and the level follows every change at once; coins already
  paid stay. *Storage:* link kinds `challengeDifficulty`, `levelRewarded`,
  `weeklyBonus` in the challenge backup, no schema change. *Tests:*
  `ProgressionTests`, `xpFollowCoinsAndDifficultyAndFallForRepeats`,
  `aTenthOfTheChallengesEarnsDoubleXPEachWeek`, `aRankLevelAnnouncesTheRank`.
- **Milestones.** Ladders of steps that pay XP and coins once and stay reached,
  sorted into General, Finance, and Health. Built in: checked challenges,
  longest streak, trainings, depot value, emergency fund (balance of chosen
  accounts), total steps, steps in a month and in a year, and one ladder per
  recurring challenge. Own milestones have a name, unit, steps, and a value
  changed by hand, and can lean to more XP or more coins. Every milestone has a
  difficulty (easy ×1, medium ×1.5, hard ×2, editable). Abstinence challenges
  are milestones with the same form. Month and year ladders start again each
  period. *Why:* long-term goals beside daily challenges. *Effect:* built-ins
  appear once their data exists and can be hidden, not deleted. *Storage:*
  link kinds `milestoneLadders`, `milestoneReached` with optional fields;
  settings keys `lifify.milestoneMultiplier.*`, backed up when set; migration
  `stepsRefresh.v1` removes marks of steps not walked in the running period.
  *Tests:* `builtInsAppearWhenTheirDataExistsAndStayHidden`,
  `anOwnMilestoneFillsFromItsValueAndDifficultyScalesRewards`,
  `refreshingStepsStartAgainEachMonthAndPayAFifth`,
  `anEmergencyFundCountsChosenAccountsAndAChallengeLadderCountsItsChecks`.
- **Walking and depot badges.** 25 walking badges named after places and
  routes about as long as their steps (Manhattan to the Moon) and 15 depot
  badges from 10,000 € (used small car) to 1 million (millionaire). Each is a
  round medal, filled in the style color once earned; a badge earned while the
  app is open appears as a large medal over the app. The profile and Health,
  Steps show the highest one. *Why:* the owner wanted badges instead of bare
  numbers and picked them. *Storage:* link kind `stepBadges`; migrations
  `stepBadges.v1` and `depotBadges.v1` move stored ladders once to the badge
  steps and keep every reached step. *Tests:*
  `aBadgeStaysWhenTheMonthStartsAgain`, `oldStepLaddersMoveOnceToTheBadgeSteps`,
  `theDepotLadderFollowsItsBadgesAndKeepsReachedSteps`,
  `earnedWalkingBadgesSurviveAChallengeBackup`,
  `newDepotAndWalkingBadgesQueueOneAfterTheOther`.
- **Achievements tab.** The tab and its settings are called Achievements, with
  a trophy as symbol. On top a capsule switch "Challenges | Milestones", then
  the level card with the weekly bonus. All challenges and groups show
  together; the history is a link tile and looks like challenge cards. The
  plus menu offers Challenge (sport, other), Milestone (abstinence, other), and
  Group. Reminder suggestions sit folded at the top of a new challenge's form.
  *Why:* one place for everything that earns XP.
- **Widget in three sizes and workout Live Activity.** One widget "Lifify" in
  small (level, coins, budget ring), medium (plus level bar and three of
  today's challenges), and large (plus next workout, steps, six challenges,
  depot), plus three Lock Screen widgets. Challenges can be checked off in the
  widget; the app books the tap with all rules when it runs next. A running
  workout shows plan, exercise, set, time, rest timer, and the exercise picture
  on the Lock Screen and in the Dynamic Island. *Why:* key values without
  opening the app. *Effect:* widgets read a snapshot the app writes into the App
  Group; the database stays in the app's folder, and finance amounts stay out
  of the snapshot while the finance lock is on. *Storage:* `WidgetSnapshot`
  with optional `level`; no database change. *Tests:*
  `theSnapshotCarriesTheLevelAndOldSnapshotsStillRead`,
  `theStateNamesTheOpenExerciseAndItsPictureFile`.
- **Apple Health and steps.** An optional switch connects Apple Health. Lifify
  reads weight (it updates the calorie target) and steps, and writes finished
  workouts. Training has a Steps area with today, 7- and 30-day averages, the
  best day, and a chart by hour, week, or month that pages back. Home shows the
  steps and planned trainings of the chosen day, week, or month. Lifify watches
  the steps in the background about once an hour and puts them into the widget.
  *Why:* body data and training should not be kept twice. *Effect:* without
  permission everything works as before. *Tests:*
  `theDayViewFillsAllHoursAndStaysSilentUntilAllowed`.
- **Daily step goal as a challenge.** A step goal in setup and under Settings,
  Health becomes an automatic daily challenge worth 20 coins with streak and
  freezes. It checks itself off when Apple Health reports the goal, books
  missed days late, and sends a note at 20:00 with the steps still missing. It
  can be neither checked by hand nor deleted; its switch is in the settings.
  *Test:* `onlyManualChallengesCanBeDeleted`.
- **Faster start.** The price history of all positions sat in one 10 MB
  UserDefaults entry (497 histories for 33 positions); it now lives in one file
  per position, read only when needed. Date keys no longer build a formatter on
  every call, price conversion runs in the background, Home computes its
  budget and notices once per data state, and refreshed prices are written in
  one save instead of one per position. *Why:* the first start was slow.
  *Effect:* on the owner's data the main thread was blocked 19.4 s of the first
  20 s before and 2.4 s after on the simulator, and about 19 s before and 3 s
  after on the iPhone. *Migration:* `LegacyDataMigration.tidyPriceHistory`
  moves the old entry once and deletes it; histories of deleted positions are
  removed. The price files are a cache and stay out of the backup. *Tests:*
  `theOldEntryMovesOnlyForExistingPositionsAndIsDeleted`,
  `historiesOfDeletedPositionsAreRemoved`,
  `dayAndMonthKeysMatchTheFormerFormatterAcrossAYear`. `LaunchTrace` writes
  each start's timings to `Library/Caches/launch-trace.log` for comparison.
- **Automatic assignment rules.** Variable costs and budget pools can list
  IBANs and payee names, typed or picked from a list of earlier payees with
  count and total. Saving assigns every earlier free expense that fits; bank
  imports and notices assign new ones, on any account. A rule belongs to one
  variable cost; pools may share rules. After an import, and when the app opens
  after notices, a check sheet lists the automatic assignments with a picker
  for fixed cost, variable cost, and pool. Details of a cost or pool have a
  plus to add bookings by hand and swipes to unlink or edit. *Why:* the owner
  assigned the same payees again and again. *Storage:* link kinds
  `variableBudgetPayees`, `budgetPoolPayees` (finance backup) and
  `assignmentInbox` (not backed up, a to-do list); no schema change. *Tests:*
  `BookingRuleTests`, `payeesAreGroupedAndARuleCoversThePast`,
  `poolsTakeNewAndEarlierBookingsByRule`,
  `aRuleBelongsToOneVariableCostButPoolsMayShare`.
- **Fixed cost from a booking.** An expense offers "Add as fixed cost": the full
  fixed-cost form, prefilled from all payments to the same payee, which are
  linked; later imports assign new payments of that payee. *Storage:* link kind
  `fixedCostPayee`. *Test:*
  `aFixedCostFromABookingTakesTheSamePayeeAndAssignsNewImports`.
- **Variable costs as splits.** The booking form has "Direct assignment" for
  fixed cost and shopping item; variable costs sit in the split section, with
  the whole amount when there is only one. *Effect:* nothing counts twice; no
  storage change. *Test:* `oneCostTakesTheWholeAmountDirectlyAndSeveralAreSplits`.
- **PayPal account.** PayPal has its own account. The PayPal activity export is
  recognized in the bank import; PayPal payment e-mails book through the
  Shortcuts action. A checking debit to PayPal becomes a transfer once the
  matching PayPal payment exists, and its assignments move to the payment.
  PayPal bookings on the bank account are named after the real payee
  ("Netflix.com (PayPal)"). *Why:* the owner chose a separate PayPal account.
  *Effect:* Lifify makes no PayPal requests; data only comes from files and
  e-mails. *Storage:* link kind `payPalPairing`. *Tests:*
  `aPayPalExportBooksPaymentsOnlyAndPairsTheBankDebit`,
  `aPayPalMailBooksOnThePayPalAccount`, `payPalBookingsTakeTheRealPayee`.
- **Imports fill in notice and manual bookings.** A bank import no longer books
  twice what a notice or a manual entry already booked. A matching row (same
  account, amount, day, and name or IBAN) fills in the existing booking, which
  keeps its ID, title, and all assignments. *Storage:* link kind
  `noticeBooking`. *Tests:* `anImportFillsInTheNoticeBookingAndKeepsItsAssignments`,
  `anImportFillsInABookingEnteredByHandAndKeepsItsTitle`.
- **Deep analysis of the depot.** The shares screen can break ETFs into their
  companies and show each company's share of the whole depot. Holdings files
  come from Xtrackers, VanEck, and iShares at most once a week, found by ISIN;
  other funds can be imported by hand. Entries below 0.5 % form "Other" in the
  chart. *Why:* to see what the depot really holds. *Effect:* only fund
  identifiers are sent; README names the sources. *Test:* `DepotLookThroughTests`.
- **Return scenario.** An optional switch lets ETFs grow in future periods at
  their own historic return (10 years, else 5, else 3 %). Future plan
  executions then buy at the expected price, and gains grow with the forecast.
  *Why:* flat prices understate a long-term ETF depot. *Effect:* off by
  default, and then every forecast stays as before. *Test:*
  `aForecastPurchaseGainsOnlyWhenThePriceMoves`.
- **Positions per period.** A position's details show value, quantity, and lots
  as of the selected period's last day; future periods add each expected plan
  purchase as a forecast. Each lot shows its gain or loss. In the running period
  the depot is valued today, without plan buys still ahead. A savings plan for
  a fund not yet held gets an empty position, so the forecast shows it.
  *Tests:* `LotGainTests`, `aNewPlanGetsAnEmptyPositionThatTheForecastFills`.
- **Rebalancing.** Depot, Rebalancing sets a target share per position and shows
  the amount to buy or sell from a gap of five points; "Use today's split"
  fills the targets. Pure hint, nothing is traded. *Storage:* link kind
  `rebalanceTarget`. *Tests:* `RebalancingTests`,
  `todaysSplitAddsUpToExactlyOneHundredPercent`.
- **Dividends and interest forecast.** Income lists received and expected
  dividends. Two optional switches count expected dividends and the monthly
  interest on the depot's cash account as planned income. *Effect:* off, nothing
  changes. Both settings are in the backup. *Test:* `CashInterestTests`.
- **Trade Republic corrections.** Saveback is cashback income, not a purchase
  (`SavebackRepair` rewrites old bookings). The live balance is pinned at the
  moment of reading, not at midnight. A repeated statement keeps refund links,
  assignments, splits, icons, and transfers of its rebuilt bookings. Knock-outs
  are derivatives, not trades of their underlying, and are valued from the
  underlying's price. An IPO allocation is a buy at the IPO price. *Why:* wrong
  balances and a false Anthropic trade. *Storage:* link kind `derivativeTerms`.
  *Tests:* `SavebackRepairTests`, `LiveBalancePinTests`,
  `aRepeatedStatementKeepsRefundLinksAssignmentsAndSplits`,
  `aRebuiltStatementKeepsADebitThatBecameATransfer`, `DerivativeAndIPOTests`,
  `knockOutTermsSurviveAFinanceBackup`.
- **Face ID for Finance.** The Finance tab unlocks with Face ID or the passcode
  and locks when the app goes to the background; on by default. A second switch
  decides whether widgets may show amounts. *Why:* financial data stays private
  on an unlocked phone. *Effect:* while locked, finance screens are not built.
- **Weekly automatic backup.** Data, Automatic backup writes a full backup
  into a chosen folder (for example iCloud Drive) when the last one is a week
  old, and keeps the four newest. *Why:* protection without remembering to
  export. *Storage:* device keys `lifify.autoBackup.*`, deliberately not in the
  backup. *Tests:* `AutoBackupTests`.
- **Training.** Each exercise suggests the next weight (progressive overload).
  A past workout can be added afterwards and counts like a finished one. Plans
  can be duplicated and are sorted by name. With several plans on one weekly
  event, each is due once a week. A finished training always checks its
  challenge, moves its event to the real time, and on a day without a slot
  creates a copy of its linked series with title and place. *Tests:*
  `aWorkoutAddedAfterwardsMovesItsEventAndChecksThatDay`,
  `aCopySharesNoIDsButKeepsTheContent`,
  `threePlansOnThreeWeeklyEventsShowEachPlanOnce`,
  `aTrainingOnAnUnplannedDayStillChecksItsChallenge`,
  `aComingSeriesCountsAndAPlainCopyIsReplacedOnce`.
- **Siri, Shortcuts, and background booking.** New actions check off a
  challenge, log a meal, and read the remaining budget. A bank notice from
  Shortcuts books in the background without opening the app.
- **Monthly review, subscriptions, and warnings.** A period review compares
  the last finished period with earlier ones per category. Repeated payments
  are suggested as fixed costs. Notifications warn when a budget reaches 80 %
  or 100 % and when a fixed cost is charged above its plan. *Storage:* link
  kind `priceIncreaseNotice`. *Test:* `aPricierFixedCostChargeWarnsOncePerNewPrice`.
- **Importing older months.** An import from Settings books rows older than the
  account's first booking directly and moves the opening balance back. *Test:*
  `ImportBackfillTests`.
- **Profile.** The user settings are a profile with photo, rank, level,
  statistics, and the highest badges.
- **Calendar and Home.** Past days show only challenges that were done. Rows
  share one layout with icon, coins, and streak; daily challenges sit in a
  folded "Daily" tile; done rows fade. The level shows next to the greeting. A
  shared three-ring loader and a start screen replace the system spinners.
  *Tests:* `pastDaysOnlyShowDoneChallengesWhileTodayShowsAllDue`,
  `aCheckOffOnAnUnplannedDayStillShowsOnThatDay`.
- **Challenge fixes.** A streak at 0 spends no freeze; stale pins no longer
  block pinning; suggestions can be dismissed; new challenges land in a chosen
  reminders list (To-Do by default); late check-offs book coins on their own
  day; stale abstinence notices are removed. *Tests:*
  `aZeroStreakSpendsNoFreeze`, `ChallengePinPruneTests`,
  `RecommendationRejectionTests`, `ReminderListChoiceTests`,
  `aLateCheckOffBooksItsCoinsOnItsOwnDay`,
  `plannedAbstinenceNoticesBelongOnlyToRunningChallenges`.
- **Developer mode keeps real coins.** Coins, check-offs, and purchases made on
  a simulated day are undone on the real day. "Clear wallet" deletes all coin
  bookings after a confirmation. *Test:*
  `clearingTheWalletRemovesBookingsButKeepsCheckOffs`.
- **Meals.** Favorites and recent meals are entered again with one tap. At
  20:00 the calorie challenge reports the day against the goal.
- **Database and tests.** Schema V4 removes the duplicate `ChallengeItem.groupID`
  after copying its group into `groupIDsRaw`; a 0.5.5 store is a test fixture.
  The database path is pinned to the app's folder, so SwiftData no longer uses a
  copy in the App Group. Calendar access goes through `CalendarGateway`, so
  tests cover event rewrites. `MoneyReferenceTests` pins the money paths.
- **Faster screens.** The depot and the challenge board calculate through
  screen models (depot 1.9 → 0.5 s). Finance is built only while its tab is
  open. The finance summary recalculates after editing a plan row. Savings
  plans no longer save on every open.
- **Look and style.** All forms, lists, share rows, and widgets use the chosen
  style. Achievements shows a trophy and Health a heart with a pulse line,
  also in Settings. Selected chips use a light tint.
- **Finance in past periods.** A period that ended before today shows no
  forecast section, only "Applied" on the shopping list, and its closing
  balance without "(forecast)". *Test:* `onlyAPeriodThatEndedBeforeTodayIsPast`.
- **Smaller changes.** Home's budget says "Verbleibend" instead of "Offen". The
  challenge history shows no streak. Finance settings have a clearer order.
  Variable costs can have an icon, and bookings show it. The unused import
  question "Is this a transfer?" is removed. The retired `workoutAPIKey` is
  deleted at launch (`theRetiredExerciseKeyIsDeletedAtLaunch`). Documentation
  lives in Documentation, one file per area; CLAUDE.md holds the rules.

## Deutsch

### Überblick

Version 0.6.0 macht aus den Challenges ein Erfolgssystem mit Leveln, Rängen,
Meilensteinen und Abzeichen; bindet Apple Health und Schritte an; bringt ein
Widget in drei Größen und eine Live-Aktivität fürs Training; ordnet Buchungen
per Regeln automatisch zu; ergänzt ein PayPal-Konto; erweitert das Depot um
Tiefenanalyse, Renditeszenario, Rebalancing und Dividenden; und startet
deutlich schneller. Dazu kommen viele kleinere Korrekturen und Verbesserungen.
Die Liste unten reicht von der größten zur kleinsten Änderung. Jeder Eintrag
sagt, was sich geändert hat, warum und was es bewirkt; Änderungen an Speicher
oder Backup nennen ihre Migration und ihren Test.

### Alle Änderungen

- **Erfolge mit XP, Leveln und Edelstein-Rängen.** Jeder Haken bringt XP:
  Grund-Coins der Schwierigkeit (sehr leicht bis sehr schwer, Vorschlag
  5/10/25/50/100 Coins) mal Faktor 0,4–0,9, so bleiben die Coins über den XP.
  Jeder weitere Haken einer wiederkehrenden Challenge bringt 2 % weniger, bis
  30 %. Schritt- und Kalorientage, Abstinenztage und Meilensteine bringen auch
  XP. Level n braucht 20 × (n − 1)^1,6 XP. Ränge sind Bronze, Silber, Gold,
  Platin, Smaragd, Saphir, Rubin, Diamant und Legende, je mit Stufen IV bis I,
  eigener Farbe und eigenem Symbol. Neue Level zahlen 5 Coins, ein neuer Rang
  100–5.000 extra; Level vor dem ersten Start zahlen nichts. Jede Woche bringt
  ein Zehntel der Challenges (mindestens eine) doppelte XP. Level, Ränge und
  Meilensteinstufen melden sich per Mitteilung. *Warum:* Challenges sollen sich
  wie Fortschritt anfühlen, wie Ränge in Spielen. *Auswirkung:* XP werden aus
  allen Haken gezählt, also muss nichts eingetragen werden und das Level folgt
  jeder Änderung sofort; gezahlte Coins bleiben. *Speicher:* Link-Arten
  `challengeDifficulty`, `levelRewarded`, `weeklyBonus` im Challenge-Backup,
  keine Schemaänderung. *Tests:* `ProgressionTests`,
  `xpFollowCoinsAndDifficultyAndFallForRepeats`,
  `aTenthOfTheChallengesEarnsDoubleXPEachWeek`, `aRankLevelAnnouncesTheRank`.
- **Meilensteine.** Stufenleitern, die XP und Coins einmal zahlen und erreicht
  bleiben, sortiert nach Allgemein, Finanzen und Gesundheit. Eingebaut:
  abgehakte Challenges, längste Streak, Trainings, Depotwert, Notgroschen
  (Saldo gewählter Konten), Schritte gesamt, Schritte im Monat und im Jahr und
  je eine Leiter pro wiederkehrender Challenge. Eigene Meilensteine haben Name,
  Einheit, Stufen und einen von Hand geänderten Wert und können mehr XP oder
  mehr Coins bringen. Jeder Meilenstein hat eine Schwierigkeit (leicht ×1,
  mittel ×1,5, schwer ×2, änderbar). Abstinenz-Challenges sind Meilensteine mit
  demselben Formular. Monats- und Jahresleitern beginnen jeden Zeitraum neu.
  *Warum:* langfristige Ziele neben den täglichen Challenges. *Auswirkung:*
  Eingebaute erscheinen, sobald ihre Daten existieren, und lassen sich
  ausblenden, nicht löschen. *Speicher:* Link-Arten `milestoneLadders`,
  `milestoneReached` mit optionalen Feldern; Einstellungen
  `lifify.milestoneMultiplier.*`, gesichert, wenn gesetzt; Migration
  `stepsRefresh.v1` entfernt Marken von Schritten, die im laufenden Zeitraum
  nicht gegangen wurden. *Tests:* `builtInsAppearWhenTheirDataExistsAndStayHidden`,
  `anOwnMilestoneFillsFromItsValueAndDifficultyScalesRewards`,
  `refreshingStepsStartAgainEachMonthAndPayAFifth`,
  `anEmergencyFundCountsChosenAccountsAndAChallengeLadderCountsItsChecks`.
- **Lauf- und Depotabzeichen.** 25 Laufabzeichen nach Orten und Strecken, etwa
  so lang wie ihre Schritte (Manhattan bis zum Mond), und 15 Depotabzeichen von
  10.000 € (gebrauchter Kleinwagen) bis 1 Million (Millionär). Jedes ist eine
  runde Medaille, in der Stilfarbe gefüllt, sobald erreicht; ein Abzeichen, das
  bei offener App erreicht wird, erscheint groß über der App. Profil und
  Gesundheit › Schritte zeigen das höchste. *Warum:* Der Eigentümer wollte
  Abzeichen statt nackter Zahlen und hat sie ausgesucht. *Speicher:* Link-Art
  `stepBadges`; die Migrationen `stepBadges.v1` und `depotBadges.v1` stellen
  gespeicherte Leitern einmal auf die Abzeichenstufen um und behalten jede
  erreichte Stufe. *Tests:* `aBadgeStaysWhenTheMonthStartsAgain`,
  `oldStepLaddersMoveOnceToTheBadgeSteps`,
  `theDepotLadderFollowsItsBadgesAndKeepsReachedSteps`,
  `earnedWalkingBadgesSurviveAChallengeBackup`,
  `newDepotAndWalkingBadgesQueueOneAfterTheOther`.
- **Tab Erfolge.** Der Tab und seine Einstellungen heißen Erfolge, mit einer
  Trophäe als Symbol. Oben ein Kapselschalter „Challenges | Meilensteine“,
  darunter die Levelkarte mit dem Wochenbonus. Alle Challenges und Gruppen
  stehen zusammen; der Verlauf ist eine Link-Kachel und sieht aus wie
  Challenge-Karten. Das Plus-Menü bietet Challenge (Sport, andere), Meilenstein
  (Abstinenz, anderer) und Gruppe. Erinnerungsvorschläge liegen eingeklappt
  oben im Formular einer neuen Challenge. *Warum:* ein Ort für alles, was XP
  bringt.
- **Widget in drei Größen und Live-Aktivität fürs Training.** Ein Widget
  „Lifify“ in klein (Level, Coins, Budgetring), mittel (dazu Levelbalken und
  drei heutige Challenges) und groß (dazu nächstes Training, Schritte, sechs
  Challenges, Depot), dazu drei Sperrbildschirm-Widgets. Challenges lassen
  sich im Widget abhaken; die App bucht den Tipp mit allen Regeln beim nächsten
  Start. Ein laufendes Training zeigt Plan, Übung, Satz, Zeit, Pausentimer und
  das Übungsbild auf dem Sperrbildschirm und in der Dynamic Island. *Warum:*
  wichtige Werte ohne die App zu öffnen. *Auswirkung:* Widgets lesen einen
  Schnappschuss, den die App in die App Group schreibt; die Datenbank bleibt im
  App-Ordner, und Finanzbeträge bleiben bei aktiver Finanzsperre draußen.
  *Speicher:* `WidgetSnapshot` mit optionalem `level`; keine
  Datenbankänderung. *Tests:* `theSnapshotCarriesTheLevelAndOldSnapshotsStillRead`,
  `theStateNamesTheOpenExerciseAndItsPictureFile`.
- **Apple Health und Schritte.** Ein optionaler Schalter verbindet Apple
  Health. Lifify liest Gewicht (es aktualisiert das Kalorienziel) und Schritte
  und schreibt beendete Trainings. Training hat einen Bereich Schritte mit
  heute, Schnitt über 7 und 30 Tage, bestem Tag und einem Diagramm nach Stunde,
  Woche oder Monat, das zurückblättert. Home zeigt Schritte und geplante
  Trainings des gewählten Tags, der Woche oder des Monats. Lifify verfolgt die
  Schritte im Hintergrund etwa stündlich und gibt sie ans Widget. *Warum:*
  Körperdaten und Training sollen nicht doppelt geführt werden. *Auswirkung:*
  Ohne Erlaubnis funktioniert alles wie bisher. *Test:*
  `theDayViewFillsAllHoursAndStaysSilentUntilAllowed`.
- **Tägliches Schrittziel als Challenge.** Ein Schrittziel in der Einrichtung
  und unter Einstellungen › Gesundheit wird zu einer automatischen täglichen
  Challenge mit 20 Coins, Streak und Freezes. Sie hakt sich selbst ab, wenn
  Apple Health das Ziel meldet, bucht verpasste Tage nach und meldet um 20:00
  die fehlenden Schritte. Sie ist weder von Hand abhakbar noch löschbar; ihr
  Schalter liegt in den Einstellungen. *Test:* `onlyManualChallengesCanBeDeleted`.
- **Schnellerer Start.** Der Kursverlauf aller Positionen lag in einem 10 MB
  großen UserDefaults-Eintrag (497 Verläufe für 33 Positionen); jetzt liegt er
  in einer Datei pro Position und wird nur bei Bedarf gelesen. Datumsschlüssel
  bauen nicht mehr bei jedem Aufruf einen Formatter, die Kursumrechnung läuft
  im Hintergrund, Home berechnet Budget und Hinweise einmal pro Datenstand, und
  neue Kurse werden in einem Speichervorgang geschrieben statt einmal pro
  Position. *Warum:* Der erste Start war langsam. *Auswirkung:* Mit den Daten
  des Eigentümers war der Hauptthread in den ersten 20 s im Simulator vorher
  19,4 s und nachher 2,4 s blockiert, auf dem iPhone vorher etwa 19 s und
  nachher 3 s. *Migration:* `LegacyDataMigration.tidyPriceHistory` verschiebt
  den alten Eintrag einmal und löscht ihn; Verläufe gelöschter Positionen
  werden entfernt. Die Kursdateien sind ein Cache und nicht im Backup. *Tests:*
  `theOldEntryMovesOnlyForExistingPositionsAndIsDeleted`,
  `historiesOfDeletedPositionsAreRemoved`,
  `dayAndMonthKeysMatchTheFormerFormatterAcrossAYear`. `LaunchTrace` schreibt
  die Zeiten jedes Starts zum Vergleich nach `Library/Caches/launch-trace.log`.
- **Automatische Zuordnungsregeln.** Variable Kosten und Budgetpools können
  IBANs und Empfängernamen führen, getippt oder aus einer Liste früherer
  Empfänger mit Anzahl und Summe gewählt. Beim Speichern wird jede frühere freie
  Ausgabe zugeordnet, die passt; Bankimport und Mitteilungen ordnen neue zu,
  auf jedem Konto. Eine Regel gehört zu einer variablen Kostenart; Pools dürfen
  Regeln teilen. Nach einem Import und beim Öffnen nach Mitteilungen listet ein
  Prüfblatt die automatischen Zuordnungen mit Auswahl für Fixkosten, variable
  Kosten und Pool. Die Details einer Kostenart oder eines Pools haben ein Plus
  zum Hinzufügen von Hand und Wischgesten zum Lösen oder Bearbeiten. *Warum:*
  Der Eigentümer ordnete dieselben Empfänger immer wieder zu. *Speicher:*
  Link-Arten `variableBudgetPayees`, `budgetPoolPayees` (Finanz-Backup) und
  `assignmentInbox` (nicht gesichert, eine Aufgabenliste); keine
  Schemaänderung. *Tests:* `BookingRuleTests`,
  `payeesAreGroupedAndARuleCoversThePast`, `poolsTakeNewAndEarlierBookingsByRule`,
  `aRuleBelongsToOneVariableCostButPoolsMayShare`.
- **Fixkosten aus einer Buchung.** Eine Ausgabe bietet „Als Fixkosten
  hinzufügen“: das volle Fixkostenformular, vorbefüllt aus allen Zahlungen an
  denselben Empfänger, die verknüpft werden; spätere Importe ordnen neue
  Zahlungen dieses Empfängers zu. *Speicher:* Link-Art `fixedCostPayee`.
  *Test:* `aFixedCostFromABookingTakesTheSamePayeeAndAssignsNewImports`.
- **Variable Kosten als Aufteilung.** Das Buchungsformular hat „Direkte
  Zuordnung“ für Fixkosten und Einkaufsartikel; variable Kosten stehen bei der
  Aufteilung, mit dem ganzen Betrag, wenn es nur eine ist. *Auswirkung:* Nichts
  zählt doppelt; keine Speicheränderung. *Test:*
  `oneCostTakesTheWholeAmountDirectlyAndSeveralAreSplits`.
- **PayPal-Konto.** PayPal hat ein eigenes Konto. Der PayPal-Aktivitätsexport
  wird im Bankimport erkannt; PayPal-Zahlungsmails buchen über die
  Kurzbefehl-Aktion. Eine Girokonto-Abbuchung an PayPal wird zur Umbuchung,
  sobald die passende PayPal-Zahlung existiert, und ihre Zuordnungen wandern
  zur Zahlung. PayPal-Buchungen auf dem Bankkonto heißen nach dem echten
  Empfänger („Netflix.com (PayPal)“). *Warum:* Der Eigentümer wollte ein
  eigenes PayPal-Konto. *Auswirkung:* Lifify stellt keine Anfragen an PayPal;
  Daten kommen nur aus Dateien und Mails. *Speicher:* Link-Art
  `payPalPairing`. *Tests:* `aPayPalExportBooksPaymentsOnlyAndPairsTheBankDebit`,
  `aPayPalMailBooksOnThePayPalAccount`, `payPalBookingsTakeTheRealPayee`.
- **Importe ergänzen Mitteilungs- und Handbuchungen.** Ein Bankimport bucht
  nicht mehr doppelt, was eine Mitteilung oder ein Eintrag von Hand schon
  gebucht hat. Eine passende Zeile (gleiches Konto, Betrag, Tag und Name oder
  IBAN) ergänzt die bestehende Buchung; ID, Titel und alle Zuordnungen bleiben.
  *Speicher:* Link-Art `noticeBooking`. *Tests:*
  `anImportFillsInTheNoticeBookingAndKeepsItsAssignments`,
  `anImportFillsInABookingEnteredByHandAndKeepsItsTitle`.
- **Tiefenanalyse des Depots.** Die Anteilsansicht kann ETFs in ihre Firmen
  zerlegen und den Anteil jeder Firma am ganzen Depot zeigen. Bestandslisten
  kommen höchstens wöchentlich von Xtrackers, VanEck und iShares, gefunden über
  die ISIN; andere Fonds lassen sich von Hand importieren. Einträge unter
  0,5 % bilden im Diagramm „Sonstige“. *Warum:* sehen, was im Depot wirklich
  steckt. *Auswirkung:* Es werden nur Fondskennungen gesendet; die README nennt
  die Quellen. *Test:* `DepotLookThroughTests`.
- **Renditeszenario.** Ein optionaler Schalter lässt ETFs in künftigen
  Zeiträumen mit ihrer eigenen historischen Rendite wachsen (10 Jahre, sonst 5,
  sonst 3 %). Künftige Sparplan-Ausführungen kaufen dann zum erwarteten Kurs,
  und Gewinne wachsen mit der Prognose. *Warum:* Flache Kurse unterschätzen ein
  langfristiges ETF-Depot. *Auswirkung:* Standardmäßig aus, dann bleibt jede
  Prognose wie bisher. *Test:* `aForecastPurchaseGainsOnlyWhenThePriceMoves`.
- **Positionen je Zeitraum.** Die Details einer Position zeigen Wert, Stückzahl
  und Kaufposten zum letzten Tag des gewählten Zeitraums; künftige Zeiträume
  ergänzen jeden erwarteten Sparplankauf als Prognose. Jeder Kaufposten zeigt
  Gewinn oder Verlust. Im laufenden Zeitraum wird das Depot zu heute bewertet,
  ohne noch ausstehende Sparplankäufe. Ein Sparplan für einen noch nicht
  gehaltenen Fonds bekommt eine leere Position, damit die Prognose ihn zeigt.
  *Tests:* `LotGainTests`, `aNewPlanGetsAnEmptyPositionThatTheForecastFills`.
- **Rebalancing.** Depot › Rebalancing legt einen Zielanteil pro Position fest
  und zeigt ab fünf Prozentpunkten Abstand den Betrag zum Kaufen oder
  Verkaufen; „Heutige Aufteilung übernehmen“ füllt die Ziele. Reiner Hinweis,
  es wird nichts gehandelt. *Speicher:* Link-Art `rebalanceTarget`. *Tests:*
  `RebalancingTests`, `todaysSplitAddsUpToExactlyOneHundredPercent`.
- **Dividenden und Zinsprognose.** Einnahmen listen erhaltene und erwartete
  Dividenden. Zwei optionale Schalter zählen erwartete Dividenden und die
  monatlichen Zinsen auf dem Verrechnungskonto des Depots als geplante
  Einnahmen. *Auswirkung:* Aus ändert sich nichts. Beide Einstellungen sind im
  Backup. *Test:* `CashInterestTests`.
- **Trade-Republic-Korrekturen.** Saveback ist Cashback-Einnahme, kein Kauf
  (`SavebackRepair` schreibt alte Buchungen um). Der Live-Saldo wird zum
  Zeitpunkt des Lesens festgehalten, nicht um Mitternacht. Ein wiederholter
  Kontoauszug behält Erstattungslinks, Zuordnungen, Aufteilungen, Symbole und
  Umbuchungen seiner neu aufgebauten Buchungen. Knock-outs sind Derivate, keine
  Trades ihres Basiswerts, und werden aus dessen Kurs bewertet. Eine
  IPO-Zuteilung ist ein Kauf zum Ausgabepreis. *Warum:* falsche Salden und ein
  falscher Anthropic-Trade. *Speicher:* Link-Art `derivativeTerms`. *Tests:*
  `SavebackRepairTests`, `LiveBalancePinTests`,
  `aRepeatedStatementKeepsRefundLinksAssignmentsAndSplits`,
  `aRebuiltStatementKeepsADebitThatBecameATransfer`, `DerivativeAndIPOTests`,
  `knockOutTermsSurviveAFinanceBackup`.
- **Face ID für Finanzen.** Der Tab Finanzen entsperrt mit Face ID oder Code
  und sperrt, sobald die App in den Hintergrund geht; standardmäßig an. Ein
  zweiter Schalter entscheidet, ob Widgets Beträge zeigen dürfen. *Warum:*
  Finanzdaten bleiben auf einem entsperrten Handy privat. *Auswirkung:*
  Gesperrt werden die Finanz-Screens gar nicht erst aufgebaut.
- **Wöchentliches automatisches Backup.** Daten › Automatisches Backup schreibt
  ein volles Backup in einen gewählten Ordner (etwa iCloud Drive), wenn das
  letzte eine Woche alt ist, und behält die vier neuesten. *Warum:* Schutz,
  ohne ans Exportieren denken zu müssen. *Speicher:* Geräteschlüssel
  `lifify.autoBackup.*`, bewusst nicht im Backup. *Tests:* `AutoBackupTests`.
- **Training.** Jede Übung schlägt das nächste Gewicht vor (progressive
  Steigerung). Ein vergangenes Training lässt sich nachtragen und zählt wie ein
  beendetes. Pläne lassen sich duplizieren und sind nach Namen sortiert. Hängen
  mehrere Pläne an einem wöchentlichen Termin, ist jeder einmal pro Woche dran.
  Ein beendetes Training hakt immer seine Challenge ab, setzt seinen Termin auf
  die echte Zeit und legt an einem Tag ohne Slot eine Kopie seiner verknüpften
  Serie mit Titel und Ort an. *Tests:*
  `aWorkoutAddedAfterwardsMovesItsEventAndChecksThatDay`,
  `aCopySharesNoIDsButKeepsTheContent`,
  `threePlansOnThreeWeeklyEventsShowEachPlanOnce`,
  `aTrainingOnAnUnplannedDayStillChecksItsChallenge`,
  `aComingSeriesCountsAndAPlainCopyIsReplacedOnce`.
- **Siri, Kurzbefehle und Buchen im Hintergrund.** Neue Aktionen haken eine
  Challenge ab, tragen eine Mahlzeit ein und lesen das Restbudget vor. Eine
  Bankmitteilung aus Kurzbefehle bucht im Hintergrund, ohne die App zu öffnen.
- **Zeitraumsrückblick, Abos und Warnungen.** Ein Rückblick vergleicht den
  letzten abgeschlossenen Zeitraum je Kategorie mit früheren. Wiederkehrende
  Zahlungen werden als Fixkosten vorgeschlagen. Mitteilungen warnen, wenn ein
  Budget 80 % oder 100 % erreicht und wenn Fixkosten über dem Plan abgebucht
  werden. *Speicher:* Link-Art `priceIncreaseNotice`. *Test:*
  `aPricierFixedCostChargeWarnsOncePerNewPrice`.
- **Ältere Monate importieren.** Ein Import aus den Einstellungen bucht Zeilen
  vor der ersten Buchung eines Kontos direkt und verschiebt den Startsaldo
  zurück. *Test:* `ImportBackfillTests`.
- **Profil.** Die Benutzereinstellungen sind ein Profil mit Foto, Rang, Level,
  Statistik und den höchsten Abzeichen.
- **Kalender und Home.** Vergangene Tage zeigen nur erledigte Challenges.
  Zeilen teilen ein Layout mit Symbol, Coins und Streak; tägliche Challenges
  liegen in einer eingeklappten Kachel „Täglich“; erledigte Zeilen sind
  blasser. Das Level steht neben der Begrüßung. Ein gemeinsamer Lader mit drei
  Ringen und ein Startbildschirm ersetzen die System-Spinner. *Tests:*
  `pastDaysOnlyShowDoneChallengesWhileTodayShowsAllDue`,
  `aCheckOffOnAnUnplannedDayStillShowsOnThatDay`.
- **Challenge-Korrekturen.** Bei Streak 0 wird kein Freeze verbraucht; alte
  Pins blockieren das Anpinnen nicht mehr; Vorschläge lassen sich verwerfen;
  neue Challenges landen in einer gewählten Erinnerungsliste (standardmäßig
  To-Do); nachgetragene Haken buchen ihre Coins an ihrem eigenen Tag; veraltete
  Abstinenz-Mitteilungen werden entfernt. *Tests:* `aZeroStreakSpendsNoFreeze`,
  `ChallengePinPruneTests`, `RecommendationRejectionTests`,
  `ReminderListChoiceTests`, `aLateCheckOffBooksItsCoinsOnItsOwnDay`,
  `plannedAbstinenceNoticesBelongOnlyToRunningChallenges`.
- **Entwicklermodus behält echte Coins.** Coins, Haken und Käufe an einem
  simulierten Tag werden am echten Tag rückgängig gemacht. „Wallet leeren“
  löscht nach Rückfrage alle Coin-Buchungen. *Test:*
  `clearingTheWalletRemovesBookingsButKeepsCheckOffs`.
- **Mahlzeiten.** Favoriten und zuletzt gegessene Mahlzeiten lassen sich mit
  einem Tipp erneut eintragen. Um 20:00 meldet die Kalorien-Challenge den Tag
  gegen das Ziel.
- **Datenbank und Tests.** Schema V4 entfernt das doppelte
  `ChallengeItem.groupID`, nachdem seine Gruppe nach `groupIDsRaw` kopiert ist;
  ein Store von 0.5.5 ist Test-Fixture. Der Datenbankpfad ist auf den
  App-Ordner festgelegt, damit SwiftData keine Kopie in der App Group nutzt.
  Der Kalenderzugriff läuft über `CalendarGateway`, so decken Tests das
  Umschreiben von Terminen ab. `MoneyReferenceTests` sichert die Geldpfade ab.
- **Schnellere Screens.** Depot und Challenge-Übersicht rechnen über
  Screen-Modelle (Depot 1,9 → 0,5 s). Finanzen wird nur aufgebaut, solange sein
  Tab offen ist. Die Finanzübersicht rechnet nach dem Bearbeiten einer
  Planzeile neu. Sparpläne speichern nicht mehr bei jedem Öffnen.
- **Aussehen und Stil.** Alle Formulare, Listen, Anteilszeilen und Widgets
  nutzen den gewählten Stil. Erfolge zeigt eine Trophäe und Gesundheit ein Herz
  mit Pulslinie, auch in den Einstellungen. Gewählte Chips nutzen einen hellen
  Farbton.
- **Finanzen in vergangenen Zeiträumen.** Ein Zeitraum, der vor heute endete,
  zeigt keinen Prognosebereich, beim Einkaufszettel nur „Angewendet“ und den
  Endsaldo ohne „(Prognose)“. *Test:* `onlyAPeriodThatEndedBeforeTodayIsPast`.
- **Kleinere Änderungen.** Das Budget auf Home sagt „Verbleibend“ statt
  „Offen“. Der Challenge-Verlauf zeigt keine Streak. Die Finanzeinstellungen
  haben eine klarere Reihenfolge. Variable Kosten können ein Symbol haben, und
  Buchungen zeigen es. Die ungenutzte Importfrage „Ist das eine Umbuchung?“ ist
  entfernt. Der ausgediente `workoutAPIKey` wird beim Start gelöscht
  (`theRetiredExerciseKeyIsDeletedAtLaunch`). Die Dokumentation liegt in
  Documentation, eine Datei pro Bereich; CLAUDE.md enthält die Regeln.
