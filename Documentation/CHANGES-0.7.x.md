# Changes in 0.7.x

[English](#english) · [Deutsch](#deutsch)

## English

### 0.7.2

#### Overview

Version 0.7.2 reads the meals from Yummai: when the app opens, the nutrition diary is loaded and the meals of Lifify follow it. The camera and AI capture of meals are gone. Lifify also gets the logic of the connection to Ultron: an encrypted state file, the entries Ultron leaves behind, and a notice with undo. The settings page is built in: the gear in the tab bar (no label) → "Settings" → "Data" → "Ultron", directly below "Automatic backup".

#### All changes

- **The rest tone plays without a notification.** The end of a rest no longer
  sends a notification. While a training is open, Lifify holds an audio
  session (category playback that mixes with other audio) with a silent
  loop; the `audio` background mode keeps the app running with the screen
  locked, and the chosen tone starts at the exact time through the audio
  hardware (`RestAudio`, `RestAudioTiming`, LififyHealth). It plays over the
  mute switch, over Bluetooth, and over music, which is ducked only for the
  tone. `RestTimerAlert`, its notification texts, and the foreground flag in
  `NotificationCenterDelegate` are gone. *Why:* a pop-up for every rest was not
  wanted. *Effect:* one tone per rest, also in the open app. *Side effects:*
  the silent loop costs some battery during a training; after an interruption
  (call, Siri) the loop restarts, and if iOS stops it, only the open app sounds
  the tone; a tone more than 3 s late is skipped. *Storage and backup:* none
  (the tone choice `restChimeSoundID` is unchanged). *Tests:* `TimedRewardTests`
  (timing, late tone, silent WAV file). The audio session itself is not
  covered by a test.
- **The exercise search suggests exercises from existing plans.** A "Suggested" section on top lists the exercises of the other plans (also custom ones), most used first, then alphabetical, so they can be added quickly to a new plan or a running training. Exercises already in the plan or training are left out, and the section is hidden while a search is typed. *Storage and backup:* none. *Tests:* `ExerciseSuggestionsTests` (order, exclusion, custom exercises, limit).
- **A running training can be changed for this one training.** Exercises can
  be reordered by dragging, removed, and added from the exercise search; the
  plan stays as it is (`WorkoutSessionEditing`). An added exercise starts with
  3 sets of 8 reps and a 90 s rest. *Storage and backup:* none. *Tests:*
  `WorkoutSessionEditingTests` (set ids kept, default sets, Live Activity
  follows the order, plan untouched).
- **New rule for a heavier weight; reps in reserve removed.** The weight goes up
  one step only when the last three sessions all had the same top weight and
  every target rep was reached on every set at that weight. After going down in
  weight, the count restarts at the new weight. One session that beat its
  targets, and the suggestion to go back to the usual weight, are gone; the
  deload after three stalled sessions stays. Reps in reserve are no longer
  asked for or used; the stored field is only read for old data. This replaces
  the 0.7.1 entries on the weight suggestion and on reps in reserve. *Why:*
  one good session or one lighter session should not move the weight.
  *Storage and backup:* none beyond the read-only legacy field `repsInReserve`
  (older files still decode). *Tests:* `ProgressiveOverloadTests`,
  `WorkoutStartWeightTests`.
- **The salary period follows the real payment.** A period starts on the day
  the salary was really booked, no longer only on the planned day (for example
  "last bank day"). Why: salary that arrives a day early or late left the
  period boundary wrong. Effect: finance periods, Home budget, and the first
  period of a bank import use the same rule (`SalaryPaydays`, LififyFinance).
  - Only an income booking assigned to the primary income counts (sender IBAN
    at import, or by hand). Refunds, bookings in the future, and unassigned
    bookings do not move anything.
  - The booking must lie within 10 days before or after the planned day
    (smaller where planned days are closer). Only the first such booking per
    planned day counts, so a bonus after the salary changes nothing. Known
    limit: an assigned payment *before* the salary starts the period.
  - Without a real booking (not synced yet, only a forecast) the planned day
    holds.
  - Past periods follow too, so old periods move once: bookings between the
    planned and the real day change period, and their closing balances shift.
    Periods stay free of gaps and overlaps (the one before ends the day before).
  - No stored data changes, so there is no migration. Tests: `SalaryPaydayTests`.
  - The Startsaldo of a period that starts today no longer contains the stored
    current-balance pin of a bank import. The pin is the stand at the end of its
    day and already holds that day's salary, so a period starting on the import
    day counted the salary twice (`cashBalanceBeforePeriod`). An opening balance
    dated on the start day still stays in. Tests: `PeriodStartDayTests`.
  - "Open" income is now counted per forecast. Before, all planned income was
    set against all booked income, so a booked salary hid every other forecast
    (for example insurance payouts or interest) and "Open" showed 0.00 €. Now a
    forecast is open until a booking is assigned to it, and the end balance
    follows the same rule (`incomeFigures`, `incomeStillToReceive`). Income that
    no forecast claims counts as booked only. Tests: `PeriodStartDayTests`.
  - The open amount of variable budgets is counted per budget. Before, all
    budgets were set against all spending together, so an overspent budget used
    up the remainder of another. Now each budget keeps its own remainder (50 €
    over on food no longer lowers the 150 € of leisure). Open amount and
    projected end balance follow the same rule, and expenses without a budget
    change nothing (`remainingVariableCents`, `remainingVariable`). Effect: the
    forecast is more cautious when a budget is overspent. Test: `PeriodStartDayTests`.
- **Meal favorites are gone from the app.** The quick-add chips above the meal
  list (favorites, recently eaten), the heart on each meal and in its menu, and
  the use of favorites by the Siri meal action are removed, with
  `MealFavorites.recent`, `contains`, `toggle`, `meal(from:)`, and their texts.
  *Why:* a meal is just an entry per day. *Effect:* Siri logs a meal with the
  name and calories it is given. The stored favorites (`StoredMealFavorite`)
  stay unused in the database and in backups, so no migration is needed and old
  stores and backups still open; the backup round trip keeps its test
  (`favoritesSurviveAHealthBackup`).

- **Meals come from Yummai.** With a Yummai key stored in the Keychain, the
  app loads the Yummai nutrition diary when it opens (`YummaiSync`,
  `YummaiClient`, LififyHealth) and keeps Lifify's meals in line with it.
  - The call follows the Yummai nutrition API guide: `GET` with the period
    `from` and `to`, the key only in the `Authorization: Bearer` header, never
    in the URL, in code, in a backup, or in a log. Only status 200 counts; the
    other codes (400, 401, 429, 500) end the sync and change nothing.
  - The first start day is the day after the last older meal, but not after
    today and not more than 93 days back. It is stored, and nothing before it
    is ever loaded, so older meals (also those from photos) stay as they are.
  - On each opening the app loads from six days before the last successful
    sync to today, in blocks of at most 93 days that follow each other, so a
    long pause leaves no gap.
  - A loaded period replaces only the Yummai meals inside it: a meal deleted in
    Yummai disappears, a changed one is updated, and a second call adds no
    duplicate (the match is the Yummai id). Meals entered by hand or by photo
    are never touched. An answer with `truncated` true is never applied; the
    block is halved and loaded again.
  - A Yummai meal is read-only in Lifify (no edit, no delete). A meal deleted
    in Yummai after the six-day window stays in Lifify.
  - After a change the calorie challenge and the day rewards are settled
    again; day totals and the widgets follow.
  - Storage: `StoredMeal` gets the optional `yummaiID` (schema V11, lightweight
    stage from V10, the old `StoredMeal` is frozen in `LififySchemaV3`);
    `MealRecord` carries it in the backup as an optional field, and the new
    source `yummai` reads back. Tests: `YummaiSyncTests` (deleted meal
    disappears, manual meal stays, no duplicate, error changes nothing, long
    pause without a gap), `YummaiClientTests`, and `YummaiStorageTests` (a
    store written with the 0.7.1 schema opens and keeps its meals; backup
    round trip). The start day and the last sync belong to the device and are
    not part of a backup.
  - The key field is in Settings → Health.

- **Meal photos and the Gemini reading are gone.** Meals now come from Yummai,
  from a barcode, or by hand. Removed: the photo and library buttons of the
  nutrition board, the photo review in the meal editor (feedback field, "Review
  photo", "Correct"), the Gemini service with its prompt (`MealRecognition`),
  the Gemini key and the "save new photos to the library" switch under Settings,
  Health, and their texts in German and English. The Gemini request and its
  Google address leave the app and the README. Older meals stay as they are:
  `photoName`, `note`, and `correction` remain in the model, the database, and
  backups, and a photo meal can still be changed and deleted (its photo file goes
  with it). Kept on purpose: `CameraCapture` and `MealPhotoFit` (the profile
  photo uses them), the camera permission (profile photo and barcode; its text
  no longer names meals), and the barcode scanner. A Gemini key already in the
  Keychain stays there unused. Tests: `ManualMealTests` (add, change, delete by
  hand, fast-food refund, old photo meal keeps its fields and stays editable).

- **Encrypted files for Ultron.** `LififyCore` can now seal and
  open the files Lifify and Ultron will share through iCloud Drive (no server).
  Nothing is written or read yet; no screen uses it. The code is 26 characters
  (`UltronCode`, shown as `ABCDE-FGHJK-LMNPQ-RSTUV-WXYZ2-3`); the key is SHA-256
  over `lifify-ultron-1:` and the code; the method is ChaCha20-Poly1305 from
  CryptoKit, so the file is nonce, cipher text, and tag (`UltronBox`). The
  additional data is `state` for `Lifify.box` and `entry:<id>` for an entry, so a
  file cannot be passed off as another. `UltronState` and `UltronEntry` carry the
  JSON of the build guide; empty values are left out of the file and never
  written as null. Tests: `UltronBoxTests` (the reference bytes open, a wrong code
  or a wrong additional data fails, a changed byte is detected, the guide's
  example reads, seals, and opens without loss). No change to storage or backup.

- **The state for Ultron.** `UltronStateBuilder` turns the database
  into the content of `Lifify.box`: an overview, the areas the person switched on,
  the actions that are allowed, and the last results. Every area has its own
  switch; a switched-off area is missing from the file. Nothing is written to a
  file yet.
  - Never in the file: notes, IBANs (also inside titles, replaced by `[IBAN]`),
    the names of people (replaced by "Person 1", "Person 2", stable per name on
    this device, not in a backup), and the title of an abstinence challenge
    outside its own area.
  - Amounts are euros made from cents through `Decimal` (1,999,999 cents are
    exactly 19999.99). `amount` is what Ultron adds; a move between own accounts,
    a portfolio trade, and a balance correction carry `moved` instead. An expense
    split over several budgets has one row per share with the same id.
  - Areas: bookings (24 months), budgets, fixed costs, expected income, accounts,
    depot, shopping list, debts, shared expenses, challenges, challenge history,
    coins, training, meals, steps, abstinence, mood, and body. Accounts, depot,
    abstinence, mood, and body carry `ask`; the last three are `local`. Same
    names get a number ("Sparen", "Sparen (2)").
  - The overview holds only values of switched-on areas and no balances.
    `actions` lists only what is allowed and possible: nothing without the
    switch "Ultron may enter", booking actions only with an account.
  - New texts for the model and the questions to the person are in the language
    files (`ultron…`). Tests: `UltronStateTests`.

- **The Ultron page is sorted by state, and the Yummai key moves to Health.**
  Before the code and the folder are set, the page shows only two steps: the
  code, then the folder. Once both are set it shows the status ("Connected",
  last write, errors), the notices, "Ultron may enter", and the areas in three
  groups (Finance, Challenges, Health), each with an "All off" button. There is
  no "All on", so one tap never releases more than the person chose. Code,
  folder, and "Disconnect" moved to a page "Connection" below the groups.
  - The Yummai key field is now in Settings → Health, in its own section. The
    key stays in the Keychain under the same name (`YummaiKey.account`), so a
    key stored before is found without a migration.
  - No storage or backup change. Tests: `UltronAreaGroupTests` (each area is in
    exactly one group, "All off" leaves other groups alone, setup state).

- **Lifify writes the state for Ultron.** With a code and
  a folder set, Lifify writes the encrypted file `Lifify.box` when the app goes to
  the background (with extra time from iOS and the steps from Apple Health when
  they are switched on), and after a booking made without the app on screen, at
  most every 30 seconds. The settings page is built in: the gear in the tab
  bar (no label) → "Settings" → "Data" → "Ultron", directly below "Automatic backup"; it uses
  `UltronSettings` (code, folder, one switch per area, "Ultron may enter",
  last write, last error, disconnect) and `UltronFolder` (the chosen folder as a
  bookmark, files written through a file coordinator like the automatic backup).
  - Everything is off at first: no area is switched on and Ultron may not enter.
    Without a code, a folder, or a switched-on area nothing is written.
  - The code lives in the Keychain on this device. Folder, switches, dates,
    person numbers, last results, and handled ids are device state and stay out of
    backups. "Disconnect" removes the code, the folder, `Lifify.box`, and the
    dates; the switches stay.
  - A short update in the background keeps the steps of the last full write. A
    missing folder is kept as the reason of the last failure.
  - Tests: `UltronWriterTests`.

- **Lifify takes entries from Ultron.** When the app
  comes to the foreground, Lifify checks the folder `Eingang` (`UltronInbox.run`)
  and carries out what Ultron left there: add, change, and delete a booking, add
  and check off a challenge, add and mark a shopping item, add and settle a debt.
  Then it writes `Lifify.box` again, so Ultron finds the result in `done`.
  - Per file, in the order of the names: a file that cannot be opened (wrong code
    or damaged) stays in the folder and is counted (`UltronSettings.unreadableEntries`).
    An id handled before only deletes the file. An entry older than 30 days is
    refused. The id is remembered before the change and the file is deleted after
    it, so a crash in between loses one entry but never books it twice.
  - Only what the person allowed: "Ultron may enter" and the area must be on, and
    the fields must be complete and typed (text up to 200 characters, amounts up
    to 10 million euros, days as `yyyy-MM-dd`). A refused entry changes nothing and
    gets a sentence in `done`. The sentences hold no names and no IBAN.
  - There is one booking logic: bookings go through `TransactionFormViewModel`
    like the form, a check-off through `SiriActions`, a new challenge through the
    new `ChallengeFieldsWriter`, which the challenge form uses for its plain fields,
    too. A new challenge gets the defaults of the form (no streak, medium
    difficulty, a milestone ladder when recurring) but no Apple reminder.
    "Person n" maps back to the real name; generated bookings (portfolio,
    interest, corrections) cannot be changed or deleted by Ultron.
  - Tests: `UltronInboxTests` (13: every action valid and invalid, a record that
    is gone, a double id, a crash between save and delete, too old, not allowed,
    an unreadable file).

- **Notice "Entered by Ultron" with undo.** Every entry
  Lifify takes from Ultron leaves one notice (`UltronNoticeStore`) that stays open
  until the person closes it; the last 20 are kept. A new booking, challenge,
  shopping item, or debt can be taken back with `undo`, which deletes the record
  the same way the lists do. A change, a check-off, or a mark has no undo. While
  the finance area is locked, `UltronNotice.text(locked:)` shows bookings and debts
  without the amount. The open notices stand at the top
  of the Ultron page, the newest first, each with its date, "Undo" (new records
  only), and an x to close it; if the record is already gone, the page says so.
  - The deletion of a challenge moved from the challenge list into
    `ChallengeDeletion`, so the list and the undo share it.
  - Tests: `UltronInboxTests` (the notice per entry, no amounts while locked, undo
    of all four new records, undo of a gone record, the limit of 20, deleting a
    challenge with its completions).
- **The check-off card lets you pick the day.** Before, a past day could only be
  checked from the calendar or the challenge board. Now the card of a new
  check-off (Home, board, calendar) has a day line: "Today", "Yesterday", and a
  date picker for any earlier day, without a limit back and never into the
  future. The title, coins, XP, and streak step follow the chosen day. Any day
  works, due or not; streak and coins count as on that day (the streak up to
  that day sets the multiplier), and a gap in the streak closes. Not offered for
  automatic challenges (steps, calories), sport with a linked training, and
  abstinence, nor when the tap would take a check-off back.
  - A day that already has a check-off cannot be chosen (no second payout, no
    silent undo), and a one-time challenge that is done on one day cannot be
    checked on another.
  - Fix: a check-off on an earlier day stored the used freezes only up to that
    day, so freezes of later days looked free again. They are now counted up to
    today (`ChallengeService.toggleCompletion`). A freeze that a closed gap no
    longer needs comes back by itself, because freezes are derived from the
    check-offs. Coins already paid on later days stay as paid.
  - The three copies of the question code (Home, board, calendar) became one
    `CheckOffRequest.make`; new rule `ChallengeFinish.dayChoice`.
  - No storage or backup change. Tests: `CheckOffAndDayTests` (free day, same
    day, one-time challenge, backdated check-off with stored freezes).

### 0.7.1

#### Overview

Version 0.7.1 rearranges the Home header and calendar (week strip, month grid, a setting for the opening mode), adds a confirmation before shop purchases and a refund for them in the Wallet, shows the muscle group in running workouts, rounds their exercise cards, asks before a workout is cancelled from the X, and suggests weights by one rule, offers the evening wrap-up from 20:00 to 03:00, shows the span of the depot's price times, spreads notifications one by one over the afternoon and evening, adds short animations across the app, books bought knock-outs as purchases, makes the rest timer heard over music and in the background, lets rewards be bought by time, keeps typed rebalancing targets, reloads depot prices on return, orders the next training by rested muscles, lets later levels take longer, prices the abstinence exception by the whole run, shows the result of derivative sales, asks for an import after bank notices, gives challenges a priority that orders the list, puts the shop's exceptions and streak freezes in collapsed sections with gradient reward colours, and reads the info bubbles in lines with bold key words.

#### All changes

- **Notifications arrive one by one, mostly in the afternoon.** Before, all
  open-challenge reminders ("Waiting for its check") were set for 20:00 and
  arrived together. One planner (`NoticeSchedule`, LififyCore) now places all
  pending notices together:
  - No notice arrives during the quiet hours. They default to 00:00 to 06:00
    and may cross midnight; a notice that would fall into them moves to their
    end or later.
  - Quiet hours and the hourly limit are adjustable in Settings > General >
    Notifications > "Quiet hours and pace": quiet from and until (full hours;
    equal values mean no quiet hours) and notices per hour (1 to 4, default 2).
    Changing a setting plans all pending notices again.
  - At least 60 / N minutes lie between two planned notices, and at most N
    within any 60 minutes (N is the notices-per-hour setting; by default 30
    minutes and two per hour), across all kinds (briefing, challenge reminders,
    streak warnings, bonuses, contract and birthday notices, review). Reaction
    notices do not count toward this limit.
  - Most come between 14:00 and 22:00; this window stays fixed. A notice
    wanted outside that span moves into it; only notices with a natural
    morning time (birthday, contract notice) may stay between 06:00 and 22:00.
  - A sport challenge linked to a calendar event reminds 15 minutes before the
    event start, to the minute. If that minute falls into the quiet hours, the
    reminder comes the evening before at 20:00.
  - Fixed times: the briefing and the daily evening wrap-up are delivered
    exactly at the time the person set, also inside the quiet hours. They are
    never moved, but they keep their slot so other notices keep their
    distance. The rest timer of a running workout stays exact. The start of a
    linked event can still be nudged by the planner.
  - Reaction notices (bonuses, level and milestone notices, budget warnings,
    price rises) answer the person's own action. Sent during quiet hours, they
    wait and arrive when the quiet hours end (calendar time), spaced 10 seconds
    apart; they stay outside the hourly limit.
  - When a day is full, reminders that only matter on their day are dropped,
    least important first (streak warning, open challenge, day summary).
    Bonuses, reviews, and reminders roll over to the next day, up to two days.
  - The daily evening wrap-up keeps the person's own time; other notices keep
    their distance from it.

  Every new or re-planned notice is planned together with all pending ones, so
  the limits hold across kinds. Each planned notice carries its kind and wanted
  time in its content (`lifify.noticeKind`, `lifify.noticeWanted`), so a
  re-plan stays stable.

  *Why:* the person's own times must hold, reactions at night disturbed, and
  the limits are personal. *Effect:* with the defaults nothing changes except
  that the briefing is never moved and night-time reactions wait until 06:00.

  *Storage:* new keys `lifify.quietStartHour`, `lifify.quietEndHour`, and
  `lifify.noticesPerHour` (defaults equal the former behavior), part of the
  entire-app backup (`BackupDefaults.appKeys`). No database change.

  *Tests:* `NoticeScheduleTests` (briefing never moves, reaction waits for the
  end of quiet hours, window across midnight, cap 1 and 4, defaults, backup key
  list, and quiet hours, spacing, two per hour, 14 to 22 window, sport before
  event, rollover, drop priority, rest timer untouched, burst spacing) and the
  existing `BackupCompletenessTests` round trip, which seeds every app key.

- **Home: header, budget, and calendar rearranged; Week is the default mode.**
  Home shows its own large title "Home" (DE "Übersicht") close to the top,
  without the system bar's extra space, and below it one tile: "Welcome back,
  <first name>" with the level and, when there are any, the notices (import
  reminder, evening wrap-up, freeze, rewards). The large period label (salary
  period or month) and the two chevron arrows are gone; `HomePeriodTitle` and
  its tests are removed. The setting "salary period / calendar month" is
  unchanged and still drives the budget. Below the tile come two areas, each
  with its own small title and symbol in the accent colour: "Budget" (card
  in the style's second colour) and "Calendar" (mode picker, strip or grid,
  day card). The budget card sits above the calendar again. *Navigation without
  arrows:* in day mode a swipe on the day card changes the day with the same
  directional slide (Reduce Motion: fade), and a tap on the weekday and date
  title jumps back to today. The week strip and the month grid change week and
  month by a horizontal swipe; the swipe rule is `HomeCalendar.swipeStep`.
  *Day figures:* in every mode the bookings, steps, and trainings below belong
  to the selected day. In month mode the steps card also shows the month total
  and the daily average over days with data; today, which is not finished, is
  left out, as in the step statistics. The rules are in `HomeBookings` and
  `HomeSteps`. *New setting "Home view"* (Settings > Appearance): Day, Week,
  or Month; the default is Week. Home opens in that mode, and switching on
  Home does not change it. The key `lifify.home.defaultMode` is part of the
  whole-app backup (`BackupDefaults.appKeys`); no schema change. *Why:* the
  selected day should show its own figures, and Week should be the start view.
  *Effect:* the figures follow the selected day in every mode; the setting
  only chooses the mode Home opens in. *Tests:* `HomeCalendarTests` (default
  mode, swipe step, bookings of the day, step figures, backup key); the
  whole-app round-trip test and a membership test cover the key.

- **Purchased rewards can be given back in the Wallet.** In Wallet >
  Transactions, a swipe on a shop purchase shows "Delete". It refunds the
  purchase: the coin booking and the purchase record are removed, so the coins
  return; a single-use reward goes back to the shop; the abstinence exception
  the purchase recorded is removed. Not refundable: earned coins and streak
  freezes, because a freeze may already be used up and cannot be reverted
  safely. *Why:* a purchase made by mistake could not be undone.
  *Effect:* the refund is one swipe away. Logic:
  `ChallengeService.refund(transaction:context:)` and `isRefundable` in
  LififyChallenges. No schema or backup change. Tests: `RewardRefundTests`
  (coins back, timed price, single-use reward back, exception removed, earned
  coins and freezes refused).

- **Buying a reward asks first.** A tap on "Redeem" for a reward with a fixed
  price (also the abstinence exceptions) opens the same kind of sheet as the
  timed rewards: title, price, "Redeem <reward> for <n> coins?" and Cancel.
  *Why:* a stray tap booked coins at once. *Effect:* only the tap in the shop
  asks; the automatic fast-food purchase still books without a dialog, and
  streak freezes are unchanged. No storage change.

- **Shop: exceptions, freezes, and gradient colours.** Streak freezes and
  abstinence exceptions each get their own section in the shop, closed until
  the header is tapped; only the other rewards stay in the grid, and a shop
  with only exceptions is not empty. The Rewards section gets the same
  collapsible header with a gift icon, open by default. Exceptions now come
  only from the abstinence switch "Exception in the shop": the picker in the
  reward form is gone, saving a reward no longer touches its link, deleting it
  still clears it. Rewards that were linked through the old picker become that
  abstinence's kept offer once at launch (Lifify sets title and price); an
  abstinence that already keeps an offer leaves the extra reward linked as
  before. Reward
  colours are two-colour gradients (eight, like the app themes) instead of
  single colours, and the form is ordered like the challenge form: title,
  symbol, colour, then the rest; the form moved to its own file.
  *Why:* the shop was long, and an exception was set up in two places.
  *Effect:* old colours map to the gradient of the same place; the old default
  still picks by id. *Storage:* no schema change; `RewardItem.colorHex` holds
  `#RRGGBB,#RRGGBB` and still reads a single hex (`RewardColor`). The one-time
  hand-over runs through `DataMigrationRecord` area `exceptionOffers.v7a`
  (`LegacyDataMigration.adoptExceptionOffers`). Tests: `RewardExceptionTests`
  (colour mapping, adoption, existing offer, twice, archived challenge, once).

- **Challenges have a priority.** Each challenge is low, medium, or high, set
  in its form right below the difficulty, with an "i" that explains the rule.
  The XP a check-off pays moved into "More settings". On the challenge rows
  the caption reads priority first, then the repetition, then the days or
  time, and the minutes last, every part separated by " · ", e.g. "High ·
  Weekly · Thu · 30 minutes"; a one-time challenge shows only its priority
  and, if set, its minutes. Within every section of the list (abstinence,
  sport, each separate own category, More) high stands first, then medium,
  then low; within one priority the titles go from A to Z
  (`ChallengeSections.ordered`). Before, the list followed the creation date,
  newest first. Pinned challenges stay on top as before. *Why:* important
  challenges should not drown among many others. The priority sits beside the
  difficulty it belongs with, and XP is a detail most challenges do not need
  in the main part of the form. *Effect:* the order of the list changes to
  priority and title; existing challenges are medium, so they are sorted by
  title until a priority is set. *Storage:* a new field
  `ChallengeItem.priorityRaw` (default `medium`) in schema V10 with a
  lightweight V9 → V10 stage; schemas V4 to V9 now use a frozen copy of the
  0.7.0 challenge (`LififySchemaV4.ChallengeItem`), so older stores keep their
  exact model. The challenge backup record carries the priority as its eighth
  string; a backup without it restores medium. Test: `ChallengePriorityTests`
  (order per section with pins untouched, 0.6.0 store opens with medium,
  backup round trip, 0.6.0 backup gives medium), `ReleaseFixtureTests`,
  `SchemaMigrationTests`, `DataMigrationTests`, `BackupCompletenessTests`.
  *Caption order:* the minutes sat between the repetition and the days, and
  the parts were joined by " - " in one place and " · " in another; now every
  part is its own item and the duration is always last, with the minutes still
  accented. Test: `ChallengeRowCaptionTests` (weekly on Thursday with five
  minutes, one-time with minutes, daily without minutes, several days).

- **Animations across the app.** Figures roll their digits when they change:
  net worth, account totals, depot value, the Home budget card, coin balance
  and shop prices, level, streaks, and steps. Checking off a challenge bounces
  the check symbol, gives a light haptic, and moves the card into its done
  state with a short spring. A shop purchase pulses the bought tile and plays
  a success haptic, and the coin balance rolls down. Reaching a level shows a
  short "Level N" overlay that springs in and fades out after about 1.5 s. In
  a running workout a checked set tints its row green with a light haptic, and
  the rest timer is a progress ring. Booking lists animate added and deleted
  entries, and the steps charts and the depot benchmark chart draw in once on
  first appearance. *Why:* the app should feel alive, in the same spirit as
  the Day, Week, and Month switch. *Effect:* presentation only; no logic or
  stored data changes. Each animation is short (about 0.25 to 0.4 s) and falls
  back to a fade or nothing when Reduce Motion is on. The level overlay
  appears only for a level whose reward is newly paid after the first check on
  a device, never on app launch (`LevelCelebration.levelToCelebrate`).
  *Storage:* none. *Tests:* `LevelCelebrationTests` (the first check never
  celebrates, no level shows nothing, the highest of several levels, announce
  and dismiss).

- **Rewards bought by time.** A reward can be set to "Buy by time" in its
  form. Its price then counts per hour, and redeeming it opens a card with a
  slider from 5 minutes to 8 hours in 15-minute steps (5, 15, 30 … 480) that
  shows the cost live. The price curve is chosen per reward: linear (default,
  price × minutes ÷ 60, rounded up, at least 1 coin), discount (from 2 hours
  90 %, from 4 hours 80 % of the hourly price), or surcharge (from 2 hours
  125 %, from 4 hours 150 %). The purchase keeps the chosen time in its title,
  such as "Gaming · 1 h 30 min". *Why:* a reward like gaming should cost by how
  long it lasts. *Effect:* fixed-price rewards behave as before. The "Choose
  time" sheet is as tall as its content, with no empty space below the buttons
  (`fittingSheet()`).
  *Storage:* a new link kind `rewardTiming` (reward → curve), no schema change;
  it is part of the challenge backup and removed with its reward by
  `LinkCleanup`. Test: `TimedRewardTests` (pricing, purchase, backup round
  trip, clean-up).
- **The rest timer is heard over music and with a locked phone.** The chime
  used a system sound, which plays on the ringer channel: it did not reach
  Bluetooth headphones while music played, and a suspended app rang only when
  it was opened again. Now the chime plays through an audio session that ducks
  other audio for the moment of the tone (`RestChimePlayer`), and each rest
  hands its end to the system as a time-sensitive notification with the chosen
  tone (`RestTimerAlert`). In the open app the notification stays silent and
  the app plays the chime itself; a new rest, undoing the set, or leaving the
  session removes it. *Effect:* the tone is heard in headphones and with the
  app closed. *Side effect:* notifications must be allowed; with the mute
  switch on, the notification vibrates instead of ringing.
- **Rebalancing targets within a class keep the value typed.** A position's
  share within its class turned into 0.1 % or 0.01 % after return and
  scrolling, or the shares of a class added up to more than 100 %. Cause: with
  no class targets stored, a class target is the sum of its positions'
  targets, so every saved share changed the class target it was measured
  against; the field also saved on every keystroke and again when its row
  scrolled out of view, with the class target of an older state. Now the
  first share typed within a class stores today's class targets first
  (`ClassRebalancing.freezeClassTargets`), and the share is always converted
  against the class target read at the moment of saving. The target fields of
  the rebalancing page save when editing ends instead of on each keystroke,
  and a number field no longer writes its shown value when it disappears; it
  only saves text the person typed and has not saved yet. *Effect:* saving
  the same share again gives the same target; the shares of a class stay at
  the typed sum. Other number fields (fund costs, euro amounts) still save
  while typing. *Side effect:* class targets that only followed from the
  positions are now stored as `class:` rows with the same values, so they no
  longer follow later position changes, as with class targets set by hand.
  *Storage:* no schema or backup change; the rows already exist and are part
  of the finance backup. Test: `ClassRebalancingTests` (one position, several
  positions with repeated saves, freezing).
- **Price times on the depot net worth, as a span.** The "Net worth" card of
  the depot shows the provider's quote times of the last refresh from the
  oldest to the newest position: "As of 16.12.2026 17:35" when both fall in
  the same minute, "As of 16.12.2026 17:35–22:41" on the same day, and "As of
  15.12.2026 17:35 – 16.12.2026 22:41" on different days. A single known time
  stands alone. An "i" behind the line explains the times, the closing times
  of the exchanges, and the difference to Trade Republic's evening prices.
  *Why:* the line showed only the newest quote time. ETFs are priced at the
  17:30 close and US stocks trade until 22:00, so one time suggested that all
  prices came from the same moment, which they did not. *Effect:* the line
  shows the real span of the prices. In the evening the values can differ from
  Trade Republic by about 0.5 to 1 %, and the info bubble says so. *Storage:*
  a new cache value `lifify.prices.oldestQuoteTime` in `AppDefaults`, next to
  `lifify.prices.lastQuoteTime`. It is not a setting, not in the backup, and
  needs no schema change or migration. Until the first refresh after the
  update the line stays hidden; a refresh that gives no times keeps the
  previous values. The detail view of a position shows "Price as of" with the
  provider's quote time (Yahoo Finance `regularMarketTime`) instead of the
  moment the refresh ran. A position's stored `updatedAt` now holds that
  quote time; without one (manual price, provider gives no time) it keeps the
  fetch time, and edits, trades, and imports still set it to now. Type and
  backup slot stay, so no migration. *Tests:* `PriceTimeLineTests` (quote
  time kept, fetch time as fallback, same minute, same day, different days, one time,
  reversed arguments, empty cache, refresh keeps oldest and newest, refresh
  without times keeps the previous ones; a position's quote time and the
  fetch-time fallback); `LanguageFileTests` and `InfoTextTests`.

- **Depot prices load again when the app returns.** Prices were loaded only
  on a cold launch, by the button, and after a Trade Republic sync, so an app
  kept in the background showed yesterday's prices all morning. Now a return
  to the foreground loads them again when the last refresh that loaded prices
  is at least 15 minutes old (`MarketDataService.refreshIfStale`); a refresh
  that loaded nothing, such as offline, does not count. The cold launch keeps
  loading prices after the first frame. "Today" also no longer compares with
  the day before yesterday when today's first trade is still missing: when
  the last daily candle is not from today in the exchange's time zone, its
  close is the previous close; Yahoo's `chartPreviousClose` is read and used
  only for a range with a single candle. *Effect:* the depot shows current
  prices after unlocking the phone. *Side effect:* one more network request
  to Yahoo Finance per return after 15 minutes. *Storage:* the time of the
  last refresh is a cache entry in `AppDefaults` and not in the backup. Test:
  `DepotBenchmarkTests` (previous close, staleness).
- **Bought knock-outs are purchases, not gifts.** A Trade Republic knock-out
  (e.g. "Long 25.447,4005 Pt.") was imported as a "Depotgeschenk" with a buy
  price of 0.00 EUR and a wrong date. Cause: the timeline row of a derivative
  carries the underlying's ISIN and is not a trade, so no buy matched the
  product's own ISIN, and the position was treated as a gift dated by an
  unrelated gift row. Now a derivative position gets one lot at its average
  buy-in price and the date of its buy in the timeline, matched by product
  title; without a matching row it gets a plain opening lot, never a gift. Its
  cash booking is unchanged, and real gifts are still recognized. *Effect:* the
  next Trade Republic sync replaces the earlier import completely, so syncing
  again corrects wrong positions. *Storage:* no schema change. Tests:
  `DerivativeDepotImportTests` (purchase at price and date, no gift without a
  trade row, a true gift stays, a second sync is idempotent).

- **Evening wrap-up offered from 20:00 to 03:00.** Home offers the wrap-up from
  20:00 and keeps it open until 03:00 of the next morning. After midnight the
  wrap-up is about the evening before: opened at 01:00, it rates and checks the
  previous day (rating, meals, open challenges). *Why:* it was offered from
  18:00 and always about "today". *Effect:* the rule is one function,
  `EveningWrapUp.targetDay(at:)`, used by Home and the wrap-up. The notice time
  stays selectable but never lies before 20:00: an earlier stored or entered
  time counts as 20:00 (`EveningWrapUp.clamped`), and the notice time no longer
  widens the window. Tests: `DayRatingTests` (19:59 closed, 20:00 and 02:59 of
  the next day open for the day before, 03:00 closed; clamping). Settings keys
  are unchanged, so there is no migration.

- **Running workout: rounder cards, cancel dialog from the X, new weight
  rule.** Each exercise is one rounded (continuous, 26 pt) solid card with an
  accent-tinted outline, a faint accent wash, and a soft shadow, readable in
  light and dark. Each card keeps its primary muscle group as a coloured tile
  left of "Rest …". The cancel question now unfolds from the X button itself
  (confirmation dialog attached to the button: from the button on iOS 26,
  action sheet on iOS 17); confirming leaves without saving. The weight
  suggestion follows one rule per exercise ("usual" = the most frequent
  weight, highest over the sets): (1) after three stalled sessions a lighter
  week still wins; (2) if the last session was lighter than the usual weight,
  the usual weight is suggested, never more; (3) an increase is only suggested
  if the usual weight was done with every target rep in each of the last three
  sessions, or the last session beat the target reps on every set at its top
  weight (reps in reserve still steer the step: none left holds, 3+ mean two
  steps); (4) otherwise the weight stays. *Why:* a 24 kg session after
  24/26/26 must not push the weight up. *Effect:* the sets are prefilled with
  their usual weight; a suggestion row only appears for an increase or a
  lighter week (hold and "back to usual" match the prefill and need no row).
  *Rule:* `ProgressiveOverload.next(history:usualWeight:step:)`. *Storage:*
  none. *Tests:* `ProgressiveOverloadTests`, `WorkoutStartWeightTests` (every
  branch, incl. 24/26/26 with last 24×8 → usual weight).

- **Later levels take longer.** The XP curve stays 20 × (level − 1)^1.6 up
  to level 50, so no level up to 50 changes. From level 50 the exponent rises
  to 1.7, from 100 to 1.8, and from 150 to 1.9. Each stretch continues from
  the threshold where it starts, so there is no jump, and every level costs
  more than the one before. *Why:* the high levels came too quickly.
  *Effect:* level 75 now needs 25,294 XP (before 19,579), level 100 44,570
  (31,192), level 150 129,593 (59,997), and level 200 326,887 (95,322).
  *Side effect:* XP are derived, so someone already above level 50 may drop
  a few levels; `LevelRewards.settle` takes back the coins of levels no
  longer reached and pays them again when the level is reached again. No
  storage or backup change. Test: `ProgressionTests` (unchanged up to 50,
  continuous at 50/100/150, more XP per level after each step, rising up to
  999).
- **Abstinence exception priced by the whole run.** The shop exception now
  costs the average coins of all steps reached in the running run (at
  today's difficulty) times a factor that falls in a straight line from 5
  with one step to 1 with all ten steps, rounded to whole coins. It still
  costs at least the coins of the first three steps, which is also the price
  before any step. *Why:* the old price (the last three steps) shot up at the
  long steps. *Effect at medium:* 33 coins at the start, 68 after 24 hours,
  107 after 7 days, and 218 with all steps (before up to 1,854). Existing
  offers adjust their price at the next refresh. No storage or backup
  change. Test: `AbstinenceSavingsTests`.
- **Next training follows rested muscles, not plan names.** When several
  plans share recurring events, the weekly slots and the detection of plans
  done this week stay the same, but the open plans are ordered anew: the plan
  whose target muscles have rested longest on average comes first; a plan
  that shares more than half of the smaller muscle set with the training
  before it never comes right after it, unless nothing else is open; each
  planned slot counts its muscles as trained on its date; plans without known
  muscles come last, by name. *Why:* open plans followed the alphabet, so
  "Upper body B" came right after "Upper body A" and the same muscles were
  trained twice in a row. *Effect:* Home and the widget's next training
  alternate muscle groups, e.g. Upper A, Legs, Upper B. No storage or backup
  change. Test: `TrainingRotationTests`, `TrainingAgendaTests`.
- **Realized result of derivative sales.** A sale of a knock-out or other
  derivative now shows its realized result on the booking (row, detail with
  purchase price, sale price and difference, and the price-difference line in
  the combined finance view), as stock sales do. The depot lists fully sold
  products under "Closed derivatives" with the result of each round. *Why:*
  derivatives reuse the underlying's ISIN and have no lots, so their sales
  showed only the cash received. *Effect:* Lifify pairs buys and sales by
  product title, e.g. "Long 126,39 $", and uses the average cost (rule in
  FINANCE.md). *Side effect:* if buy and sale of one product carry different
  titles, or the buy lies outside the imported period, no result is shown.
  Nothing new is stored, so no migration and no backup change; stock sales
  and the depot's time-weighted return are unchanged. Test:
  `DerivativeSaleResultTests`.
- **Import reminder after bank notices.** When Shortcuts books a Sparkasse
  or Trade Republic notice (`RecordBankNoticeIntent` or `lifify://notice`),
  Home shows one notice tile per account at the top with the number of
  notices since the last import: "Trade Republic recognized" opens the Trade
  Republic sign-in, "Import the statement" opens the statement import with
  the account already chosen. The x hides the tile until that account's next
  notice; a successful Trade Republic sync (live or PDF statement) or
  statement import removes it and resets the count. PayPal shows nothing, as
  it has no import yet. A new switch "Ask to import after notices" in
  Shortcuts and notices (on by default) turns it off. *Why:* a notice only
  books a preview, and the real rows come with the import, so data stays
  incomplete when the import is forgotten. *Effect:* in-app only, no system
  notification; duplicates, ignored, or unreadable notices do not count.
  *Storage:* a new link kind `importReminder` (account → JSON with bank, last
  notice, count, time closed, last import), no schema change; links are
  already in the finance backup and `LinkCleanup` removes it with its
  account. The setting key `lifify.importReminder.enabled` joins the finance
  settings in the backup; without it the reminder is on. Test:
  `ImportReminderTests` (shows after a notice, x until the next notice,
  import hides, setting off, PayPal and duplicates never, backup round trip),
  `BackupCompletenessTests`, `MembershipTests`.

- **No "linked to calendar" text on Home challenges.** The challenge rows in
  the Home calendar no longer show "Linked to calendar …". *Why:* the event
  rows already show the link. *Effect:* the challenges page keeps the text.

- **Info bubbles in lines, with bold key words.** Every text behind an "i"
  is split into lines (what it does, its rule, an example) and marks a few
  key words bold. `InfoButton` now reads the inline Markdown of the language
  files (`InfoText`, `**…**` for bold, `\n` for a line, whitespace kept);
  VoiceOver reads the text without the marks. *Why:* the long one-block
  explanations were hard to scan. *Effect:* only the look of the bubbles
  changes; no stored data. Test: `InfoTextTests` (bold, line breaks, escaped
  star, plain text unchanged).

### 0.7.0

#### Overview

Version 0.7.0 gives records with their own life real database models,
removes links of deleted records, and makes the data of 0.6.0 safe for every
later version: a store and a backup written by 0.6.0 are test fixtures that
must open with all their data. Beside that it brings new finance tools
(fixed costs per year, emergency fund in months, contract terms, a spending
calendar, split expenses), deeper depot analysis (countries and sectors, ETF
overlap, cost ratio, rebalancing through savings, what-if, benchmark), a
holiday and sick mode for streaks, training and nutrition additions (deload,
muscle volume, reps in reserve, barcode scanner, meal plan), an evening
wrap-up with mood and energy, insights, Control Center controls, eight
styles, and every shown text in language files. The list below runs from the largest change to the smallest. Each entry
says what changed, why, and what it does; changes to storage or backup name
their migration and test.

#### All changes

- **Records with their own life are real models (schema version 5).** Ten link
  kinds whose value was a whole record in JSON or text now have their own
  SwiftData model with typed fields. *Why:* a record with its own life
  (created, changed, deleted on its own) belongs in a table of its own, not in
  a text column of the link table; links stay for relations and single values.
  *Effect:* nothing changes on screen; the stores (`MilestoneStore`,
  `StepBadgeStore`, `Rebalancing`, `DerivativeTermsStore`, `MealFavorites`,
  `AbstinenceSettings`, `ChallengeCategoryStore`) read and write the models
  through `RecordTable`, with an in-memory copy like the link table's.
  - *Model:* `milestoneLadders` → `StoredMilestoneLadder`, `milestoneReached`
    → `StoredMilestoneStep` (also the depot badges, which are steps of the
    depot ladder), `stepBadges` → `StoredBadge`, `rebalanceTarget` →
    `StoredRebalanceTarget`, `derivativeTerms` → `StoredKnockOutTerms`,
    `mealFavorites` → `StoredMealFavorite`, `abstinenceRelapses` →
    `StoredAbstinenceRelapse`, `abstinenceExceptions` →
    `StoredAbstinenceException`, `abstinenceNotices` →
    `StoredAbstinenceNotice`, `customCategories` → `StoredChallengeCategory`.
    The four list kinds become one row per element with its owner and place,
    so the order stays.
  - *Link, because it relates two records:* `refund`, `transferAssignment`,
    `incomeEntry`, `incomePrimary`, `incomeSecondary`, `expenseGroup`,
    `forecastPeriod`, `budgetAccounts`, `challengeMembers`,
    `abstinenceRewardLink`, `fixedCostPayee`, `variableBudgetPayees`,
    `budgetPoolPayees`, `noticeBooking`, `payPalPairing`, `fastFoodReward`.
  - *Link, because it is a single value of another record:*
    `challengeDifficulty`, `challengeDuration`, `challengeActual`,
    `challengePlanned`, `abstinenceDifficulty`, `abstinenceAwarded`,
    `rewardPolicy`, `reminderSync`, `reminderRecurrence`, `eventRecurrence`,
    `eventOffer`, `icon`, `etfOverride`, `priceIncreaseNotice`, `weeklyBonus`,
    `pinnedChallenges`, `pinnedGroups`.
  - *Link, because it is a marker, a rejection, or a cursor:* `forecastSkip`,
    `matchRejection`, `subscriptionRejection`, `recommendationRejection`,
    `dismissedNoticeTemplates`, `bankCursor`, `bankCurrent`, `levelRewarded`,
    `assignmentInbox`; and the never backed-up `etfReturn` (cache) and
    `simulatedEffects`.

  *Storage:* new `LififySchemaV5` with a lightweight stage from V4 (it only
  adds tables; V4 is unchanged). At the first launch `RecordLinkMigration`
  moves the link rows into the models: a record that already exists wins, a
  link row is deleted only after its record is read back from the store, and
  the move is marked done (`recordLinks.v5`) only when every save succeeded,
  so an interrupted move runs again and loses nothing. A row whose text was
  not a valid record (never shown in 0.6.0 either) stays. *Backup:* the format
  is unchanged. The link table routes the moved kinds to their models, so
  backups of 0.6.0 restore into the models and new backups write the same
  link records as before. *Tests:* `storeFromVersion060KeepsAllData`,
  `migratedStoreFromVersion060OpensAgain`,
  `backupFromVersion060RestoresAllData`,
  `everyRecordOfVersion060SurvivesABackupRoundTrip`,
  `linkRowsMoveIntoTheirModels`, `aRecordThatExistsWinsOverItsOldLinkRow`,
  `anUnreadableLinkRowStaysAndTheMoveStillFinishes`, `theMoveRunsOnlyOnce`,
  `listsKeepTheirOrderAndOwner`.
- **Links of deleted records are removed.** `LinkCleanup` runs after the first
  frame of every launch and after every saved deletion. It removes links whose
  key names one kind of record that no longer exists: of bookings (`refund`,
  also when the refunded booking is gone, `incomeEntry`), challenges
  (`challengeDifficulty`, `eventOffer`, `reminderSync`, `challengeDuration`,
  `challengeActual`, `abstinenceDifficulty`, `abstinenceAwarded`, relapses,
  and exceptions), calendar events (`challengeMembers`, `challengePlanned`),
  rewards (`rewardPolicy`, `abstinenceRewardLink`), fixed costs
  (`priceIncreaseNotice`), and reached steps of removed milestone ladders.
  *Why:* side data of deleted records stayed forever and went into every
  backup. *Effect:* links whose key can name several kinds of record (icons,
  pins, payees) are left alone, and nothing is removed when the records cannot
  be read. *Tests:* `cleanupRemovesLinksOfDeletedRecords`,
  `cleanupRemovesARefundLinkWhenEitherBookingIsGone`,
  `cleanupDropsReachedStepsOfRemovedLadders`,
  `aSavedDeletionTriggersTheNextCleanup`.
- **Widget check-offs count at once.** The check button in the widget now
  runs in the app's process (`WidgetCheckOffIntent` as a `LiveActivityIntent`,
  compiled into the app and the widget from the new folder `LififyShared`). The
  check-off is queued first and then booked right away with the app's rules
  (`WidgetCheckOffBooking`), and the widget shows the new coins, streak, and
  open challenges. The widget extension still never opens the database; where
  the app cannot run the intent, the check-off waits in the queue as before.
  *Why:* a check-off used to count only after the app was opened. *Effect:*
  coins, streaks, and the widget's list update right after the tap. *Tests:*
  `aCheckOffInTheAppProcessIsBookedAtOnceAndShownInTheWidget`,
  `withoutTheAppsBookingACheckOffWaitsInTheQueue`.
- **Large files split by topic.** `FinanceService` moved from one file of
  1,960 lines into topic files: balances and spending (`FinanceService`),
  period forecast, projected cash and forecast lines, fixed costs, planned
  transfers, the forecast types, `ForecastSchedule`, and the fixed-cost and
  budget scopes. Methods longer than about 30 lines were split into named
  steps (`periodForecast` into scope, costs, and figures; the forecast lines
  into one builder per kind; `transferForecastNet`, `variableSpent`,
  `incomeOccurrences`, `balance`, and the forecast list items).
  `BankImportApplier` keeps the import itself; transfers between own
  accounts, cash rows, and the linking of own accounts after an import have
  their own files, and `ImportBalance` and the import cursor and depot link
  moved out of it. The import runs as named steps (prepare, book the rows,
  complete, save or undo, follow up). `ChallengeForm` and
  `ChallengeGroupForm` moved out of `ChallengesView` into their own files;
  the board, the group cards, the tiles, and both forms are built from named
  parts, and tiles share one header and one edit menu. `PortfolioView` is now
  one file per screen (depot, elements, savings plans, position details,
  position form, trade sheet); their bodies and save methods are split into
  sections and checked steps, and lots and planned purchases share one line.
  The finance overview (`DashboardView`) got a screen model in `LififyFinance`:
  `FinanceOverviewData` calculates the summary, the forecast list, and the
  bookings of the chosen scope, and `FinanceOverviewModel` keeps the prepared
  summary. `TransactionsView` reads its list from the new `BookingList`, which
  the overview shares; deleting a booking exists once instead of twice.
  `TransactionDetailView` and `TransactionFormView` have their own files and
  named sections. *Why:* the
  code rules ask for small methods and files that read like a list of steps.
  *Effect:* behavior and results stay the same; all tests pass unchanged.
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
  `TEST_RUNNER_LIFIFY_WRITE_FIXTURES=<folder>`. `StoreRehearsal` runs the
  launch migrations on a copy of a real store (`TEST_RUNNER_LIFIFY_REHEARSE_STORE=<file>`)
  and reports per link kind whether the content stayed the same; the copy stays
  on the Mac. *Tests:*
  `storeFromVersion060KeepsAllData`, `migratedStoreFromVersion060OpensAgain`,
  `backupFromVersion060RestoresAllData`.
- **Fixed costs per year.** A row "Per year" on top of the fixed costs shows
  what all running fixed costs and subscriptions cost in a year; a tap opens
  the list per cost, largest first, with the total and its monthly share.
  *Why:* small monthly amounts hide what they add up to. *Effect:* each cost
  shows its charge, cadence, and yearly amount (weekly × 52, biweekly × 26,
  monthly × 12, yearly × 1); savings plans and ended costs are left out. No
  stored data changes. *Tests:* `FixedCostYearTests`.
- **Emergency fund in months.** The emergency-fund milestone, on the board and
  in its detail, shows how many months of fixed and variable costs it covers,
  with a red, yellow, or green light. *Why:* a balance alone does not say how
  long it lasts. *Effect:* months = balance ÷ (fixed costs per year ÷ 12 +
  monthly variable budgets); the marks (3 and 6 months by default) are set
  under Settings › Finance. *Storage:* two new settings,
  `lifify.emergencyFund.yellowMonths` and `lifify.emergencyFund.greenMonths`;
  without them the defaults apply. They go into the finance and full backup
  (`BackupDefaults.financeKeys`), covered by the finance round trip in
  `BackupCompletenessTests`. No migration. *Tests:* `EmergencyCoverageTests`.
- **Spending calendar.** A new screen under More shows a month calendar with
  each day shaded red by its spending; arrows change the month, and a tap on a
  day lists its expenses. *Why:* expensive days and patterns are easier to see
  on a calendar than in a list. *Effect:* expenses count after refunds; the
  shade compares a day with the month's other spending days by quartile, so a
  rent day does not pale the rest. No stored data changes. *Tests:*
  `SpendingCalendarTests`.
- **Contract terms for fixed costs.** A fixed cost can carry contract terms:
  term end, notice period (days, weeks, or months), renewal in months, and how
  many days before the last day to cancel Lifify reminds (defaults: one month,
  12 months, 14 days). The form shows the next last day to cancel; the detail
  shows it with the renewal date. *Why:* missed notice periods cost money.
  *Effect:* a notice at 9:00 on the reminder day; a missed deadline moves to
  the next renewal. *Storage:* new model `StoredContractTerms` (one row per
  fixed cost) in schema version 6; the stage from version 5 only adds the
  table (lightweight), and the 0.6.0 store fixture still opens
  (`ReleaseFixtureTests`). Backup record `contractTerms` in the finance and
  full backup; a backup without it keeps no terms. Terms of a deleted fixed
  cost go with it and with the link clean-up. *Tests:* `ContractTermsTests`
  (rules, reminders, draft, backup round trip, clean-up),
  `MembershipTests`.
- **Countries, sectors, currencies, and ETF overlap.** The deep analysis of the
  depot gets a second switch: companies, countries, sectors, or currencies,
  read from the holdings files where they carry these columns; funds without
  them are named. Country and sector names are merged across providers
  (iShares writes "United States", Xtrackers "Vereinigte Staaten von
  Amerika") and shown in the app's language; sectors map to the eleven GICS
  sectors. Single stocks count with the country of their ISIN and the sector
  and currency Yahoo Finance gives for them (only the ISIN is sent, kept in a
  cache file); crypto is its own "Crypto" line instead of "not stated". A new
  screen, shown above the chart, lists every pair of funds with its overlap
  (the summed smaller weights per company), largest first, with a bar and a
  grade (strong, medium, low). Refreshing the holdings and importing own files
  moved to Settings › Finance › ETF data. *Why:* concentration by region,
  sector, or currency, and funds that hold the same companies, are hidden in
  the company list. *Effect:* the holdings parser also reads country, sector,
  and currency; stored files gain them with the next refresh. The company
  merging is now one shared type used by the analysis and the overlap.
  *Storage:* the fund files (not the database) carry three optional fields;
  older files read as before. The stock profiles are a cache file
  (`SecurityProfiles.json`), not in the backup, because they can be loaded
  again. *Tests:* `FundAnalysisTests`, `ClassRebalancingTests` (merged names,
  stocks and crypto in the breakdown).
- **Rebalancing by asset class, country, and anchor, through savings per week.**
  The target split is set on one page: a target per asset class (ETFs and
  funds, stocks and other, crypto), a target per country, and the positions of
  each class as 100 % of the class. "Spread over positions automatically"
  turns class and country targets into position targets: each class keeps its
  target, and inside it positions holding countries short of their target gain
  weight. Every change can then be fine-tuned by hand, and hints name each
  class or country the split misses (for example "USA: the target split gives
  68 %, target 60 %. 8 % too much"). The buy and sell amounts or the savings
  rates moved to their own page, "See how to balance". There an anchor
  position can be chosen: it keeps its value and fixes the target depot
  (anchor value ÷ anchor target), and the other positions are measured from
  it; the anchor can still be saved with an entered rate. Through savings now
  works per week with an entered weekly maximum, four executions a month as at
  Trade Republic, and switches to also save stocks and crypto. A position
  counts as within range only up to 0.25 percentage points (before 5 points,
  so Bitcoin at 3.7 % against 5 % was "within range"); the tolerance can be
  changed in Settings › Depot. The percent fields keep their text while typing
  and save each valid value at once; before, every keystroke rebuilt the
  screen and the field lost focus, so no value could be entered. *Why:* the
  owner sets a strategy by class and region and wants to steer new money
  instead of selling, which costs taxes and fees. *Effect:* positions without a
  target are named, because only a sale makes them smaller. Plans stay as they
  are. *Storage:* class targets, country targets, and options (tolerance,
  anchor, anchor rate, weekly maximum, stock and crypto switches) are rows of
  the existing rebalancing table with the keys `class:<class>`,
  `country:<ISO code>`, and `option:<name>`; a position's target keeps its ISIN
  key and its meaning (share of the whole depot), so no migration is needed and
  targets set before keep working. All of them travel in the finance backup.
  *Tests:* `RebalancingTests` (tolerance, weekly savings, anchor rate,
  eligible classes), `ClassRebalancingTests` (spreading, country weighting,
  hints, anchor trades, option storage and backup round trip, input parsing).
- **Cost ratio of the funds.** A new depot screen lists the funds with a field
  for their cost ratio (TER) and shows the value-weighted ratio and what the
  funds cost per year; the depot link shows the weighted ratio. *Why:* fund
  costs are invisible because they are never booked. *Effect:* the ratio is
  entered from the factsheet; funds without one are named and not counted.
  The field uses the same input as the rebalancing, so a value like 0.22 can
  be typed (before, the field lost focus after the first digit). Each valid
  value is saved while typing, so going back with the keyboard open keeps it.
  Yahoo Finance
  gives the ratio only through a session token that needs a workaround of its
  access control, so Lifify does not fetch it.
  Fund detection is now one shared function for the deep analysis and this
  screen. *Storage:* new link kind `fundCostRatio` (per ISIN) in the finance
  backup; no migration, because link rows need no new table. *Tests:*
  `FundCostTests` (weighting, storage, backup round trip).
- **What if for savings plans.** A savings plan's row offers "What if": a test
  amount and an optional limited run time, compared with the plan as it is
  after a chosen number of years (paid in, value, difference). *Why:* to see
  what a higher rate or an earlier stop does before changing anything.
  *Effect:* without the return scenario the forecast follows the depot rule
  (buys at today's price); with it, values compound monthly. Only the amount
  can be applied; plans have no end date, so the run time stays a test.
  *Tests:* `SavingsPlanWhatIfTests`.
- **Benchmark against the MSCI World.** A depot screen compares the depot's
  time-weighted return with the MSCI World over 1 month, the year so far, and
  1, 3, or 5 years, with two curves. *Why:* to see whether the own picks beat
  a plain world fund. *Effect:* buys and sales do not count as gain or loss:
  the shares moved on a day count at that day's close, not at the money paid,
  so a gifted or cashback share, or a buy above the close, is no gain or loss
  either (on a small early depot one such day had lifted the return by a
  third; on the owner's data the depot showed +29.9 % since May instead of
  +3.0 %).
  The index is measured by iShares Core MSCI World (Yahoo symbol EUNL.DE, in
  euros, dividends reinvested), loaded from Yahoo Finance when the screen
  opens and not stored; the README names it under privacy. Sold and deleted
  positions are missing. *Tests:* `DepotBenchmarkTests`.
- **Holiday and sick mode.** Health › Training › Pause (at the bottom, below the
  steps) stores
  date ranges in which all streaks pause: no break, no freeze used, no streak
  warning. A week, month, or year with a single required check-off is free
  once a pause touches it. The calorie challenge pauses too; abstinence and
  the step challenge keep running. *Why:* a holiday or an illness should not
  cost a long streak or its freezes. *Storage:* new model
  `StoredChallengePause` in schema version 7 (lightweight stage from 6, only a
  new table), in the challenge backup as `challengePause`; cleared with
  challenge data and on reset. *Tests:* `ChallengePauseTests` (streak, freeze,
  exemptions, week rule, backup round trip) and the covered-model list in
  `MembershipTests`.
- **Training: deload, muscle groups, and reps in reserve.** After three
  sessions of an exercise without progress the weight suggestion offers a
  lighter week (90 %, rounded down to the step). A checked set can carry its
  reps in reserve; with values on every set the suggestion goes up two steps
  (3+ left), one step (1–2), or holds (0). A card lists this week's sets and
  volume per muscle group and names muscles not trained for 14 days. *Why:*
  stalls and effort decide the next weight better than reps alone, and
  forgotten muscles stand out. *Storage:* `repsInReserve` is a new optional
  field of a set in the training file; older files read it as empty, so no
  migration is needed. *Tests:* new cases in `ProgressiveOverloadTests`
  (reserve, deload, old files, muscle volume).
- **Barcode scanner.** Photo › Barcode reads a food's barcode with the camera
  on the device (VisionKit) or as typed digits and loads its nutrients from
  Open Food Facts, scaled to the eaten grams (the serving size by default).
  The meal opens in the editor to check. *Why:* packaged food is faster and
  more exact by barcode than by photo. *Effect:* Open Food Facts is a new
  external source; only the barcode is sent, named in the README and in
  GENERAL.md under privacy. The camera permission text names the barcode.
  *Tests:* `BarcodeLookupTests` (unit conversion, scaling, unknown products).
- **Weekly meal plan.** Nutrition › Meal plan plans meals per day of a week,
  each with ingredients, and puts the week's ingredients on the shopping list:
  merged, counted, and without names already open there. *Why:* planning the
  week and shopping for it belong together. *Effect:* planned meals do not
  count as eaten. *Storage:* new model `StoredPlannedMeal` in schema version 8
  (lightweight stage from 7, only a new table), in the full and Health backup
  as `mealPlan`; an older backup without it keeps today's plan. Cleared with
  the health data and on reset. *Tests:* `MealPlanTests` (merging, shopping
  list, week, backup round trip) and the covered-model list in
  `MembershipTests`.
- **Evening wrap-up with mood and energy.** A four-step flow, each step
  skippable: check off today's open challenges, check waiting assignments,
  see today's meals, and rate the day's mood and energy from 1 to 5. It starts
  from a Home card in the evening or from a daily notice at a chosen time
  (off by default). *Why:* one short routine closes the day and feeds the
  insights. *Effect:* the ratings are used only by the insights; there is no
  history screen. *Storage:* new model `StoredDayRating` in schema version 9
  (lightweight stage from 8, only a new table), in the full and Health backup
  as `dayRatings`; the notice settings `lifify.wrapUp.*` are in the full
  backup. *Tests:* `DayRatingTests` (range, removal, backup round trip, Home
  timing, backup keys) and the covered-model list in `MembershipTests`.
- **Insights in the profile.** Lifify compares the last 90 finished days
  across areas and shows short sentences: spending on training days, fast
  food after days under 5,000 steps, and energy and mood on training days.
  *Why:* links between areas are hard to see in the single screens.
  *Effect:* a sentence appears only with at least 7 days on each side and a
  gap of at least 10 % (rule in GENERAL.md); the footer says it is no medical
  advice and nothing about cause. Nothing is stored. *Tests:* `InsightsTests`
  (minimum days, small gap, unknown spending, the day after a quiet day,
  ratings).
- **Control Center controls.** On iOS 18 and newer, the widget extension
  offers three controls: start the next planned training, log a meal (opens
  nutrition), and the remaining budget, which opens Home and stays hidden
  behind the Finance lock. *Why:* the most frequent actions without looking
  for the app. *Effect:* the controls only open the app through an intent
  that runs in the app's process; nothing is booked from the extension. On
  iOS 17 they do not appear. *Tests:* `ControlRouteTests` (training target
  with and without a plan, budget text with and without the lock).
- **Split expenses.** An expense can be split among people; each share
  becomes a debt owed to the payer in Debts. A repayment is booked from the
  debt as a new income that is linked to the expense as a refund and to the
  debt, and it settles the debt when the share is fully repaid. *Why:*
  shared bills should only count with one's own part. *Effect:* an expense
  counts as amount − refunds − open shares everywhere the counted expense is
  used (budgets, period, spending calendar, Home); a repayment moves its
  amount from the open share to the refunds, so nothing counts twice. A debt
  settled by hand keeps its share out of the budget. *Storage:* no schema
  change; two new link kinds `splitShare` and `debtRepayment` in the finance
  links of the full and Finance backup; the clean-up removes links whose debt
  or expense is gone. *Tests:* `ExpenseSplitTests` (counted amount, partial
  and full repayment, manual settling, validation, equal shares, backup
  round trip, clean-up).
- **One building block for the style colors.** The accent, card fill, and
  card border of the chosen style are read through one property wrapper,
  `@AppStyle`, instead of the color scheme and the stored palette being
  declared and combined again in 24 views and modifiers in 14 files. *Why:* the code
  rules forbid copies, and a change to how colors are chosen now happens in
  one place. *Effect:* no visible change; the views update as before when the
  appearance or the style changes. *Tests:* build and the full suite.
- **"Today" in the depot measures against yesterday.** The depot's "Today"
  view now compares with the previous trading day's close. *Why:* Yahoo sends
  its own previous close only for short price ranges; for the five-year
  series Lifify loads, the fallback `chartPreviousClose` is the close before
  the whole range, so "Today" showed the gain of five years. *Effect:* without
  Yahoo's previous close, the second to last daily close of the series is
  used. "Since purchase" is unchanged. *Tests:* `DepotBenchmarkTests`
  (previous close).
- **A tidier depot, ETF data in Settings, area symbols, and Health order.**
  The depot shows only the savings plans directly; shares, rebalancing, cost
  ratio, and the MSCI World comparison sit on their own page behind "More", in
  the list and the card layout alike (one shared list of tools). The finance
  page does the same: budget pools, expense groups, debts, period review, and
  spending calendar sit on a page behind one link "More", which names them in
  its caption.
  Refreshing the ETF holdings and importing own files moved from the deep
  analysis to Settings › Finance › ETF data, which also says which funds have
  no countries and sectors. Settings › Data uses the trophy and heart symbols
  of the tab bar for challenges and health. Health › Training now shows: new
  training, the trainings, muscle groups this week, the history, steps, and at
  the bottom the holiday and sick pause, which left Settings. *Why:* the depot
  had grown to five links, and the ETF data overloaded the analysis.
  *Effect:* no behavior changes; only places and symbols.
- **Faster start: no more rewriting of unchanged data.** Measured with
  `LaunchTrace` on the owner's iPhone (iPhone Air, iOS 27, real data), each
  value the median of four launches after the first:

  | | 0.6.0 | 0.7.0 before | 0.7.0 now |
  |---|---|---|---|
  | Main thread blocked in the first 20 s | 4.6 s | 7.1–16.1 s | 1.4 s |
  | Longest single stall | 0.9 s | 2.5–4.5 s | 0.5 s |
  | Home's progression ready | 1.0 s | 1.6–8.0 s | 0.6–0.9 s |

  *Why:* SwiftData keeps a history of every change and works through it on the
  main thread when another context saves. Lifify wrote values again even when
  nothing had changed: every link row of a kind on each change, all training
  links deleted and inserted again, calendar events with equal values, and
  repeat rules and return rates as JSON whose key order differed on each
  launch, so the stored text never matched. On the owner's phone that was
  about 10,000 history entries a day and 160,000 in all. *Effect:* values are
  assigned only when they differ (`assignIfChanged`), JSON is written with
  sorted keys (`StableJSON`), repeat rules are compared by value, training
  links are updated in place in a fixed order, and history older than two days
  is deleted after the first frame (`HistoryPruning`, iOS 18 and newer). The
  goal of a free main thread within one second is met. No stored data
  changes. *Tests:* `HistoryChurnTests` (one changed link gives one history
  change, an equal value none, training links and repeat rules are not
  written again).
- **Abstinence pays mostly through its steps, and a relapse costs the run.**
  A clean day now pays a third of the challenge's base coins (at least one),
  while the time-step bonuses are three times as large (9 coins and XP for the
  first hour up to 2,100 for a year, times the difficulty; the standard factor
  for hard rose from 2 to 2.5). A relapse resets the steps and takes back what
  the run paid: its day and bonus coins as one "Relapse" booking, at most down
  to a balance of zero so the wallet does not go negative, and its XP, which no
  longer count. The abstinence card and detail show XP beside the coins, and the
  form names the daily third. *Why:* staying clean for long should pay far
  more than single days, and a relapse should matter. *Effect:* XP is counted
  from the stored history, so the XP of runs that ended in an earlier relapse
  also stop counting, and the level can drop once. The changed hard factor
  also applies to milestone ladders on hard while the owner has not set an own
  factor. No stored data changes. *Tests:* `CalendarPathTests` (relapse takes
  back coins and XP, never below zero; a third per day, three times the steps),
  `ProgressionTests` (only the running run counts, new hard factor).
- **Settings in shorter areas with pages of their own; abstinence gets its own
  milestone box.** General now links to Notifications (daily briefing and
  evening wrap-up). Finance keeps the accounts and the lock and links to Bank
  import and Trade Republic, Shortcuts and notices, Portfolio (fee, ETF data,
  rebalancing tolerance, returns, dividends, interest), and Budget and alerts
  (budget alert, emergency fund, period review). Achievements keeps the
  categories and calendar sync and links to Rewards (streak freeze, streak
  multiplier, milestone bonus). On the milestones board the abstinence steps
  leave Health for their own box "Abstinence" between General and Finance.
  Every link to a page shows its symbol in a tinted circle, and the links of
  one level sit together in one table, like the first settings page.
  *Why:* the finance settings had grown into one long list, and abstinence is
  its own topic. *Effect:* every setting is still there, one tap deeper; no
  setting, key, or stored value changes. *Tests:* build and the progression
  suites; no storage change.
- **Notifications in a playful voice.** Every notice was rewritten in one
  tone, like Duolingo: short, warm, a little cheeky, with one emoji, and
  always with the fact that matters. Examples: "🔥 Your streak is wobbling",
  "Milestone cracked: … 🎯", "Level 12! 🎉", "Netflix wants more money 💸",
  "Notice period ahead: … ✂️", "Calling it a day? 🌙". The briefing title, the
  evening note of an open challenge, and the level title rotate between
  several wordings through the new `NoticeVoice.pick`, which chooses by a
  stable seed (the day or the level), so a notice rescheduled for the same day
  keeps its words. The rule is in CLAUDE.md. *Why:* the notices read like
  system messages. *Effect:* only the texts change; times, triggers, and
  amounts stay. *Tests:* `NoticeVoiceTests` (stable pick, rotation across
  days, every open-challenge wording names the challenge); the scenario and
  step tests now check what a notice must say instead of its exact words.
- **Real Liquid Glass on floating controls.** The buttons that float above
  content (Refresh quotes, the buy and sell buttons of a holding, Unlock
  finance, the round plus buttons) draw Apple's Liquid Glass from iOS 26 and
  react to touch; iOS 17 to 25 keep today's thin material. Cards and rows stay
  solid, as the design rules want. Forms that the iOS 27 SDK deprecates
  (`overlay`/`background` with a view argument, `ScrollView(showsIndicators:)`)
  now use their closure forms. *Why:* these controls imitated glass with a
  blur. *Effect:* only those controls look different on iOS 26 and later.
  *Tests:* build and the glass linter (0 errors, 0 warnings); no storage
  change.
- **ETF overlap shows the shared companies.** Each pair of funds is a tile that
  folds open to the companies both funds hold, the largest shared part first,
  with the company's weight in fund 1 and fund 2. The link to the overlap sits
  in the deep analysis below the view switch, above the table of shares; its
  explanation moved behind an "i". The finance page's "More" is now the same
  tile as the depot's "More", and its page is titled "More" as well. *Why:*
  the percentage alone did not say which companies double up. *Effect:* no
  stored data changes. *Tests:* `FundAnalysisTests` (shared companies, their
  weights, and that they add up to the overlap).
- **Abstinence stays out of the calendar, and its XP use the style color.**
  The challenge calendar no longer lists abstinence challenges on a day, as
  Home already did; the rule now sits in `ChallengeService.agenda`, so every
  day list follows it. The XP beside the coins on the abstinence card, detail,
  and step bonuses use the style color like the XP on other challenges.
  *Why:* abstinence runs on its own timer and is not a task of the day; the
  XP looked black. *Effect:* no stored data changes. *Tests:*
  `AgendaAndWalletTests` (abstinence never shows in a day list, also on a
  past paid day).
- **Explanations behind an "i" instead of small print.** About 90 explanatory
  texts left the screens: section footers moved behind an "i" at the right
  edge of the section title (`InfoHeader`), the grey line under a setting's
  title became an "i" after the title (`SettingLabel`), and loose captions in
  forms and cards became a slim row with only the "i" (`InfoNote`). A tap
  opens the text in a small bubble, like the plus menus. Status lines, errors,
  and figures (last backup, Apple Health unavailable, "x to go", targets)
  stay visible. The rule is in CLAUDE.md. *Why:* the small grey texts made
  the screens busy. *Effect:* the same explanations, one tap away; no stored
  data changes. *Tests:* build and the full suite.
- **Abstinence: a new difficulty also moves the coins, and steps pay half as
  many XP as coins.** The bonus bookings of the
  running run now always match today's step table and difficulty: on every
  settle-up, and right after a difficulty change, each reached step's bonus is
  set to its current amount in place, a missing one is booked, and older
  "Difficulty changed" corrections of the run are removed
  (`AbstinenceService.reconcileStepCoins`). Earlier runs stay as booked,
  since their relapse took their coins back. A step pays half its
  coins as XP, rounded half up (1 h: 9 coins, 5 XP; 1 year: 2,100 coins,
  1,050 XP, before difficulty), so abstinence pays mostly coins like a
  challenge while its steps still bring far more XP than a check-off. The
  edit form is titled "Abstinence". *Effect:* XP are derived, so the XP of
  reached steps drop to half once and the level can fall. No stored data
  changes. *Tests:* `CalendarPathTests` (difficulty change books and
  reverses the difference; an old bonus and correction are brought in line,
  and a second run changes nothing), `ProgressionTests` (half XP).
- **Spending calendar shows the day total.** A tapped day lists its expenses
  under its date and the day's total, the same sum that colors its cell.
  *Effect:* no stored data changes. *Tests:* build; the sum comes from
  `SpendingCalendar.days`, covered by its existing tests.
- **New style "Brass".** Obsidian ash (#222222), antique brass (#CAC426),
  and ivory vapor (#FFFEEC): ivory surfaces with brass glows in light mode,
  ash surfaces with brass accents in dark mode. The light accent is a deeper
  brass so text stays legible on ivory. Widgets use the brass accent as well.
  *Storage:* the existing style setting gets the new value `brass`; older
  values stay valid, no migration. *Tests:* `FeatureScenariosTests` (five
  styles, each with its own light and dark surface).
- **Level page with every rank, level, and what earned it.** A tap on the
  level card opens a rank-up page: Bronze to Legend with all their levels,
  each with its XP threshold, its coin reward, and the day it was reached;
  levels ahead show the XP still missing. A reached level folds open to the
  challenges, abstinence days and steps, and milestone steps that earned XP
  while it was the current level, merged by name with their count. The
  history by day moved to a link at the top of this page. *How:* the new
  `ExperienceTimeline` lists every XP payment with its day; the XP total is
  now the sum of these events, so the card and the page cannot disagree.
  *Effect:* no stored data changes. *Tests:* `ProgressionTests` (XP land in
  the level they were earned in, the total equals the timeline).
- **Every "i" sits at a title, with fuller explanations, and settings are
  grouped under headings.** No "i" takes a row of its own any more: it sits
  next to a section title (`InfoHeader`), right after a row's title
  (`SettingLabel`), or at the end of the field's row (the new
  `infoAccessory`); `InfoNote` is gone. Every section with an "i" got a title
  (e.g. Development, App, Apple Health and steps, Review, More settings), and
  the bubbles now explain in full what a setting does, its rule, and an
  example (developer mode, period review, briefing, fee, dividends, interest,
  freezes, streak multiplier, backup, reset, bank import, Shortcuts, Trade
  Republic, abstinence steps, and more). The general page groups
  Notifications with the version under "App". Remaining grey hints (Apple
  Health, steps chart, forecast assignments, class shares, the automatic
  backup's status line on the data page) moved behind an "i"; the data page
  shows the backup state as a short value, uses one symbol family for every
  area, and drops "(training and meals)". *Effect:* no stored data changes.
  *Tests:* build and the full suite.
- **Bordeaux in arterial nocturne, petal inertia, and bleached bone.** The
  Bordeaux style now uses #890105 as its accent and glow, petal pink #FEEAF6
  and bone #F6F5E1 as light surfaces, and a near-black red with a lighter red
  accent in dark mode; widgets use the new red. The stored style value stays
  `bordeaux`, no migration. *Tests:* `FeatureScenariosTests`.
- **Shorter evening wrap-up tile.** Home reads "Evening wrap-up ready" with
  "Start here" in the style color instead of listing the steps.
- **Liquid Glass on the board switch.** The switch at the top of
  Achievements and Health (Challenges/Milestones and the like) floats above
  the boards as a control, so from iOS 26 it is real Liquid Glass that reacts
  to touch, with the selection sliding inside it; before iOS 26 it keeps the
  card look. The finance account filter stays as it is. *Tests:* build and
  the glass linter without findings.
- **Lower abstinence step coins, and no create buttons in the challenge
  list.** An abstinence step now pays 40 % of the earlier base coins: 4 for
  the first hour up to 840 for a year (was 9 to 2,100), times the difficulty;
  XP stay half the coins. The bonuses already booked in the running run
  change to the new amounts on the next start, and their XP follow at once. The "Create
  abstinence" and "Create sport" buttons under their sections are gone; both
  stay in the plus menu at the top right. *Tests:* `ProgressionTests`,
  `CalendarPathTests`, `FeatureScenariosTests`.
- **A warmer, more playful look with highlighted action tiles.** Type is
  rounded across the app, section titles are bolder, cards carry a faint
  wash, outline, and glow of the style color instead of a grey shadow, and
  the background gains a third soft glow. Tiles that start something (create
  a workout, the evening wrap-up, the meal plan, photo and manual meals, the
  depot links, the day history on the level page, badges, the pause) are now
  action tiles (`appActionTile`): a gradient and outline in the style color,
  the symbol in a filled circle, an accent chevron, and a springy press
  (`.bouncy`). Home notices that ask for something (check off today, buy a
  streak freeze) are action tiles too, with a filled "Buy in the shop"
  capsule; notices that only report (reward, reached step) stay calm. No
  function was removed. *Tests:* build and the full suite.
- **Fewer level coins, and the wallet always holds the level rewards.** A new
  level pays 2 coins per level instead of 5, and the rank bonuses drop to 40 %
  (Silver 40 up to Legend 2,000). Level bookings now follow the level like the
  abstinence bonuses: every reached level above the first-check floor has
  exactly one booking at today's amount, a duplicate goes, and the bookings
  of levels no longer reached go and pay again on the way back up
  (`LevelRewards.settle`). Before, the paid mark stayed at the highest level,
  so after the level dropped (half abstinence XP), new level-ups up to that
  mark booked nothing. The floor is stored once (`levelRewarded/floor`); for
  existing stores it is one below the lowest booked level. *Tests:*
  `ProgressionTests` (amounts, floor, lost levels, pay again).
- **Each milestone step pays once per period, and the wallet lists levels in
  order.** The one-time move of the month and year step ladders to periods
  dropped their reached marks but kept the coins, so steps of the running
  year were reached and paid a second time. On every milestone check,
  `MilestoneLedger.reconcile` now keeps one booking per ladder, step, and
  period (the one closest to the reached mark), removes the rest, and sets a
  step with a reached mark to today's reward; steps paid under earlier rules
  without a mark keep their amounts. In the wallet, bookings of the same
  moment go from the highest level or step down instead of in random order
  (`CoinLedgerOrder`). *Tests:* `ProgressionTests` (duplicate in one period,
  another year stays, same-moment order).
- **Abstinence savings, and wallet lines by kind.** An abstinence can show
  the money it saves: its form gains a "Savings" section with a switch, the
  price of one unit, the unit's name, and how long a unit lasted (hours,
  days, weeks), plus what that is per month. The detail view then shows the
  savings of the running run in large green figures and the total over all
  runs, where earlier runs count up to their relapse
  (`AbstinenceSavings`, `AbstinenceSavingsStore`). Nothing is booked. In the
  wallet every booking now reads "Kind: message" with the kind's symbol in a
  tinted circle: Milestone, Abstinence, Challenge, Level up, Shop, Birthday,
  or Other, told apart by the booking's reference and title
  (`CoinBookingClassifier`). *Storage:* a new link kind `abstinenceSavings`
  in the challenge records, so it travels in the backup; an old backup
  without it leaves savings off; no schema change. *Tests:*
  `AbstinenceSavingsTests` (amounts, total with relapses, backup round trip
  and removal, every wallet kind).
- **Cost ratios fill themselves in, depot rows show their kind, abstinence exceptions are back, and a random style.**
  - What: The cost ratio page fetches the TER of every fund without one from Yahoo Finance's fund profile; typed values are never overwritten. Depot position rows show a round symbol for ETF, stock, derivative, or crypto, the shares × price, and the average cost per share. An abstinence can again offer an exception in the shop through a switch in its form; Lifify creates and prices the reward at the bonuses of the last three reached steps, at least the first three. The style picker gains "Random", one style per launch. The Home freeze notice is one tappable tile with a short line per challenge.
  - Why: The cost ratio page stayed empty because nothing filled it; the shop exception was only reachable from the reward form; the depot list was plain text.
  - Effect: Most broad index funds get their ratio on opening; small thematic and Xtrackers funds stay open for manual entry. Storage: one new link kind `abstinenceExceptionOffer` in the challenge backup (no schema change); the style value "random" is stored in the existing key, and older versions read it as green. Tests: `anExceptionCostsTheLastThreeReachedStepsAtLeastTheFirstThree`, `theCostRatioIsReadFromYahoosFundProfile`, `positionsAreSortedIntoTheirKinds`, `randomShowsOneRealPaletteForTheWholeRun`.
- **Weekly streaks keep a fixed goal, and the depot's "today" shows today's move.**
  - What: A weekly challenge has a goal per week, typed by hand or read from its weekdays or linked events; a week below it spends one freeze per missing check-off (one of three done: two freezes) or, with too few freezes, breaks the streak. Freezes can be bought without limit. The finance overview values the running period today for the depot change.
  - Why: The goal came from a past week's calendar events, which are deleted when no training happened, so a missed week had no goal and the GYM streak never broke. The depot change used the period's end, a future day, where prices do not move without the return scenario, so it showed 0 %.
  - Effect: Streaks are recalculated from the start, so missed weeks now spend freezes or reset the streak. Storage: new link kind `weeklyTarget` in the challenge backup (no schema change). Tests: `missedWeeksSpendFreezesThenBreakTheStreak`, `weeklyQuotaResetsAfterFreezes`, `aGoalTypedByHandCountsAnyDay`, `theAutomaticGoalReadsWeekdaysOrTheBusiestWeek`, `theRunningPeriodShowsTodaysMoveNotZero`.
- **Home notices read as notifications and can be closed; abstinence exceptions have a limit.**
  - What: Notices and the evening wrap-up sit inside the welcome box under "Notices" with a count, each a tile in the style color with an x in the style color; a closed notice stays closed after a restart, and one that returns daily is back the next day. "Streak at risk" names the challenges and is one button to the shop, without its own buy button or check-off count. An abstinence's shop exception can be limited to a number per week or per month; its shop tile names the abstinence under an "Exception" tag and shows what is left, such as "2 of 3 left this week".
  - Why: A single notice did not look like a notification and could not be put away; exceptions could be bought without end, and their tile cut the name after "Exception:".
  - Effect: Storage: link kinds `dismissedNotice` and `abstinenceExceptionLimit` in the challenge backup (no schema change). Tests: `aClosedDailyNoticeIsBackTheNextDay`, `aOneTimeNoticeStaysClosedAndOldOnesAreForgotten`, `aWeeklyLimitStartsAgainOnMonday`, `aMonthlyLimitDoesNotResetAfterAWeek`, `aUsedUpExceptionCannotBeBought`.
- **Eight styles.**
  - What: Green, Blue, and Violet are now called Jade, Ocean, and Amethyst; Polar light (midnight, mint, ice blue), Sunset (coral, peach, sand), and Aurora (violet, pink, teal) are new, each with its own light and dark look and widget accent.
  - Why: More choice and names with more character.
  - Effect: The stored values "green", "blue", and "violet" stay, so saved choices and backups keep their style; older versions read the three new values as green.
- **All texts live in language files.**
  - What: The 1,670 texts of the app, the packages, and the widgets moved out of the code into `de.lproj` and `en.lproj` in LififyCore, one file per area (General, Finance, Challenges, Health). The code reads them through constants such as `Strings.Finance.costRatio`; texts with values are functions with numbered placeholders. Badge, weekday, muscle, and widget texts are keyed by their data. The language setting picks the folder; the widgets get it from their snapshot.
  - Why: Texts in the middle of the code were hard to find and change, and a further language needed edits everywhere.
  - Effect: Every screen shows the same texts as before. A text missing in a file shows marked with ⚠︎. No storage or backup change. Tests: `bothLanguagesHoldTheSameKeysAndPlaceholders`, `dataKeysFindTheirTexts`, `valuesFillTheirPlaceholdersInOrder`; the existing tests that compare texts pass unchanged.
- **Swipe between the pages of Health and Challenges, and no duplicate automatic challenges.**
  - What: A sideways swipe turns between Training and Nutrition in Health and between Challenges and Milestones; the switch stays on top and the pages scroll on their own. Automatic challenges (steps, calories) no longer offer "Save to Apple Reminders"; a copy that arose when that switch replaced their mark is merged back into the original on launch (`AutomaticChallengeRepair`): the original gets its mark back and the copy's check-offs, and the copy is deleted.
  - Why: Switching needed a tap at the top. Saving an automatic challenge with Reminders on gave it a reminder ID, so Lifify no longer found it and made a second "5,000 steps" and "Calorie deficit" with their own freezes.
  - Effect: One page per swipe, without tapping the tile under the finger. The duplicates in the shop and lists disappear on the next launch; history stays on the original. No schema or backup change. Test: `theOriginalGetsItsMarkBackAndTheCopyGoes`.
- **One-time challenges without a day, and a question before each check-off.**
  - What: The form of a one-time challenge has "On a day" with a date; off, the challenge shows on no day, and its Apple reminder gets no due date. A linked event sets the day, and a chosen day lists its events first. A tap on a challenge (board, history, calendar, Home notice) opens a small card with the coins, XP, and streak step; "Check off" is filled in the style color, "Cancel" is a grey plate, and taking a check-off back is red. Challenge tiles whose text is only the schedule line show XP, coins, and streak in one row below it instead of a column, and Home rows without a streak keep their coins at the right edge. On the first launch, one-time challenges whose day was only the moment they were made lose it once. Swiping from Training to Nutrition settles the day's coins only after the swipe.
  - Why: One-time challenges got the moment of their creation as day, so every new one stood under today. A single tap checked a challenge off by mistake. Settling the coins during the swipe made it stutter.
  - Effect: New one-time challenges wait on the board until they get a day; the check-off is one tap more but never by accident. The three copies of the check-off flow in Home, the board, and the calendar now share `ChallengeFinish.begin`. Storage: the optional `startDate` is now left empty for a one-time challenge without a day (no schema change; older versions read it as "no day" as well); the one-time repair is marked by the AppDefaults key `lifify.oneTimeDay.repaired`. Tests: `theQuestionNamesCoinsXPAndTheStreakStep`, `takingBackShowsTheBookedCoins`, `aOneTimeChallengeWithoutADayShowsOnNoDay`, `theCreationStampIsClearedOnceButChosenDaysStay`.

## Deutsch

### 0.7.2

#### Überblick

Version 0.7.2 liest die Mahlzeiten aus Yummai: Beim Öffnen wird das Ernährungs-Tagebuch geladen, und die Mahlzeiten in Lifify folgen ihm. Die Foto- und KI-Erfassung von Mahlzeiten entfällt. Dazu bekommt Lifify die Logik der Verbindung zu Ultron: eine verschlüsselte Stand-Datei, die Einträge, die Ultron hinterlässt, und einen Hinweis mit Rückgängig. Die Einstellungsseite ist eingebaut: Zahnrad in der Tableiste (ohne Text) → „Einstellungen“ → „Daten“ → „Ultron“, direkt unter „Automatische Sicherung“.

#### Alle Änderungen

- **Der Pausenton läuft ohne Mitteilung.** Das Ende einer Pause schickt keine
  Mitteilung mehr. Solange ein Training offen ist, hält Lifify eine
  Audio-Sitzung (Kategorie Wiedergabe, die mit anderem Audio mischt) mit einer
  stillen Schleife; der Hintergrundmodus `audio` hält die App bei gesperrtem
  Bildschirm am Laufen, und der gewählte Ton startet über die Audio-Hardware
  zur genauen Zeit (`RestAudio`, `RestAudioTiming`, LififyHealth). Er läuft
  trotz Stummschalter, über Bluetooth und über Musik, die nur für den Ton
  leiser wird. `RestTimerAlert`, seine Mitteilungstexte und die
  Vordergrund-Markierung im `NotificationCenterDelegate` entfallen. *Warum:*
  Ein Pop-up bei jeder Pause war nicht gewollt. *Wirkung:* ein Ton je Pause,
  auch in der offenen App. *Nebenwirkungen:* Die stille Schleife kostet im
  Training etwas Akku; nach einer Unterbrechung (Anruf, Siri) startet sie neu,
  und stoppt iOS sie, erklingt der Ton nur bei offener App; ein Ton, der mehr
  als 3 s zu spät käme, entfällt. *Speicher und Sicherung:* keine (die
  Tonwahl `restChimeSoundID` bleibt). *Tests:* `TimedRewardTests` (Zeitplan,
  später Ton, stille WAV-Datei). Die Audio-Sitzung selbst ist nicht durch
  einen Test abgedeckt.
- **Die Übungssuche empfiehlt Übungen aus vorhandenen Plänen.** Ein Abschnitt „Empfohlen“ oben listet die Übungen der anderen Pläne (auch eigene), die meistgenutzten zuerst, dann alphabetisch, damit sie schnell in einen neuen Plan oder ein laufendes Training kommen. Übungen, die schon im Plan oder Training sind, fehlen, und beim Suchen ist der Abschnitt ausgeblendet. *Speicher und Sicherung:* keine. *Tests:* `ExerciseSuggestionsTests` (Reihenfolge, Ausschluss, eigene Übungen, Grenze).
- **Ein laufendes Training lässt sich für dieses eine Training ändern.**
  Übungen lassen sich per Ziehen umordnen, entfernen und über die Übungssuche
  hinzufügen; der Plan bleibt, wie er ist (`WorkoutSessionEditing`). Eine
  hinzugefügte Übung startet mit 3 Sätzen à 8 Wiederholungen und 90 s Pause.
  *Speicher und Sicherung:* keine. *Tests:* `WorkoutSessionEditingTests`
  (Satz-IDs bleiben, Standard-Sätze, Live Activity folgt der Reihenfolge,
  Plan unberührt).
- **Neue Regel für mehr Gewicht; Wiederholungen in Reserve entfernt.** Das
  Gewicht steigt nur um eine Stufe, wenn die letzten drei Sessions dasselbe
  Höchstgewicht hatten und bei jedem Satz mit diesem Gewicht alle
  Ziel-Wiederholungen geschafft wurden. Nach einem Schritt nach unten beginnt
  das Zählen beim neuen Gewicht neu. Eine einzelne Session über dem Ziel und
  der Vorschlag, zum üblichen Gewicht zurückzugehen, entfallen; der Deload nach
  drei Sessions ohne Fortschritt bleibt. Wiederholungen in Reserve werden nicht
  mehr abgefragt oder genutzt; das gespeicherte Feld wird nur noch für alte
  Daten gelesen. Das ersetzt die Einträge aus 0.7.1 zum Gewichtsvorschlag und
  zu den Wiederholungen in Reserve. *Warum:* Eine gute oder eine leichtere
  Session soll das Gewicht nicht verschieben. *Speicher und Sicherung:* keine
  außer dem schreibgeschützten Altfeld `repsInReserve` (ältere Dateien öffnen
  weiter). *Tests:* `ProgressiveOverloadTests`, `WorkoutStartWeightTests`.
- **Der Gehaltszeitraum folgt der echten Zahlung.** Ein Zeitraum beginnt an dem
  Tag, an dem das Gehalt wirklich gebucht ist, nicht mehr nur am geplanten Tag
  (zum Beispiel „letzter Bankarbeitstag“). Warum: Kam das Gehalt einen Tag zu
  früh oder zu spät, stimmte die Zeitraumgrenze nicht. Wirkung: Finanzzeiträume,
  Home-Budget und der erste Zeitraum eines Bankimports nutzen dieselbe Regel
  (`SalaryPaydays`, LififyFinance).
  - Nur eine Einnahme, die dem Haupteinkommen zugeordnet ist, zählt (Absender-IBAN
    beim Import oder von Hand). Erstattungen, Buchungen in der Zukunft und
    nicht zugeordnete Buchungen verschieben nichts.
  - Die Buchung muss bis zu 10 Tage vor oder nach dem geplanten Tag liegen
    (weniger, wenn geplante Tage näher beieinander liegen). Pro geplantem Tag
    zählt nur die erste Buchung, ein Bonus nach dem Gehalt ändert also nichts.
    Bekannte Grenze: Eine zugeordnete Zahlung *vor* dem Gehalt startet den Zeitraum.
  - Ohne echte Buchung (noch nicht synchronisiert, nur Prognose) gilt der
    geplante Tag.
  - Vergangene Zeiträume folgen ebenfalls, alte Zeiträume verschieben sich also
    einmalig: Buchungen zwischen geplantem und echtem Tag wechseln den Zeitraum,
    Endsalden ändern sich. Zeiträume bleiben ohne Lücken und Überschneidungen
    (der vorherige endet am Vortag).
  - Es ändern sich keine gespeicherten Daten, also keine Migration. Tests: `SalaryPaydayTests`.
  - Der Startsaldo eines Zeitraums, der heute beginnt, enthält die gespeicherte
    Stand-Korrektur eines Bankimports nicht mehr. Sie ist der Stand am Ende ihres
    Tages und enthält das Gehalt des Tages schon, ein Zeitraum am Importtag zählte
    es also doppelt (`cashBalanceBeforePeriod`). Ein Startsaldo am Starttag bleibt
    drin. Tests: `PeriodStartDayTests`.
  - „Offen“ bei den Einnahmen wird jetzt je Prognose gezählt. Vorher wurde alles
    geplante gegen alles gebuchte Einkommen verrechnet, ein gebuchtes Gehalt
    verdeckte also jede andere Prognose (zum Beispiel Versicherungsauszahlungen
    oder Zinsen), und „Offen“ zeigte 0,00 €. Jetzt ist eine Prognose offen, bis
    ihr eine Buchung zugeordnet ist, und der Endsaldo folgt derselben Regel
    (`incomeFigures`, `incomeStillToReceive`). Einnahmen, die keine Prognose
    beansprucht, zählen nur als gebucht. Tests: `PeriodStartDayTests`.
  - Der offene Betrag der variablen Budgets wird je Budget gerechnet. Vorher
    wurden alle Budgets gegen alle Ausgaben zusammen verrechnet, ein überzogenes
    Budget verbrauchte also den Rest eines anderen. Jetzt behält jedes Budget
    seinen eigenen Rest (50 € drüber beim Essen senken die 150 € Freizeit nicht
    mehr). Offener Betrag und Endsaldo folgen derselben Regel, Ausgaben ohne
    Budget ändern nichts (`remainingVariableCents`, `remainingVariable`). Wirkung:
    Die Prognose ist vorsichtiger, wenn ein Budget überzogen ist. Test: `PeriodStartDayTests`.
- **Mahlzeiten-Favoriten sind aus der App entfernt.** Die Schnellauswahl über
  der Mahlzeitenliste (Favoriten, zuletzt gegessen), das Herz an jeder Mahlzeit
  und im Menü sowie die Nutzung der Favoriten durch die Siri-Mahlzeitenaktion
  sind weg, ebenso `MealFavorites.recent`, `contains`, `toggle`, `meal(from:)`
  und ihre Texte. *Warum:* Eine Mahlzeit ist nur ein Eintrag pro Tag. *Wirkung:*
  Siri trägt eine Mahlzeit mit dem genannten Namen und den Kalorien ein. Die
  gespeicherten Favoriten (`StoredMealFavorite`) bleiben ungenutzt in der
  Datenbank und in Backups; keine Migration nötig, alte Stores und Backups
  öffnen weiter, der Backup-Rundlauf behält seinen Test
  (`favoritesSurviveAHealthBackup`).

- **Mahlzeiten kommen aus Yummai.** Liegt ein Yummai-Schlüssel im
  Schlüsselbund, lädt die App beim Öffnen das Yummai-Ernährungs-Tagebuch
  (`YummaiSync`, `YummaiClient`, LififyHealth) und gleicht die Mahlzeiten in
  Lifify damit ab.
  - Der Abruf folgt der Yummai-Anleitung: `GET` mit dem Zeitraum `from` und
    `to`, der Schlüssel nur im Header `Authorization: Bearer`, nie in der URL,
    im Code, in einer Sicherung oder in einem Log. Nur Status 200 zählt; die
    anderen Codes (400, 401, 429, 500) beenden den Abgleich und ändern nichts.
  - Das erste Startdatum ist der Tag nach der letzten alten Mahlzeit, aber
    nicht nach heute und höchstens 93 Tage zurück. Es wird gespeichert, und
    davor wird nie etwas geladen. Ältere Mahlzeiten (auch die per Foto) bleiben
    deshalb, wie sie sind.
  - Bei jedem Öffnen lädt die App ab sechs Tage vor dem letzten erfolgreichen
    Abgleich bis heute, in Blöcken von höchstens 93 Tagen, die lückenlos
    aufeinander folgen. Nach einer langen Pause bleibt keine Lücke.
  - Ein geladener Zeitraum ersetzt nur die Yummai-Mahlzeiten darin: Eine in
    Yummai gelöschte Mahlzeit verschwindet, eine geänderte wird aktualisiert,
    und ein zweiter Abruf legt kein Doppel an (Abgleich über die Yummai-Kennung).
    Mahlzeiten von Hand oder per Foto bleiben unberührt. Eine Antwort mit
    `truncated` true wird nie übernommen; der Block wird halbiert und neu geladen.
  - Eine Yummai-Mahlzeit ist in Lifify nur lesbar (kein Ändern, kein Löschen).
    Eine Mahlzeit, die in Yummai erst nach dem Sechs-Tage-Fenster gelöscht
    wird, bleibt in Lifify stehen.
  - Nach einer Änderung werden Kalorien-Challenge und Tagesbelohnungen neu
    abgerechnet; Tagessummen und Widgets folgen.
  - Speicher: `StoredMeal` bekommt die optionale `yummaiID` (Schema V11,
    leichtgewichtige Stufe von V10, das alte `StoredMeal` ist in
    `LififySchemaV3` eingefroren); `MealRecord` trägt sie als optionales Feld
    in der Sicherung, und die neue Quelle `yummai` wird wieder gelesen. Tests:
    `YummaiSyncTests` (gelöschte Mahlzeit verschwindet, manuelle bleibt, kein
    Doppel, Fehler ändert nichts, lange Pause ohne Lücke), `YummaiClientTests`
    und `YummaiStorageTests` (ein mit dem 0.7.1-Schema geschriebener Bestand
    öffnet sich und behält seine Mahlzeiten; Sicherungs-Rundlauf). Startdatum
    und letzter Abgleich gehören zum Gerät und stehen nicht in einer Sicherung.
  - Das Schlüsselfeld liegt unter Einstellungen → Gesundheit.

- **Mahlzeitenfotos und die Gemini-Lesung sind weg.** Mahlzeiten kommen jetzt
  aus Yummai, aus einem Barcode oder von Hand. Entfernt: die Knöpfe für Foto und
  Galerie in der Ernährungsansicht, die Fotoprüfung im Mahlzeiten-Editor
  (Rückmeldefeld, „Foto prüfen“, „Stimmt“), der Gemini-Dienst mit seinem Prompt
  (`MealRecognition`), der Gemini-Schlüssel und der Schalter „neue Fotos in der
  Galerie sichern“ unter Einstellungen, Gesundheit, sowie ihre Texte auf Deutsch
  und Englisch. Die Gemini-Anfrage und ihre Google-Adresse verschwinden aus App
  und README. Ältere Mahlzeiten bleiben, wie sie sind: `photoName`, `note` und
  `correction` bleiben im Modell, in der Datenbank und in Sicherungen, und eine
  Foto-Mahlzeit lässt sich weiter ändern und löschen (ihre Fotodatei geht mit).
  Bewusst behalten: `CameraCapture` und `MealPhotoFit` (das Profilbild nutzt
  sie), die Kameraberechtigung (Profilbild und Barcode; der Text nennt keine
  Mahlzeiten mehr) und der Barcode-Scanner. Ein Gemini-Schlüssel, der schon im
  Schlüsselbund liegt, bleibt dort ungenutzt. Tests: `ManualMealTests`
  (anlegen, ändern, löschen von Hand, Fast-Food-Erstattung, alte Foto-Mahlzeit
  behält ihre Felder und bleibt änderbar).

- **Verschlüsselte Dateien für Ultron.** `LififyCore` kann jetzt
  die Dateien versiegeln und öffnen, die Lifify und Ultron später über iCloud
  Drive teilen (kein Server). Noch wird nichts geschrieben oder gelesen, keine
  Ansicht nutzt es. Der Code hat 26 Zeichen (`UltronCode`, angezeigt als
  `ABCDE-FGHJK-LMNPQ-RSTUV-WXYZ2-3`); der Schlüssel ist SHA-256 über
  `lifify-ultron-1:` und den Code; das Verfahren ist ChaCha20-Poly1305 aus
  CryptoKit, die Datei also Nonce, Geheimtext und Prüfwert (`UltronBox`). Die
  Zusatzdaten sind `state` für `Lifify.box` und `entry:<id>` für einen Eintrag,
  damit sich keine Datei als andere ausgeben lässt. `UltronState` und
  `UltronEntry` tragen das JSON der Bauanleitung; leere Werte fehlen in der
  Datei und werden nie als null geschrieben. Tests: `UltronBoxTests` (die
  Referenzbytes öffnen, falscher Code oder falsche Zusatzdaten scheitern, ein
  geändertes Byte fällt auf, das Beispiel der Anleitung lässt sich verlustfrei
  lesen, versiegeln und öffnen). Keine Änderung an Speicher oder Sicherung.

- **Der Stand für Ultron.** `UltronStateBuilder` macht aus der
  Datenbank den Inhalt von `Lifify.box`: eine Übersicht, die Bereiche, die die
  Person eingeschaltet hat, die erlaubten Aktionen und die letzten Ergebnisse.
  Jeder Bereich hat einen eigenen Schalter; ein ausgeschalteter Bereich fehlt in
  der Datei. Noch wird keine Datei geschrieben.
  - Nie in der Datei: Notizen, IBANs (auch in Titeln, ersetzt durch `[IBAN]`),
    die Namen von Personen (ersetzt durch „Person 1“, „Person 2“, je Name stabil
    auf diesem Gerät, nicht in einer Sicherung) und der Titel einer
    Abstinenz-Challenge außerhalb ihres eigenen Bereichs.
  - Beträge sind Euro, aus Cent über `Decimal` gebildet (1.999.999 Cent sind genau
    19999.99). `amount` ist, was Ultron addiert; eine Umbuchung zwischen eigenen
    Konten, ein Depotkauf und eine Kontostandskorrektur tragen stattdessen
    `moved`. Eine auf mehrere Budgets geteilte Ausgabe hat je Anteil eine Zeile
    mit gleicher id.
  - Bereiche: Buchungen (24 Monate), Budgets, Fixkosten, erwartete Einnahmen,
    Konten, Depot, Einkaufsliste, Schulden, geteilte Ausgaben, Challenges,
    Challenge-Verlauf, Coins, Training, Mahlzeiten, Schritte, Abstinenz,
    Stimmung und Körper. Konten, Depot, Abstinenz, Stimmung und Körper tragen
    `ask`; die letzten drei sind `local`. Gleiche Namen bekommen eine Nummer
    („Sparen“, „Sparen (2)“).
  - Die Übersicht enthält nur Werte eingeschalteter Bereiche und keine
    Kontostände. `actions` nennt nur, was erlaubt und möglich ist: ohne den
    Schalter „Ultron darf eintragen“ nichts, Buchungsaktionen nur mit einem Konto.
  - Neue Texte für das Modell und die Rückfragen an die Person stehen in den
    Sprachdateien (`ultron…`). Tests: `UltronStateTests`.

- **Die Ultron-Seite ist nach Zustand sortiert, der Yummai-Schlüssel zieht zu
  Gesundheit.** Solange Code und Ordner nicht gesetzt sind, zeigt die Seite nur
  zwei Schritte: erst den Code, dann den Ordner. Sind beide gesetzt, stehen dort
  der Status („Verbunden“, letzter Stand, Fehler), die Hinweise, „Ultron darf
  eintragen“ und die Bereiche in drei Gruppen (Finanzen, Challenges, Gesundheit),
  je mit einem Knopf „Alle aus“. „Alle an“ gibt es nicht, damit ein Tipp nie mehr
  freigibt, als die Person gewählt hat. Code, Ordner und „Trennen“ liegen auf
  einer Seite „Verbindung“ unter den Gruppen.
  - Das Feld für den Yummai-Schlüssel steht jetzt unter Einstellungen →
    Gesundheit in einem eigenen Abschnitt. Der Schlüssel bleibt unter demselben
    Namen im Schlüsselbund (`YummaiKey.account`); ein früher gespeicherter
    Schlüssel wird ohne Migration gefunden.
  - Keine Änderung an Speicher oder Sicherung. Tests: `UltronAreaGroupTests`
    (jeder Bereich liegt in genau einer Gruppe, „Alle aus“ lässt andere Gruppen
    in Ruhe, Einrichtungszustand).

- **Lifify schreibt den Stand für Ultron.** Sind ein
  Code und ein Ordner gesetzt, schreibt Lifify die verschlüsselte Datei
  `Lifify.box`, wenn die App in den Hintergrund geht (mit Zusatzzeit von iOS und,
  wenn eingeschaltet, den Schritten aus Apple Health), und nach einer Buchung ohne
  sichtbare App, höchstens alle 30 Sekunden. Die Einstellungsseite ist eingebaut: Zahnrad in der Tableiste (ohne Text) → „Einstellungen“ → „Daten“ → „Ultron“, direkt
  unter „Automatische Sicherung“; sie nutzt `UltronSettings` (Code, Ordner, ein
  Schalter je Bereich,
  „Ultron darf eintragen“, letzter Stand, letzter Fehler, Trennen) und
  `UltronFolder` (der gewählte Ordner als Lesezeichen, Dateien über einen
  File-Coordinator wie bei der automatischen Sicherung).
  - Zuerst ist alles aus: kein Bereich ist eingeschaltet, Ultron darf nicht
    eintragen. Ohne Code, Ordner oder eingeschalteten Bereich wird nichts
    geschrieben.
  - Der Code liegt im Schlüsselbund dieses Geräts. Ordner, Schalter, Daten,
    Personennummern, letzte Ergebnisse und erledigte ids sind Gerätezustand und
    stehen nicht in Sicherungen. „Trennen“ entfernt Code, Ordner, `Lifify.box` und
    die Daten; die Schalter bleiben.
  - Eine kurze Aktualisierung im Hintergrund behält die Schritte des letzten
    vollen Schreibens. Ein fehlender Ordner wird als Grund des letzten Fehlschlags
    gemerkt.
  - Tests: `UltronWriterTests`.

- **Lifify übernimmt Einträge von Ultron.** Kommt
  die App in den Vordergrund, prüft Lifify den Ordner `Eingang`
  (`UltronInbox.run`) und führt aus, was Ultron dort ablegt: Buchung eintragen,
  ändern und löschen, Challenge anlegen und abhaken, Einkauf eintragen und
  markieren, Schuld eintragen und begleichen. Danach schreibt es `Lifify.box`
  neu, damit Ultron das Ergebnis in `done` findet.
  - Je Datei in der Reihenfolge der Namen: Eine Datei, die sich nicht öffnen lässt
    (falscher Code oder beschädigt), bleibt im Ordner und wird gezählt
    (`UltronSettings.unreadableEntries`). Eine schon erledigte id löscht nur die
    Datei. Ein Eintrag über 30 Tage wird abgelehnt. Die id wird vor der Änderung
    gemerkt, die Datei danach gelöscht; ein Absturz dazwischen verliert höchstens
    einen Eintrag, bucht aber nie doppelt.
  - Nur was die Person erlaubt hat: „Ultron darf eintragen“ und der Bereich
    müssen an sein, die Felder vollständig und richtig getippt (Text bis 200
    Zeichen, Beträge bis 10 Mio. Euro, Tage als `yyyy-MM-dd`). Ein abgelehnter
    Eintrag ändert nichts und bekommt einen Satz in `done`. Die Sätze enthalten
    keine Namen und keine IBAN.
  - Es gibt eine Buchungslogik: Buchungen laufen wie im Formular über
    `TransactionFormViewModel`, das Abhaken über `SiriActions`, eine neue
    Challenge über den neuen `ChallengeFieldsWriter`, den auch das
    Challenge-Formular für seine einfachen Felder nutzt. Eine neue Challenge
    bekommt die Vorgaben des Formulars (keine Serie, mittlere Schwierigkeit, bei
    Wiederholung eine Meilensteinleiter), aber keine Apple-Erinnerung.
    „Person n“ wird zurück auf den echten Namen gelegt; erzeugte Buchungen
    (Depot, Zinsen, Korrekturen) kann Ultron weder ändern noch löschen.
  - Tests: `UltronInboxTests` (13: jede Aktion gültig und ungültig, ein
    Datensatz, der weg ist, doppelte id, Absturz zwischen Speichern und Löschen,
    zu alt, nicht erlaubt, nicht lesbare Datei).

- **Hinweis „Von Ultron eingetragen“ mit Rückgängig.** Jeder Eintrag, den Lifify von Ultron übernimmt, hinterlässt einen
  Hinweis (`UltronNoticeStore`), der offen bleibt, bis die Person ihn schließt; die
  letzten 20 bleiben. Eine neue Buchung, Challenge, Einkaufszeile oder Schuld lässt
  sich mit `undo` zurücknehmen; das löscht den Datensatz so wie die Listen. Eine
  Änderung, ein Abhaken oder eine Markierung hat kein Rückgängig. Ist der
  Finanzbereich gesperrt, zeigt `UltronNotice.text(locked:)` Buchungen und Schulden
  ohne Betrag. Die offenen Hinweise stehen oben auf der Ultron-Seite, der neueste
  zuerst, jeder mit Datum, „Rückgängig“ (nur bei neuen Datensätzen) und einem x
  zum Schließen; ist der Datensatz schon weg, sagt die Seite das.
  - Das Löschen einer Challenge ist aus der Challenge-Liste in
    `ChallengeDeletion` gewandert, damit Liste und Rückgängig es teilen.
  - Tests: `UltronInboxTests` (der Hinweis je Eintrag, keine Beträge bei Sperre,
    Rückgängig aller vier neuen Datensätze, Rückgängig eines schon gelöschten,
    die Grenze von 20, Challenge löschen samt Abhakungen).
- **Die Abhak-Karte lässt den Tag wählen.** Bisher ließ sich ein vergangener
  Tag nur über Kalender oder Challenge-Board abhaken. Jetzt hat die Karte eines
  neuen Abhakens (Home, Board, Kalender) eine Tageszeile: „Heute“, „Gestern“ und
  eine Datumswahl für jeden früheren Tag, ohne Grenze zurück und nie in die
  Zukunft. Titel, Coins, XP und Streak-Schritt folgen dem gewählten Tag. Jeder
  Tag geht, fällig oder nicht; Streak und Coins zählen wie an diesem Tag (die
  Streak bis zu diesem Tag bestimmt den Faktor), und eine Lücke in der Streak
  schließt sich. Nicht angeboten bei automatischen Challenges (Schritte,
  Kalorien), Sport mit verknüpftem Training und Abstinenz, und auch nicht, wenn
  der Tipp ein Abhaken zurücknehmen würde.
  - Ein Tag mit schon vorhandenem Haken ist nicht wählbar (keine zweite
    Auszahlung, kein stilles Zurücknehmen); eine einmalige Challenge, die an
    einem Tag erledigt ist, lässt sich nicht an einem anderen abhaken.
  - Korrektur: Ein Abhaken an einem früheren Tag speicherte die verbrauchten
    Freezes nur bis zu diesem Tag, die Freezes späterer Tage wirkten wieder frei.
    Sie werden jetzt bis heute gezählt (`ChallengeService.toggleCompletion`). Ein
    Freeze, den eine geschlossene Lücke nicht mehr braucht, kommt von selbst
    zurück, weil Freezes aus den Haken abgeleitet werden. Schon gezahlte Coins
    späterer Tage bleiben, wie sie sind.
  - Die drei Kopien des Fragecodes (Home, Board, Kalender) wurden zu einem
    `CheckOffRequest.make`; neue Regel `ChallengeFinish.dayChoice`.
  - Keine Änderung an Speicher oder Backup. Tests: `CheckOffAndDayTests` (freier
    Tag, gleicher Tag, einmalige Challenge, Abhaken rückwirkend mit gespeicherten
    Freezes).

### 0.7.1

#### Überblick

Version 0.7.1 gestaltet Home und seinen Kalender neu (Wochenleiste, Monatsraster, Einstellung für den Startmodus), setzt vor Shop-Käufen eine Bestätigung und erlaubt deren Rückgabe im Wallet, zeigt im laufenden Training die Muskelgruppe, rundet die Übungskarten, fragt vor dem Abbrechen am X nach und schlägt Gewichte nach einer Regel vor, bietet den Tagesabschluss von 20:00 bis 3:00 an, zeigt die Spanne der Depot-Kurszeiten, verteilt Mitteilungen einzeln über Nachmittag und Abend, ergänzt kurze Animationen in der ganzen App, bucht gekaufte Knock-outs als Käufe, lässt den Pausen-Timer über Musik und im Hintergrund hören, lässt Belohnungen nach Zeit kaufen, behält eingetippte Rebalancing-Ziele, lädt Depotkurse bei der Rückkehr neu, richtet das nächste Training nach erholten Muskeln, lässt spätere Level länger dauern, kostet die Abstinenz-Ausnahme nach dem ganzen Lauf, zeigt das Ergebnis von Derivate-Verkäufen, fordert nach Bankmitteilungen zum Import auf, gibt Challenges eine Priorität, die die Liste ordnet, legt Shop-Ausnahmen und Streak-Freezes in zugeklappte Abschnitte mit Verlaufsfarben für Belohnungen, und die Infoblasen lesen sich in Zeilen mit fetten Stichworten.

#### Alle Änderungen

- **Mitteilungen kommen einzeln und meist nachmittags.** Bisher waren alle
  Erinnerungen an offene Challenges („Wartet auf Haken“) auf 20:00 gelegt und
  kamen gleichzeitig. Jetzt plant ein gemeinsamer Planer (`NoticeSchedule`,
  LififyCore) alle offenen Mitteilungen zusammen:
  - In der Ruhezeit kommt nichts. Sie ist standardmäßig 00:00 bis 06:00 und
    darf über Mitternacht gehen; eine Mitteilung, die dorthin fiele, rückt auf
    deren Ende oder später.
  - Ruhezeit und Stundengrenze sind unter Einstellungen > Allgemein >
    Mitteilungen > „Ruhezeit und Takt“ einstellbar: Ruhezeit ab und bis (volle
    Stunden; gleiche Werte heißen keine Ruhezeit) und Mitteilungen pro Stunde
    (1 bis 4, Standard 2). Eine Änderung plant alle offenen Mitteilungen neu.
  - Zwischen zwei geplanten Mitteilungen liegen mindestens 60 / N Minuten,
    innerhalb von 60 Minuten höchstens N (N ist die Einstellung; standardmäßig
    30 Minuten und zwei pro Stunde), über alle Arten hinweg (Briefing,
    Challenge-Erinnerungen, Serien-Warnungen, Boni, Vertrags- und
    Geburtstagshinweis, Rückblick). Reaktions-Mitteilungen zählen nicht dazu.
  - Die meisten kommen zwischen 14:00 und 22:00; dieses Fenster bleibt fest.
    Eine Mitteilung, die außerhalb gewünscht ist, rückt in diesen Bereich; nur
    Hinweise mit natürlicher Morgenzeit (Geburtstag, Vertragshinweis) dürfen
    zwischen 06:00 und 22:00 bleiben.
  - Eine Sport-Challenge mit Kalendereintrag erinnert 15 Minuten vor dem Beginn
    des Termins, auf die Minute genau. Fällt diese Minute in die Ruhezeit,
    kommt die Erinnerung am Vorabend um 20:00.
  - Feste Zeiten: Briefing und Abend-Rückblick kommen exakt zur eingestellten
    Zeit, auch in der Ruhezeit. Sie werden nie verschoben, halten aber ihren
    Platz, damit andere Mitteilungen Abstand halten. Der Pausen-Timer eines
    laufenden Trainings bleibt exakt. Der Start eines verknüpften Termins darf
    der Planer weiter leicht verschieben.
  - Reaktions-Mitteilungen (Boni, Level- und Meilenstein-Hinweise,
    Budget-Warnungen, Preiserhöhungen) antworten auf die eigene Aktion. In der
    Ruhezeit warten sie und kommen zu deren Ende (Kalenderzeit), im Abstand von
    10 Sekunden; sie bleiben außerhalb der Stundengrenze.
  - Ist ein Tag voll, entfallen Erinnerungen, die nur an ihrem Tag zählen, die
    unwichtigste zuerst (Serien-Warnung, offene Challenge, Tagesbilanz). Boni,
    Rückblicke und Erinnerungen rutschen auf den nächsten Tag, bis zu zwei
    Tage.
  - Der tägliche Abend-Rückblick behält die eigene Zeit des Nutzers; andere
    Mitteilungen halten Abstand zu ihm.

  Jede neue oder neu geplante Mitteilung wird zusammen mit allen offenen
  geplant, die Grenzen gelten also über alle Arten hinweg. Jede geplante
  Mitteilung trägt Art und Wunschzeit im Inhalt (`lifify.noticeKind`,
  `lifify.noticeWanted`), eine Neuplanung bleibt dadurch stabil.

  *Warum:* Die eigene gewählte Zeit muss gelten; Reaktionen nachts störten; die
  Grenzen sind persönlich. *Wirkung:* Mit Standardwerten ändert sich nur, dass
  das Briefing nie verschoben wird und Reaktionen in der Nacht bis 06:00
  warten.

  *Speicher:* neue Schlüssel `lifify.quietStartHour`, `lifify.quietEndHour`
  und `lifify.noticesPerHour` (Standard wie bisher), im Gesamt-Backup
  (`BackupDefaults.appKeys`). Keine Datenbankänderung.

  *Tests:* `NoticeScheduleTests` (Briefing wird nie verschoben, Reaktion wartet
  bis zum Ende der Ruhezeit, Fenster über Mitternacht, Grenze 1 und 4,
  Standardwerte, Backup-Schlüsselliste, dazu Ruhezeit, Abstand, zwei pro
  Stunde, Fenster 14 bis 22, Sport vor Termin, Verschiebung in den Folgetag,
  Reihenfolge bei vollem Tag, Pausen-Timer unberührt, Abstand bei Serien) und
  die bestehende Rundreise in `BackupCompletenessTests`, die jeden App-Schlüssel
  setzt.

- **Home: Kopfbereich, Budget und Kalender neu geordnet; Woche ist der
  Standard.** Home zeigt einen eigenen großen Titel „Übersicht“ (EN „Home“)
  nah am oberen Rand, ohne den zusätzlichen Abstand der Systemleiste, und
  darunter eine
  Kachel: „Willkommen zurück, <Vorname>“ mit dem Level und, falls vorhanden,
  den Mitteilungen (Import-Erinnerung, Tagesabschluss, Freeze, Belohnungen).
  Das große Zeitraum-Label (Gehaltsperiode oder Monat) und die zwei Pfeile
  entfallen; `HomePeriodTitle` und seine Tests sind entfernt. Die Einstellung
  „Gehaltsperiode / Kalendermonat“ bleibt unverändert und steuert weiter das
  Budget. Darunter zwei Bereiche mit eigener kleiner Überschrift und Symbol
  in der Akzentfarbe: „Budget“ (Karte in der zweiten Farbe des Stils) und
  „Kalender“ (Auswahl des Modus, Streifen oder Raster, Tageskarte). Die Budgetkarte steht
  wieder über dem Kalender. *Navigation ohne Pfeile:* Im Tagesmodus wechselt
  ein Wisch auf der Tageskarte den Tag mit derselben Schiebe-Animation
  (Bewegung reduzieren: Einblenden); ein Tipp auf den Wochentag und das Datum
  springt zu heute. Wochenstreifen und Monatsraster wechseln Woche und Monat
  per Wisch; die Wischregel steht in `HomeCalendar.swipeStep`. *Tageswerte:*
  In jedem Modus gehören Buchungen, Schritte und Trainings darunter zum
  gewählten Tag. Im Monatsmodus zeigt die Schrittkarte zusätzlich die
  Monatssumme und den Tagesdurchschnitt (über Tage mit Daten; der heutige,
  noch unfertige Tag zählt nicht mit, wie in der Schrittstatistik). Regeln in
  `HomeBookings` und `HomeSteps`. *Neue Einstellung „Ansicht auf Home“*
  (Einstellungen › Erscheinungsbild): Tag, Woche oder Monat, Standard Woche.
  Home öffnet sich in diesem Modus; Wechseln auf Home ändert ihn nicht. Der
  Schlüssel `lifify.home.defaultMode` gehört zum Backup „ganze App“
  (`BackupDefaults.appKeys`); keine Schemaänderung. *Warum:* Der gewählte Tag
  soll seine eigenen Werte zeigen, und Woche soll die Startansicht sein.
  *Auswirkung:* Die Werte folgen in jedem Modus dem gewählten Tag; die
  Einstellung bestimmt nur den Modus beim Öffnen. *Tests:* `HomeCalendarTests`
  (Standardmodus, Wischschritt, Buchungen des Tages, Schrittwerte,
  Backup-Schlüssel); der Kreislauf-Test der ganzen App und ein
  Mitgliedschaftstest decken den Schlüssel ab.

- **Gekaufte Belohnungen lassen sich im Wallet zurückgeben.** Unter Wallet >
  Transaktionen zeigt ein Wischen auf einen Shop-Kauf „Löschen“. Das gibt den
  Kauf zurück: Coin-Buchung und Kaufeintrag verschwinden, die Coins kommen
  zurück; eine einmalige Belohnung kehrt in den Shop zurück, und die
  Abstinenz-Ausnahme, die der Kauf erfasst hat, wird entfernt. Nicht
  zurückgebbar: verdiente Coins und Streak-Freezes (ein Freeze kann schon
  verbraucht sein und ist nicht sicher umkehrbar). *Warum:* Ein versehentlicher
  Kauf ließ sich nicht rückgängig machen. *Auswirkung:* Die Rückgabe liegt ein
  Wischen entfernt. Logik: `ChallengeService.refund(transaction:context:)` und
  `isRefundable` in LififyChallenges. Keine Schema- oder Backup-Änderung. Tests:
  `RewardRefundTests` (Coins zurück, Zeitpreis, einmalige Belohnung zurück,
  Ausnahme entfernt, verdiente Coins und Freezes abgelehnt).

- **Der Kauf einer Belohnung fragt zuerst.** Ein Tipp auf „Einlösen“ bei einer
  Belohnung mit festem Preis (auch Abstinenz-Ausnahmen) öffnet dasselbe Fenster
  wie bei Zeit-Belohnungen: Titel, Preis, „<Belohnung> für <n> Coins einlösen?“
  und Abbrechen. *Warum:* Ein versehentlicher Tipp buchte sofort Coins.
  *Auswirkung:* Nur der Tipp im Shop fragt; der automatische Fast-Food-Kauf
  bucht weiter ohne Dialog, Streak-Freezes bleiben wie sie sind. Keine
  Änderung am Speicher.

- **Shop: Ausnahmen, Freezes und Verlaufsfarben.** Streak-Freezes und
  Abstinenz-Ausnahmen haben je einen eigenen Abschnitt im Shop, zu bis zum
  Tippen auf die Überschrift; nur die übrigen Belohnungen bleiben im Raster,
  und ein Shop nur mit Ausnahmen ist nicht leer. Der Bereich „Belohnungen“
  bekommt dieselbe einklappbare Überschrift mit Geschenk-Symbol, standardmäßig
  offen. Ausnahmen entstehen nur noch über den Abstinenz-Schalter „Ausnahme im
  Shop“: Die Auswahl im
  Belohnungsformular entfällt, Speichern rührt die Verknüpfung nicht mehr an,
  Löschen entfernt sie weiter. Belohnungen, die über die alte Auswahl
  verknüpft waren, werden beim Start einmalig zum geführten Angebot ihrer
  Abstinenz (Lifify setzt Titel und Preis); führt eine Abstinenz schon ein
  Angebot, bleibt die weitere Belohnung wie bisher verknüpft. Belohnungsfarben
  sind Verläufe aus zwei Farben (acht, wie die App-Themes) statt
  Einzelfarben, und das Formular ist wie das Challenge-Formular geordnet:
  Titel, Symbol, Farbe, dann der Rest; das Formular liegt in einer eigenen
  Datei. *Warum:* Der Shop war lang, und eine Ausnahme ließ sich an zwei
  Stellen anlegen. *Auswirkung:* Alte Farben ergeben den Verlauf an gleicher
  Stelle; der alte Standard wählt weiter nach ID. *Speicher:* kein
  Schemawechsel; `RewardItem.colorHex` enthält `#RRGGBB,#RRGGBB` und liest
  weiter eine einzelne Farbe (`RewardColor`). Die einmalige Übergabe läuft über
  `DataMigrationRecord` mit dem Bereich `exceptionOffers.v7a`
  (`LegacyDataMigration.adoptExceptionOffers`). Tests: `RewardExceptionTests`
  (Farbzuordnung, Übernahme, vorhandenes Angebot, zweimal, archivierte
  Challenge, einmalig).

- **Challenges haben eine Priorität.** Jede Challenge ist Niedrig, Mittel oder
  Hoch, gesetzt im Formular direkt unter der Schwierigkeit, mit einem „i“, das
  die Regel erklärt. Die XP, die ein Abhaken bringt, stehen jetzt unter
  „Weitere Einstellungen“. In den Challenge-Zeilen steht zuerst die Priorität,
  dann die Wiederholung, dann Tage oder Uhrzeit, und die Minuten zuletzt, alle
  Teile getrennt durch „ · “, z. B. „Hoch · Wöchentlich · Do · 30 Minuten“;
  eine einmalige Challenge zeigt nur ihre Priorität und, falls gesetzt, ihre
  Minuten. In jedem Abschnitt der Liste (Abstinenz, Sport, jede eigene
  separate Kategorie, Weitere) steht Hoch zuerst, dann Mittel, dann Niedrig;
  bei gleicher Priorität gehen die Titel von A bis Z
  (`ChallengeSections.ordered`). Vorher folgte die Liste dem Erstellungsdatum,
  die neueste zuerst. Angeheftete Challenges bleiben wie bisher oben. *Warum:*
  Wichtige Challenges sollen zwischen vielen anderen nicht untergehen. Die
  Priorität steht neben der Schwierigkeit, zu der sie gehört, und die XP
  braucht man selten im Hauptteil des Formulars. *Auswirkung:* Die Reihenfolge
  der Liste richtet sich nach Priorität und Titel; bestehende Challenges sind
  Mittel und stehen also nach Titel, bis eine Priorität gesetzt wird.
  *Speicher:* ein neues Feld `ChallengeItem.priorityRaw` (Standard `medium`)
  in Schema V10 mit einer leichtgewichtigen Stufe V9 → V10; die Schemas V4 bis
  V9 nutzen jetzt eine eingefrorene Kopie der Challenge aus 0.7.0
  (`LififySchemaV4.ChallengeItem`), so behalten ältere Stores ihr genaues
  Modell. Der Backup-Satz einer Challenge trägt die Priorität als achten Text;
  ein Backup ohne sie stellt Mittel her. Test: `ChallengePriorityTests`
  (Reihenfolge je Abschnitt, Pins unberührt, 0.6.0-Store öffnet mit Mittel,
  Backup-Kreislauf, 0.6.0-Backup ergibt Mittel), `ReleaseFixtureTests`,
  `SchemaMigrationTests`, `DataMigrationTests`, `BackupCompletenessTests`.
  *Reihenfolge der Zeile:* Die Minuten standen zwischen Wiederholung und
  Tagen, und die Teile waren an einer Stelle mit „ - “, an einer anderen mit „
  · “ verbunden; jetzt ist jeder Teil ein eigener Eintrag, die Dauer steht
  immer zuletzt. Test: `ChallengeRowCaptionTests` (wöchentlich donnerstags mit
  fünf Minuten, einmalig mit Minuten, täglich ohne Minuten, mehrere Tage).

- **Animationen in der ganzen App.** Zahlen rollen ihre Ziffern, wenn sie sich
  ändern: Nettovermögen, Kontosummen, Depotwert, die Budgetkarte auf Home,
  Coin-Guthaben und Shop-Preise, Level, Streaks und Schritte. Beim Abhaken
  einer Challenge hüpft das Haken-Symbol, es gibt ein leichtes Haptik-Signal,
  und die Karte rückt mit einer kurzen Feder in den erledigten Zustand. Ein
  Kauf im Shop lässt die Kachel einmal pulsieren und spielt ein
  Erfolgs-Haptik-Signal; das Guthaben rollt nach unten. Beim Erreichen eines
  Levels erscheint kurz „Level N“: es springt ein und blendet nach etwa 1,5 s
  aus. Im laufenden Training färbt ein abgehakter Satz seine Zeile grün, mit
  leichtem Haptik-Signal, und der Pausentimer ist ein Fortschrittsring.
  Buchungslisten animieren neue und gelöschte Einträge; die Schritte-Diagramme
  und das Depot-Vergleichsdiagramm zeichnen sich beim ersten Erscheinen einmal
  ein. *Warum:* Die App soll sich lebendig anfühlen, im Geist des Umschalters
  Tag, Woche, Monat. *Auswirkung:* nur Darstellung, keine Änderung an Logik
  oder gespeicherten Daten. Jede Animation ist kurz (etwa 0,25 bis 0,4 s) und
  wird bei „Bewegung reduzieren“ zu einer Überblendung oder entfällt. Das
  Level-Overlay erscheint nur für ein Level, dessen Belohnung nach der ersten
  Prüfung auf einem Gerät neu gutgeschrieben wird, nie beim App-Start
  (`LevelCelebration.levelToCelebrate`). *Speicher:* keiner. *Tests:*
  `LevelCelebrationTests` (die erste Prüfung feiert nie, kein Level zeigt
  nichts, das höchste von mehreren Leveln, Ankündigung und Schließen).

- **Belohnungen nach Zeit kaufen.** Eine Belohnung lässt sich in ihrem
  Formular auf „Nach Zeit kaufen“ stellen. Ihr Preis gilt dann pro Stunde, und
  Einlösen öffnet eine Karte mit einem Regler von 5 Minuten bis 8 Stunden in
  15-Minuten-Schritten (5, 15, 30 … 480), die die Kosten sofort zeigt. Der
  Preisverlauf wird je Belohnung gewählt: linear (Standard, Preis × Minuten ÷
  60, aufgerundet, mindestens 1 Coin), Rabatt (ab 2 Stunden 90 %, ab 4 Stunden
  80 % des Stundenpreises) oder Aufschlag (ab 2 Stunden 125 %, ab 4 Stunden
  150 %). Der Kauf trägt die gewählte Zeit im Titel, etwa „Gaming · 1 h 30
  min“. *Warum:* Eine Belohnung wie Gaming soll nach ihrer Dauer kosten.
  *Auswirkung:* Belohnungen mit festem Preis bleiben wie bisher. Das Fenster
  „Zeit wählen“ ist so hoch wie sein Inhalt, ohne Leerraum unter den Knöpfen
  (`fittingSheet()`).
  *Speicher:* eine neue Link-Art `rewardTiming` (Belohnung → Verlauf), kein
  Schemawechsel; sie gehört zum Challenge-Backup und wird mit ihrer Belohnung
  von `LinkCleanup` entfernt. Test: `TimedRewardTests` (Preis, Kauf,
  Backup-Kreislauf, Aufräumen).
- **Der Pausen-Timer ist über Musik und bei gesperrtem iPhone zu hören.** Der
  Ton war ein Systemklang auf dem Klingelkanal: Er kam bei laufender Musik
  nicht in Bluetooth-Kopfhörern an, und eine pausierte App klingelte erst beim
  Öffnen. Jetzt spielt der Ton über eine Audio-Sitzung, die andere Audio für
  den Moment des Tons leiser macht (`RestChimePlayer`), und jede Pause gibt
  ihr Ende als zeitkritische Mitteilung mit dem gewählten Ton an das System
  (`RestTimerAlert`). In der offenen App bleibt die Mitteilung stumm, und die
  App spielt den Ton selbst; eine neue Pause, ein zurückgenommener Satz oder
  das Verlassen der Session entfernt sie. *Auswirkung:* Der Ton ist im
  Kopfhörer und bei geschlossener App zu hören. *Nebenwirkung:* Mitteilungen
  müssen erlaubt sein; mit Stummschalter vibriert die Mitteilung nur.
- **Rebalancing-Ziele innerhalb einer Klasse behalten den eingetippten
  Wert.** Der Anteil einer Position in ihrer Klasse wurde nach Return und
  Scrollen zu 0,1 % oder 0,01 %, oder die Anteile einer Klasse ergaben mehr
  als 100 %. Ursache: Ohne gespeicherte Klassenziele ist ein Klassenziel die
  Summe der Ziele seiner Positionen, also verschob jeder gespeicherte Anteil
  das Klassenziel, an dem er gemessen wurde; zudem speicherte das Feld bei
  jedem Tastendruck und noch einmal, wenn seine Zeile aus dem Bild scrollte,
  mit dem Klassenziel eines älteren Stands. Jetzt speichert der erste Anteil,
  der innerhalb einer Klasse eingetippt wird, vorher die heutigen Klassenziele
  (`ClassRebalancing.freezeClassTargets`), und der Anteil wird immer gegen das
  Klassenziel umgerechnet, das im Moment des Speicherns gilt. Die Zielfelder
  der Rebalancing-Seite speichern, wenn die Eingabe endet, statt bei jedem
  Tastendruck, und ein Zahlenfeld schreibt beim Verschwinden nicht mehr seinen
  angezeigten Wert; es speichert nur noch eingetippten, nicht gespeicherten
  Text. *Auswirkung:* Derselbe Anteil ergibt beim erneuten Speichern dasselbe
  Ziel; die Anteile einer Klasse bleiben bei der eingetippten Summe. Andere
  Zahlenfelder (Fondskosten, Eurobeträge) speichern weiter beim Tippen.
  *Nebenwirkung:* Klassenziele, die nur aus den Positionen folgten, stehen
  jetzt mit denselben Werten als `class:`-Zeilen gespeichert und folgen
  späteren Positionsänderungen nicht mehr, wie von Hand gesetzte Klassenziele.
  *Speicher:* kein Schema- oder Backup-Wechsel; die Zeilen gibt es schon, und
  sie gehören zum Finanz-Backup. Test: `ClassRebalancingTests` (eine
  Position, mehrere Positionen mit wiederholtem Speichern, Festschreiben).
- **Kurszeiten am Depot-Gesamtvermögen als Spanne.** Die Karte
  „Gesamtvermögen“ im Depot zeigt die Kurszeiten des Anbieters aus der letzten
  Aktualisierung von der ältesten bis zur neuesten Position: „Stand 16.12.2026
  17:35“, wenn beide Zeiten in derselben Minute liegen, „Stand 16.12.2026
  17:35–22:41“ am selben Tag und „Stand 15.12.2026 17:35 – 16.12.2026 22:41“
  an verschiedenen Tagen. Ist nur eine Zeit bekannt, steht sie allein da. Ein
  „i“ hinter der Zeile erklärt die Zeiten, die Börsenschlusszeiten und den
  Unterschied zu den Abendkursen von Trade Republic. *Warum:* Die Zeile zeigte
  nur die neueste Kurszeit. ETFs haben den Schlusskurs um 17:30 Uhr, US-Aktien
  werden bis 22:00 Uhr gehandelt; die eine Zeit ließ vermuten, alle Kurse
  stammten aus demselben Moment, das ist nicht so. *Auswirkung:* Die Zeile
  zeigt die echte Spanne der Kurse. Am Abend können die Werte um etwa 0,5 bis
  1 % von Trade Republic abweichen; die Erklärung im „i“ sagt das. Die
  Detailansicht einer Position zeigt „Kursstand“ mit der Kurszeit des
  Anbieters (Yahoo Finance `regularMarketTime`) statt des Abrufzeitpunkts.
  Das gespeicherte Feld `updatedAt` einer Position hält jetzt diese Kurszeit;
  ohne sie (manueller Kurs, Anbieter ohne Zeit) bleibt die Abrufzeit, und
  Bearbeiten, Käufe und Importe setzen es weiter auf jetzt. Typ und
  Backup-Platz bleiben, daher keine Migration. *Speicher:* Neuer Cache-Wert
  `lifify.prices.oldestQuoteTime` in den eigenen Defaults der App, neben
  `lifify.prices.lastQuoteTime`. Keine Einstellung, nicht im Backup, keine
  Schemaänderung, keine Migration. Bis zur ersten Aktualisierung nach dem
  Update bleibt die Zeile ausgeblendet; eine Aktualisierung ohne Zeiten behält
  die bisherigen Werte. *Tests:* `PriceTimeLineTests` (Kurszeit bleibt,
  Abrufzeit als Ersatz, gleiche Minute, gleicher Tag, verschiedene Tage, eine Zeit, vertauschte Argumente, leerer
  Cache, Aktualisierung behält älteste und neueste Zeit, Aktualisierung ohne
  Zeiten behält die bisherigen; Kurszeit je Position mit Abrufzeit als
  Ersatz); `LanguageFileTests` und `InfoTextTests`.

- **Depotkurse laden bei der Rückkehr in die App neu.** Kurse luden nur beim
  Kaltstart, über den Knopf und nach einem Trade-Republic-Abgleich, also
  zeigte eine App im Hintergrund den ganzen Vormittag die Kurse von gestern.
  Jetzt lädt die Rückkehr in den Vordergrund sie neu, wenn der letzte Abruf
  mit geladenen Kursen mindestens 15 Minuten zurückliegt
  (`MarketDataService.refreshIfStale`); ein Abruf, der nichts geladen hat,
  etwa ohne Netz, zählt nicht. Der Kaltstart lädt Kurse weiter nach dem
  ersten Bild. „Heute“ vergleicht außerdem nicht mehr mit vorgestern, solange
  der erste Handel des Tages fehlt: Ist die letzte Tageskerze nicht von heute
  (in der Zeitzone der Börse), ist ihr Schluss der Vortageskurs; Yahoos
  `chartPreviousClose` wird gelesen und nur bei einem Zeitraum mit einer
  einzigen Kerze genutzt. *Auswirkung:* Das Depot zeigt nach dem Entsperren
  aktuelle Kurse. *Nebenwirkung:* eine Anfrage mehr an Yahoo Finance je
  Rückkehr nach 15 Minuten. *Speicher:* die Zeit des letzten Abrufs ist ein
  Cache-Eintrag in `AppDefaults` und nicht im Backup. Test:
  `DepotBenchmarkTests` (Vortageskurs, Alter der Kurse).
- **Gekaufte Knock-outs sind Käufe, keine Geschenke.** Ein
  Trade-Republic-Knock-out (z. B. „Long 25.447,4005 Pt.“) wurde als
  „Depotgeschenk“ mit Kaufpreis 0,00 EUR und falschem Datum importiert. Ursache:
  Die Zeitleistenzeile eines Derivats trägt die ISIN des Basiswerts und ist kein
  Handel; daher passte kein Kauf zur eigenen ISIN des Produkts, und die Position
  galt als Geschenk, datiert nach einer fremden Geschenkzeile. Jetzt bekommt eine
  Derivat-Position einen Posten zum durchschnittlichen Einstandskurs und zum
  Datum ihres Kaufs in der Zeitleiste (Zuordnung über den Produktnamen); ohne
  passende Zeile ein einfacher Bestandsposten, nie ein Geschenk. Die
  Cash-Buchung bleibt, echte Geschenke werden weiter erkannt. *Auswirkung:* Die
  nächste Trade-Republic-Synchronisierung ersetzt den früheren Import komplett;
  falsche Positionen korrigieren sich also durch erneutes Synchronisieren.
  *Speicher:* keine Schemaänderung. Tests: `DerivativeDepotImportTests` (Kauf zu
  Kurs und Datum, kein Geschenk ohne Handelszeile, echtes Geschenk bleibt, zweiter
  Abgleich idempotent).

- **Tagesabschluss nur von 20:00 bis 03:00.** Home bietet den Tagesabschluss ab
  20:00 an und lässt ihn bis 03:00 des Folgetags offen. Nach Mitternacht gilt er
  für den Abend davor: um 01:00 geöffnet, bewertet und hakt er den Vortag ab
  (Bewertung, Mahlzeiten, offene Challenges). *Warum:* Er kam ab 18:00 und immer
  für „heute“. *Auswirkung:* Die Regel steht in einer Funktion,
  `EveningWrapUp.targetDay(at:)`, die Home und der Tagesabschluss nutzen. Die
  Uhrzeit der Mitteilung bleibt wählbar, liegt aber nie vor 20:00: eine frühere
  gespeicherte oder eingegebene Zeit zählt als 20:00 (`EveningWrapUp.clamped`);
  die Mitteilungszeit erweitert das Fenster nicht mehr. Tests:
  `DayRatingTests` (19:59 geschlossen, 20:00 und 02:59 des Folgetags offen für
  den Vortag, 03:00 geschlossen; Begrenzung). Einstellungsschlüssel unverändert,
  keine Migration.

- **Laufendes Training: runde Karten, Abbruchfrage am X, neue Gewichtsregel.**
  Jede Übung ist eine abgerundete (continuous, 26 pt) feste Karte mit
  akzentgetönter Kontur, leichtem Akzentverlauf und weichem Schatten, in Hell
  und Dunkel lesbar. Jede Karte behält ihre Hauptmuskelgruppe als farbige
  Kachel links von „Pause …“. Die Abbruchfrage klappt jetzt aus dem X-Knopf
  selbst auf (Bestätigungsdialog am Knopf: ab iOS 26 aus dem Knopf, unter iOS
  17 als Aktionsblatt); Bestätigen verlässt ohne Speichern. Der
  Gewichtsvorschlag folgt je Übung einer Regel („üblich“ = häufigstes Gewicht,
  höchstes über die Sätze): (1) nach drei Sessions ohne Fortschritt gewinnt
  weiterhin die leichtere Woche; (2) war die letzte Session leichter als das
  übliche Gewicht, wird das übliche Gewicht vorgeschlagen, nie mehr; (3) eine
  Steigerung gibt es nur, wenn das übliche Gewicht in den letzten drei
  Sessions mit allen Ziel-Wiederholungen geschafft wurde oder die letzte
  Session bei jedem Satz am schwersten Gewicht mehr als die
  Ziel-Wiederholungen hatte (Wiederholungen in Reserve steuern weiter die
  Stufe: keine übrig = halten, 3+ = zwei Stufen); (4) sonst bleibt das
  Gewicht. *Warum:* Eine Session mit 24 kg nach 24/26/26 darf das Gewicht
  nicht hochsetzen. *Auswirkung:* Die Sätze sind mit ihrem üblichen Gewicht
  vorbelegt; eine Vorschlagszeile erscheint nur für Steigerung oder leichtere
  Woche (Halten und „zurück zum üblichen“ entsprechen der Vorbelegung und
  brauchen keine Zeile). *Regel:*
  `ProgressiveOverload.next(history:usualWeight:step:)`. *Speicher:* keine.
  *Tests:* `ProgressiveOverloadTests`, `WorkoutStartWeightTests` (jeder Zweig,
  mit 24/26/26 und letztem 24×8 → übliches Gewicht).

- **Spätere Level dauern länger.** Die XP-Kurve bleibt bis Level 50 bei
  20 × (Level − 1)^1,6; kein Level bis 50 ändert sich. Ab Level 50 steigt der
  Exponent auf 1,7, ab 100 auf 1,8 und ab 150 auf 1,9. Jeder Abschnitt setzt
  an der Schwelle an, wo er beginnt, also ohne Sprung, und jedes Level kostet
  mehr als das vorige. *Warum:* Die hohen Level kamen zu schnell.
  *Auswirkung:* Level 75 braucht jetzt 25.294 XP (vorher 19.579), Level 100
  44.570 (31.192), Level 150 129.593 (59.997) und Level 200 326.887 (95.322).
  *Nebenwirkung:* Weil XP abgeleitet sind, kann jemand über Level 50 ein paar
  Level verlieren; `LevelRewards.settle` nimmt die Coins nicht mehr
  erreichter Level zurück und zahlt sie beim erneuten Erreichen wieder. Keine
  Änderung an Speicher oder Backup. Test: `ProgressionTests` (bis 50
  unverändert, stetig an 50/100/150, mehr XP je Level nach jeder Stufe,
  steigend bis 999).
- **Preis der Abstinenz-Ausnahme aus dem ganzen Lauf.** Die Ausnahme im Shop
  kostet jetzt den Durchschnitt der Coins aller im laufenden Lauf
  geschafften Stufen (zur heutigen Schwierigkeit) mal einen Faktor, der
  gleichmäßig von 5 bei einer Stufe auf 1 bei allen zehn Stufen fällt,
  gerundet auf ganze Coins. Sie kostet weiter mindestens die Coins der ersten
  drei Stufen; das ist auch der Preis vor der ersten Stufe. *Warum:* Der alte
  Preis (die letzten drei Stufen) schoss bei den langen Stufen hoch.
  *Auswirkung bei mittel:* 33 Coins zu Beginn, 68 nach 24 Stunden, 107 nach
  7 Tagen und 218 mit allen Stufen (vorher bis 1.854). Bestehende Angebote
  passen ihren Preis beim nächsten Abgleich an. Keine Änderung an Speicher
  oder Backup. Test: `AbstinenceSavingsTests`.
- **Nächstes Training richtet sich nach erholten Muskeln statt nach
  Planname.** Teilen sich mehrere Pläne wiederkehrende Termine, bleiben die
  Wochen-Slots und die Erkennung der diese Woche absolvierten Pläne gleich,
  die offenen Pläne werden aber neu geordnet: Zuerst kommt der Plan, dessen
  Zielmuskeln im Schnitt am längsten nicht trainiert wurden; ein Plan, der
  mehr als die Hälfte der kleineren Muskelmenge mit dem vorigen Training
  teilt, folgt nie direkt darauf, außer es ist kein anderer offen; jeder
  geplante Slot zählt an seinem Datum als Training für seine Muskeln; Pläne
  ohne bekannte Muskeln stehen am Ende, nach Name. *Warum:* Offene Pläne
  folgten dem Alphabet, so kam „Oberkörper B“ direkt nach „Oberkörper A“ und
  dieselben Muskeln waren zweimal hintereinander dran. *Auswirkung:* Home und
  das nächste Training im Widget wechseln die Muskelgruppen, z. B.
  Oberkörper A, Beine, Oberkörper B. Keine Änderung an Speicher oder Backup.
  Test: `TrainingRotationTests`, `TrainingAgendaTests`.
- **Realisiertes Ergebnis bei Derivate-Verkäufen.** Der Verkauf eines
  Knock-outs oder anderen Derivats zeigt jetzt sein realisiertes Ergebnis an
  der Buchung (Zeile, Detail mit Kaufpreis, Verkaufspreis und Differenz,
  Kursdifferenz in der Gesamtansicht der Finanzen), wie bei Aktien. Das Depot
  listet komplett verkaufte Produkte unter „Geschlossene Derivate“ mit dem
  Ergebnis jeder Runde. *Warum:* Derivate nutzen die ISIN des Basiswerts und
  haben keine Lots, ihre Verkäufe zeigten nur den Geldeingang. *Auswirkung:*
  Lifify paart Kauf und Verkauf über den Produktnamen, z. B. „Long 126,39 $“,
  und rechnet mit dem Durchschnittspreis (Regel in FINANCE.md).
  *Nebenwirkung:* Tragen Kauf und Verkauf eines Produkts verschiedene Titel
  oder liegt der Kauf vor dem importierten Zeitraum, erscheint kein Ergebnis.
  Es wird nichts Neues gespeichert, also keine Migration und keine
  Backup-Änderung; Aktienverkäufe und die zeitgewichtete Depotrendite bleiben
  unverändert. Test: `DerivativeSaleResultTests`.
- **Import-Hinweis nach Bankmitteilungen.** Bucht ein Kurzbefehl eine
  Mitteilung der Sparkasse oder von Trade Republic (`RecordBankNoticeIntent`
  oder `lifify://notice`), zeigt Home oben je Konto eine Hinweiskachel mit der
  Zahl der Mitteilungen seit dem letzten Import: „Trade Republic erkannt“
  öffnet die Anmeldung bei Trade Republic, „Kontoauszug importieren“ den
  Kontoauszug-Import mit bereits gewähltem Konto. Das x blendet die Kachel bis
  zur nächsten Mitteilung dieses Kontos aus; ein erfolgreicher Abgleich mit
  Trade Republic (live oder PDF-Auszug) oder Import des Auszugs entfernt sie
  und setzt die Zählung zurück. PayPal zeigt nichts, weil es noch keinen
  Import gibt. Ein neuer Schalter „Nach Mitteilungen zum Import auffordern“
  unter Kurzbefehle und Mitteilungen (standardmäßig an) schaltet ihn ab.
  *Warum:* Eine Mitteilung bucht nur eine Vorschau, die echten Zeilen kommen
  mit dem Import; wird er vergessen, bleiben die Daten unvollständig.
  *Auswirkung:* nur in der App, keine Systemmitteilung; doppelte, ignorierte
  oder unlesbare Mitteilungen zählen nicht. *Speicher:* eine neue Link-Art
  `importReminder` (Konto → JSON mit Bank, letzter Mitteilung, Anzahl,
  Zeitpunkt des Schließens, letztem Import), keine Schemaänderung; Links
  sind schon im Finanz-Backup, und `LinkCleanup` entfernt den Eintrag mit
  seinem Konto. Der Einstellungsschlüssel `lifify.importReminder.enabled`
  kommt zu den Finanz-Einstellungen im Backup; ohne ihn ist der Hinweis an.
  Test: `ImportReminderTests` (erscheint nach einer Mitteilung, x bis zur
  nächsten Mitteilung, Import blendet aus, Schalter aus, PayPal und Dubletten
  nie, Backup-Kreislauf), `BackupCompletenessTests`, `MembershipTests`.

- **Kein Text „Mit Kalender … verknüpft“ bei Challenges auf Home.** Die
  Challenge-Zeilen im Home-Kalender zeigen den Text nicht mehr. *Warum:* Die
  Termin-Zeilen zeigen die Verknüpfung schon. *Auswirkung:* Auf der
  Challenge-Seite bleibt der Text.

- **Infoblasen in Zeilen, mit fetten Stichworten.** Jeder Text hinter einem
  „i“ ist in Zeilen geteilt (was es tut, die Regel, ein Beispiel) und setzt
  einige Stichworte fett. `InfoButton` liest dafür das Inline-Markdown der
  Sprachdateien (`InfoText`, `**…**` für fett, `\n` für eine Zeile,
  Leerraum bleibt); VoiceOver liest den Text ohne die Zeichen. *Warum:* Die
  langen Erklärungen in einem Block waren schwer zu überfliegen.
  *Auswirkung:* Nur das Aussehen der Blasen ändert sich; nichts wird
  gespeichert. Test: `InfoTextTests` (fett, Zeilenumbrüche, maskierter Stern,
  Klartext unverändert).

### 0.7.0

#### Überblick

Version 0.7.0 gibt Datensätzen mit eigenem Lebenszyklus echte
Datenbank-Modelle, entfernt Verknüpfungen gelöschter Datensätze und sichert die
Daten von 0.6.0 für jede spätere Version ab: Ein Store und ein Backup aus 0.6.0
sind Test-Fixtures, die mit allen Daten öffnen müssen. Daneben bringt sie
neue Finanz-Werkzeuge (Fixkosten pro Jahr, Notgroschen in Monaten,
Vertragsfristen, Ausgaben-Kalender, Ausgaben teilen), eine tiefere
Depot-Analyse (Länder und Sektoren, ETF-Überschneidung, Kostenquote,
Rebalancing über Sparraten, Was wäre wenn, Vergleich mit dem Index), einen
Urlaubs- und Krankheitsmodus für Streaks, Neues bei Training und Ernährung
(Deload, Muskelvolumen, Wiederholungen in Reserve, Barcode-Scanner,
Wochenplan), einen Tagesabschluss mit Stimmung und Energie, Erkenntnisse,
Steuerelemente im Kontrollzentrum, acht Stile und jeden angezeigten Text in
Sprachdateien. Die Liste unten beginnt mit der größten Änderung. Jeder Eintrag sagt,
was sich geändert hat, warum und was es bewirkt; Änderungen an Speicher oder
Backup nennen ihre Migration und ihren Test.

#### Alle Änderungen

- **Datensätze mit eigenem Lebenszyklus sind echte Modelle (Schema-Version 5).**
  Zehn Verknüpfungsarten, deren Wert ein ganzer Datensatz als JSON oder Text
  war, haben jetzt ein eigenes SwiftData-Modell mit typisierten Feldern.
  *Warum:* Ein Datensatz, der für sich angelegt, geändert und gelöscht wird,
  gehört in eine eigene Tabelle und nicht in eine Textspalte der
  Link-Tabelle; Links bleiben für Beziehungen und einzelne Werte.
  *Auswirkung:* Auf dem Bildschirm ändert sich nichts; die Stores
  (`MilestoneStore`, `StepBadgeStore`, `Rebalancing`, `DerivativeTermsStore`,
  `MealFavorites`, `AbstinenceSettings`, `ChallengeCategoryStore`) lesen und
  schreiben die Modelle über `RecordTable`, mit einer Kopie im Speicher wie bei
  der Link-Tabelle.
  - *Modell:* `milestoneLadders` → `StoredMilestoneLadder`, `milestoneReached`
    → `StoredMilestoneStep` (auch die Depot-Abzeichen, die Stufen der
    Depot-Leiter sind), `stepBadges` → `StoredBadge`, `rebalanceTarget` →
    `StoredRebalanceTarget`, `derivativeTerms` → `StoredKnockOutTerms`,
    `mealFavorites` → `StoredMealFavorite`, `abstinenceRelapses` →
    `StoredAbstinenceRelapse`, `abstinenceExceptions` →
    `StoredAbstinenceException`, `abstinenceNotices` →
    `StoredAbstinenceNotice`, `customCategories` → `StoredChallengeCategory`.
    Die vier Listenarten werden zu einer Zeile je Element mit Besitzer und
    Platz, die Reihenfolge bleibt also.
  - *Link, weil er zwei Datensätze verbindet:* `refund`, `transferAssignment`,
    `incomeEntry`, `incomePrimary`, `incomeSecondary`, `expenseGroup`,
    `forecastPeriod`, `budgetAccounts`, `challengeMembers`,
    `abstinenceRewardLink`, `fixedCostPayee`, `variableBudgetPayees`,
    `budgetPoolPayees`, `noticeBooking`, `payPalPairing`, `fastFoodReward`.
  - *Link, weil er ein einzelner Wert eines anderen Datensatzes ist:*
    `challengeDifficulty`, `challengeDuration`, `challengeActual`,
    `challengePlanned`, `abstinenceDifficulty`, `abstinenceAwarded`,
    `rewardPolicy`, `reminderSync`, `reminderRecurrence`, `eventRecurrence`,
    `eventOffer`, `icon`, `etfOverride`, `priceIncreaseNotice`, `weeklyBonus`,
    `pinnedChallenges`, `pinnedGroups`.
  - *Link, weil er eine Markierung, Ablehnung oder ein Zeiger ist:*
    `forecastSkip`, `matchRejection`, `subscriptionRejection`,
    `recommendationRejection`, `dismissedNoticeTemplates`, `bankCursor`,
    `bankCurrent`, `levelRewarded`, `assignmentInbox`; dazu die nie gesicherten
    `etfReturn` (Cache) und `simulatedEffects`.

  *Speicher:* neues `LififySchemaV5` mit leichtgewichtiger Stufe ab V4 (sie
  legt nur Tabellen an; V4 bleibt unverändert). Beim ersten Start zieht
  `RecordLinkMigration` die Link-Zeilen in die Modelle: Ein schon vorhandener
  Datensatz gewinnt, eine Link-Zeile wird erst gelöscht, wenn ihr Datensatz
  aus dem Store zurückgelesen ist, und der Umzug gilt erst als erledigt
  (`recordLinks.v5`), wenn jedes Speichern geklappt hat. Ein abgebrochener
  Umzug läuft also erneut und verliert nichts. Eine Zeile, deren Text kein
  gültiger Datensatz war (auch in 0.6.0 nie angezeigt), bleibt. *Backup:* Das
  Format bleibt gleich. Die Link-Tabelle leitet die umgezogenen Arten an ihre
  Modelle weiter; Backups aus 0.6.0 landen so in den Modellen, und neue
  Backups schreiben dieselben Link-Sätze wie bisher. *Tests:*
  `storeFromVersion060KeepsAllData`, `migratedStoreFromVersion060OpensAgain`,
  `backupFromVersion060RestoresAllData`,
  `everyRecordOfVersion060SurvivesABackupRoundTrip`,
  `linkRowsMoveIntoTheirModels`, `aRecordThatExistsWinsOverItsOldLinkRow`,
  `anUnreadableLinkRowStaysAndTheMoveStillFinishes`, `theMoveRunsOnlyOnce`,
  `listsKeepTheirOrderAndOwner`.
- **Verknüpfungen gelöschter Datensätze werden entfernt.** `LinkCleanup` läuft
  bei jedem Start nach dem ersten Bild und nach jedem gespeicherten Löschen.
  Es entfernt Verknüpfungen, deren Schlüssel genau eine Art von Datensatz
  meint, der nicht mehr existiert: von Buchungen (`refund`, auch wenn die
  erstattete Buchung fehlt, `incomeEntry`), Challenges
  (`challengeDifficulty`, `eventOffer`, `reminderSync`, `challengeDuration`,
  `challengeActual`, `abstinenceDifficulty`, `abstinenceAwarded`, Rückfälle
  und Ausnahmen), Terminen (`challengeMembers`, `challengePlanned`),
  Belohnungen (`rewardPolicy`, `abstinenceRewardLink`), Fixkosten
  (`priceIncreaseNotice`) sowie erreichte Stufen entfernter
  Meilenstein-Leitern. *Warum:* Nebendaten gelöschter Datensätze blieben für
  immer und gingen in jedes Backup. *Auswirkung:* Verknüpfungen, deren
  Schlüssel mehrere Arten meinen kann (Symbole, Pins, Zahlungsempfänger),
  bleiben unberührt, und nichts wird entfernt, wenn sich die Datensätze nicht
  lesen lassen. *Tests:* `cleanupRemovesLinksOfDeletedRecords`,
  `cleanupRemovesARefundLinkWhenEitherBookingIsGone`,
  `cleanupDropsReachedStepsOfRemovedLadders`,
  `aSavedDeletionTriggersTheNextCleanup`.
- **Haken im Widget zählen sofort.** Der Haken im Widget läuft jetzt im
  Prozess der App (`WidgetCheckOffIntent` als `LiveActivityIntent`, aus dem
  neuen Ordner `LififyShared` in App und Widget kompiliert). Der Haken kommt
  zuerst in die Warteschlange und wird dann sofort mit den Regeln der App
  gebucht (`WidgetCheckOffBooking`); das Widget zeigt die neuen Coins, den
  Streak und die offenen Challenges. Die Widget-Erweiterung öffnet weiterhin
  nie die Datenbank; wo die App den Intent nicht ausführen kann, wartet der
  Haken wie bisher. *Warum:* Ein Haken zählte bisher erst, wenn die App
  geöffnet wurde. *Auswirkung:* Coins, Streaks und die Liste im Widget sind
  direkt nach dem Tippen aktuell. *Tests:*
  `aCheckOffInTheAppProcessIsBookedAtOnceAndShownInTheWidget`,
  `withoutTheAppsBookingACheckOffWaitsInTheQueue`.
- **Große Dateien nach Themen zerlegt.** `FinanceService` liegt nicht mehr
  in einer Datei mit 1.960 Zeilen, sondern in Themendateien: Salden und
  Ausgaben (`FinanceService`), Zeitraum-Prognose, erwarteter Kontostand und
  Prognosezeilen, Fixkosten, geplante Umbuchungen, die Prognose-Typen,
  `ForecastSchedule` sowie die Zuordnung von Fixkosten und Budgets. Methoden
  über etwa 30 Zeilen sind in benannte Schritte zerlegt (`periodForecast` in
  Rahmen, Kosten und Zahlen; die Prognosezeilen in je einen Baustein pro Art;
  `transferForecastNet`, `variableSpent`, `incomeOccurrences`, `balance` und
  die Einträge der Prognoseliste). `BankImportApplier` behält den Import
  selbst; Umbuchungen zwischen eigenen Konten, Bargeld-Zeilen und das
  Verknüpfen eigener Konten nach einem Import haben eigene Dateien, und
  `ImportBalance` sowie Import-Cursor und Depot-Verknüpfung liegen nicht mehr
  darin. Der Import läuft in benannten Schritten (vorbereiten, Zeilen buchen,
  abschließen, speichern oder zurücknehmen, nacharbeiten). `ChallengeForm` und
  `ChallengeGroupForm` liegen nicht mehr in `ChallengesView`, sondern in
  eigenen Dateien; Übersicht, Gruppenkarten, Kacheln und beide Formulare
  bestehen aus benannten Teilen, und die Kacheln teilen sich eine Kopfzeile
  und ein Bearbeiten-Menü. `PortfolioView` ist jetzt eine Datei je Ansicht
  (Depot, Elemente, Sparpläne, Positionsdetails, Positionsformular,
  Kauf/Verkauf); deren Bodies und Speichermethoden sind in Abschnitte und
  geprüfte Schritte zerlegt, und Einzelpositionen und geplante Käufe teilen
  sich eine Zeile. Die Finanzübersicht (`DashboardView`) hat ein Screen-Modell
  in `LififyFinance`: `FinanceOverviewData` rechnet Übersicht, Prognoseliste und
  Buchungen des gewählten Bereichs, `FinanceOverviewModel` hält die vorbereitete
  Übersicht. `TransactionsView` liest seine Liste aus dem neuen `BookingList`,
  das die Übersicht mitnutzt; das Löschen einer Buchung gibt es einmal statt
  zweimal. `TransactionDetailView` und `TransactionFormView` haben eigene
  Dateien und benannte Abschnitte. *Warum:* Die Code-Regeln verlangen kleine
  Methoden und Dateien, die sich wie eine Liste von Schritten lesen.
  *Auswirkung:* Verhalten und Ergebnisse bleiben gleich; alle Tests laufen
  unverändert durch.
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
  `TEST_RUNNER_LIFIFY_WRITE_FIXTURES=<Ordner>`. `StoreRehearsal` führt die
  Start-Migrationen auf einer Kopie eines echten Stores aus
  (`TEST_RUNNER_LIFIFY_REHEARSE_STORE=<Datei>`) und meldet je Verknüpfungsart,
  ob der Inhalt gleich blieb; die Kopie bleibt auf dem Mac. *Tests:*
  `storeFromVersion060KeepsAllData`, `migratedStoreFromVersion060OpensAgain`,
  `backupFromVersion060RestoresAllData`.
- **Fixkosten pro Jahr.** Eine Zeile „Pro Jahr“ oben in den Fixkosten zeigt,
  was alle laufenden Fixkosten und Abos im Jahr kosten; ein Tipp öffnet die
  Liste je Position, die größte zuerst, mit Summe und Monatsanteil. *Warum:*
  Kleine Monatsbeträge verbergen, was sie zusammen ausmachen. *Auswirkung:*
  Jede Position zeigt Betrag, Rhythmus und Jahresbetrag (wöchentlich × 52,
  zweiwöchentlich × 26, monatlich × 12, jährlich × 1); Sparpläne und beendete
  Fixkosten zählen nicht mit. Gespeicherte Daten ändern sich nicht. *Tests:*
  `FixedCostYearTests`.
- **Notgroschen in Monaten.** Der Notgroschen-Meilenstein zeigt auf der Tafel
  und im Detail, wie viele Monate fixer und variabler Kosten er deckt, mit
  roter, gelber oder grüner Ampel. *Warum:* Ein Kontostand allein sagt nicht,
  wie lange er reicht. *Auswirkung:* Monate = Stand ÷ (Fixkosten pro Jahr ÷ 12
  + monatliche variable Budgets); die Schwellen (standardmäßig 3 und 6 Monate)
  stehen unter Einstellungen › Finanzen. *Speicher:* zwei neue Einstellungen,
  `lifify.emergencyFund.yellowMonths` und `lifify.emergencyFund.greenMonths`;
  ohne sie gelten die Standardwerte. Sie kommen ins Finanz- und Gesamt-Backup
  (`BackupDefaults.financeKeys`), abgedeckt durch den Finanz-Kreislauf in
  `BackupCompletenessTests`. Keine Migration. *Tests:* `EmergencyCoverageTests`.
- **Ausgaben-Kalender.** Ein neuer Bildschirm unter Weitere Bereiche zeigt
  einen Monatskalender, jeder Tag nach seinen Ausgaben rot eingefärbt; Pfeile
  wechseln den Monat, ein Tipp auf den Tag listet seine Ausgaben. *Warum:*
  Teure Tage und Muster sieht man im Kalender leichter als in einer Liste.
  *Auswirkung:* Ausgaben zählen nach Erstattungen; die Färbung vergleicht
  einen Tag mit den übrigen Ausgabentagen des Monats nach Quartilen, damit ein
  Miettag den Rest nicht verblassen lässt. Gespeicherte Daten ändern sich
  nicht. *Tests:* `SpendingCalendarTests`.
- **Vertragsfristen für Fixkosten.** Eine Fixkosten-Position kann
  Vertragsfristen tragen: Laufzeitende, Kündigungsfrist (Tage, Wochen oder
  Monate), Verlängerung in Monaten und wie viele Tage vor dem letzten
  Kündigungstag Lifify erinnert (Standard: ein Monat, 12 Monate, 14 Tage). Das
  Formular zeigt den nächsten letzten Kündigungstag, das Detail ihn mit dem
  Verlängerungsdatum. *Warum:* Verpasste Kündigungsfristen kosten Geld.
  *Auswirkung:* eine Mitteilung um 9:00 Uhr am Erinnerungstag; eine verpasste
  Frist rückt auf die nächste Verlängerung. *Speicher:* neues Modell
  `StoredContractTerms` (eine Zeile je Fixkosten-Position) in Schema-Version 6;
  die Stufe von Version 5 fügt nur die Tabelle hinzu (leichtgewichtig), und
  das 0.6.0-Store-Fixture öffnet weiterhin (`ReleaseFixtureTests`).
  Backup-Satz `contractTerms` im Finanz- und Gesamt-Backup; ein Backup ohne ihn
  setzt keine Fristen. Die Fristen einer gelöschten Position gehen mit ihr und
  mit der Link-Aufräumung. *Tests:* `ContractTermsTests` (Regeln,
  Erinnerungen, Entwurf, Backup-Kreislauf, Aufräumen), `MembershipTests`.
- **Länder, Sektoren, Währungen und Überschneidung der ETFs.** Die
  Tiefenanalyse des Depots bekommt einen zweiten Umschalter: Firmen, Länder,
  Sektoren oder Währungen, gelesen aus den Bestandslisten, soweit sie diese
  Spalten enthalten; Fonds ohne sie werden genannt. Ein neuer Bildschirm zeigt,
  wie stark sich die Fonds überdecken. Länder- und Sektornamen werden über die
  Anbieter zusammengeführt (iShares schreibt „United States“, Xtrackers
  „Vereinigte Staaten von Amerika“) und in der App-Sprache gezeigt; Sektoren
  werden den elf GICS-Sektoren zugeordnet. Einzelaktien zählen mit dem Land
  ihrer ISIN und mit Sektor und Währung von Yahoo Finance (gesendet wird nur
  die ISIN, gespeichert in einer Cache-Datei); Krypto ist ein eigener Eintrag
  „Krypto“ statt „Ohne Angabe“. Die Überschneidung steht über dem Diagramm und
  listet jedes Fondspaar mit seiner Überschneidung (Summe der kleineren
  Gewichte je Firma), die größte zuerst, mit Balken und Einstufung (stark,
  mittel, gering). Aktualisieren und eigene Dateien laden liegt jetzt unter
  Einstellungen › Finanzen › ETF-Daten. *Warum:* Klumpen nach Region, Sektor oder Währung und
  Fonds mit denselben Firmen gehen in der Firmenliste unter. *Auswirkung:* Der
  Parser der Bestandslisten liest auch Land, Sektor und Währung; gespeicherte
  Dateien bekommen sie mit der nächsten Aktualisierung. Das Zusammenführen der
  Firmen ist jetzt ein gemeinsamer Typ für Analyse und Überschneidung.
  *Speicher:* Die Fondsdateien (nicht die Datenbank) tragen drei optionale
  Felder; ältere Dateien lesen sich wie bisher. Die Profile der Aktien sind
  eine Cache-Datei (`SecurityProfiles.json`) und nicht im Backup, weil sie
  sich jederzeit neu laden lassen. *Tests:* `FundAnalysisTests`,
  `ClassRebalancingTests` (zusammengeführte Namen, Aktien und Krypto in der
  Aufteilung).
- **Rebalancing nach Anlageklasse, Land und Anker, über Sparraten je Woche.**
  Die Zielaufteilung wird auf einer Seite gesetzt: ein Ziel je Anlageklasse
  (ETFs und Fonds, Aktien und Sonstiges, Krypto), ein Ziel je Land und die
  Positionen jeder Klasse als 100 % der Klasse. „Positionen automatisch
  verteilen“ macht aus Klassen- und Länderzielen Positionsziele: Jede Klasse
  behält ihr Ziel, und in ihr bekommen Positionen mehr Gewicht, die Länder
  unter ihrem Ziel enthalten. Danach lässt sich alles von Hand nachjustieren,
  und Hinweise nennen jede Klasse und jedes Land, das die Aufteilung verfehlt
  (etwa „USA: Die Zielaufteilung ergibt 68 %, Ziel 60 %. 8 % zu viel“). Die
  Kauf- und Verkaufsbeträge oder Sparraten stehen auf einer eigenen Seite,
  „Ausgleich ansehen“. Dort lässt sich eine Anker-Position wählen: Sie behält
  ihren Wert und legt das Ziel-Depot fest (Anker-Wert ÷ Anker-Ziel), die
  übrigen Positionen werden an ihr gemessen; besparen lässt sich der Anker mit
  einer eingetragenen Rate trotzdem. Über Sparraten rechnet jetzt je Woche mit
  einem eingetragenen Wochenhöchstbetrag, vier Ausführungen im Monat wie bei
  Trade Republic und Schaltern, die auch Aktien und Krypto besparen. Im Rahmen
  ist eine Position nur bis 0,25 Prozentpunkte Abweichung (vorher 5 Punkte,
  so dass Bitcoin mit 3,7 % bei Ziel 5 % „im Rahmen“ war); die Toleranz lässt
  sich in Einstellungen › Depot ändern. Die Prozentfelder behalten ihren Text
  beim Tippen und speichern jeden gültigen Wert sofort; vorher baute jeder
  Tastendruck den Bildschirm neu, das Feld verlor den Fokus und kein Wert ließ
  sich eingeben. *Warum:* Der Eigentümer legt eine Strategie nach Klasse und
  Region fest und will neues Geld lenken statt zu verkaufen, was Steuern und
  Gebühren kostet. *Auswirkung:* Positionen ohne Ziel werden genannt, weil nur
  ein Verkauf sie verkleinert. Die Pläne bleiben, wie sie sind. *Speicher:*
  Klassenziele, Länderziele und Optionen (Toleranz, Anker, Anker-Rate,
  Wochenhöchstbetrag, Schalter für Aktien und Krypto) sind Zeilen der
  bestehenden Rebalancing-Tabelle mit den Schlüsseln `class:<Klasse>`,
  `country:<ISO-Code>` und `option:<Name>`; das Ziel einer Position behält
  ihren ISIN-Schlüssel und ihre Bedeutung (Anteil am ganzen Depot). Es braucht
  also keine Migration, und vorher gesetzte Ziele gelten weiter. Alle kommen
  ins Finanz-Backup. *Tests:* `RebalancingTests` (Toleranz, Sparraten je
  Woche, Anker-Rate, besparte Klassen), `ClassRebalancingTests` (Verteilen,
  Länder-Gewichtung, Hinweise, Anker-Ausgleich, Speicher der Optionen und
  Backup-Kreislauf, Eingabe).
- **Kostenquote der Fonds.** Ein neuer Depot-Bildschirm listet die Fonds mit
  einem Feld für ihre Kostenquote (TER) und zeigt die wertgewichtete Quote und
  was die Fonds im Jahr kosten; der Link im Depot zeigt die gewichtete Quote.
  *Warum:* Fondskosten sieht man nicht, weil sie nie gebucht werden.
  *Auswirkung:* Die Quote wird aus dem Factsheet eingetragen; Fonds ohne Quote
  werden genannt und nicht mitgezählt. Das Feld nutzt dieselbe Eingabe wie das
  Rebalancing, so dass sich ein Wert wie 0,22 tippen lässt (vorher verlor das
  Feld nach der ersten Ziffer den Fokus). Jeder gültige Wert wird schon beim
  Tippen gespeichert, so dass er auch beim Zurückgehen mit offener Tastatur
  bleibt. Yahoo Finance gibt die Quote nur über
  ein Sitzungs-Token heraus, das eine Umgehung seiner Zugriffssperre braucht;
  Lifify ruft sie deshalb nicht ab. Die Fonds-Erkennung ist jetzt eine
  gemeinsame Funktion für Tiefenanalyse und diesen Bildschirm. *Speicher:* neue
  Verknüpfungsart `fundCostRatio` (je ISIN) im Finanz-Backup; keine Migration,
  weil Link-Zeilen keine neue Tabelle brauchen. *Tests:* `FundCostTests`
  (Gewichtung, Speicher, Backup-Kreislauf).
- **Was wäre wenn bei Sparplänen.** Die Zeile eines Sparplans bietet „Was wäre
  wenn“: einen Testbetrag und auf Wunsch eine begrenzte Laufzeit, verglichen
  mit dem Plan, wie er ist, nach einer wählbaren Zahl von Jahren (Eingezahlt,
  Wert, Unterschied). *Warum:* sehen, was eine höhere Rate oder ein früheres
  Ende bewirkt, bevor man etwas ändert. *Auswirkung:* Ohne Renditeszenario
  folgt die Prognose der Depot-Regel (Kauf zum heutigen Kurs); mit Szenario
  wird monatlich verzinst. Übernehmen lässt sich nur der Betrag; Pläne haben
  kein Enddatum, die Laufzeit bleibt also ein Test. *Tests:*
  `SavingsPlanWhatIfTests`.
- **Vergleich mit dem MSCI World.** Ein Depot-Bildschirm vergleicht die
  zeitgewichtete Rendite des Depots mit dem MSCI World über 1 Monat, das
  laufende Jahr sowie 1, 3 oder 5 Jahre, mit zwei Kurven. *Warum:* sehen, ob
  die eigene Auswahl einen einfachen Weltfonds schlägt. *Auswirkung:* Käufe und
  Verkäufe zählen weder als Gewinn noch als Verlust: Die an einem Tag bewegten
  Anteile zählen zum Schlusskurs dieses Tages, nicht zum gezahlten Geld. So ist
  auch ein geschenkter oder Cashback-Anteil oder ein Kauf über dem Schlusskurs
  kein Gewinn oder Verlust (bei einem kleinen frühen Depot hatte ein solcher
  Tag die Rendite um ein Drittel gehoben; auf den Daten des Eigentümers zeigte
  das Depot seit Mai +29,9 % statt +3,0 %). Den Index misst der
  iShares Core MSCI World (Yahoo-Symbol EUNL.DE, in Euro, Dividenden wieder
  angelegt), beim Öffnen von Yahoo Finance geladen und nicht gespeichert; die
  README nennt das unter Datenschutz. Verkaufte und gelöschte Positionen
  fehlen. *Tests:* `DepotBenchmarkTests`.
- **Urlaubs- und Krankheitsmodus.** Gesundheit › Training › Pause (ganz unten,
  unter den Schritten) speichert Zeiträume, in denen alle Streaks pausieren: kein
  Abbruch, kein Freeze verbraucht, keine Streak-Warnung. Eine Woche, ein Monat
  oder ein Jahr mit nur einem Pflicht-Haken ist frei, sobald eine Pause ihn
  berührt. Die Kalorien-Challenge pausiert ebenfalls; Abstinenz und
  Schritt-Challenge laufen weiter. *Warum:* Urlaub oder Krankheit sollen keinen
  langen Streak und keine Freezes kosten. *Speicher:* neues Modell
  `StoredChallengePause` in Schema-Version 7 (leichte Stufe von 6, nur eine
  neue Tabelle), im Challenge-Backup als `challengePause`; wird mit den
  Challenge-Daten und beim Zurücksetzen gelöscht. *Tests:*
  `ChallengePauseTests` (Streak, Freeze, Ausnahmen, Wochenregel,
  Backup-Kreislauf) und die Liste der abgedeckten Modelle in
  `MembershipTests`.
- **Training: Deload, Muskelgruppen und Wiederholungen in Reserve.** Nach drei
  Sessions einer Übung ohne Fortschritt bietet der Gewichtsvorschlag eine
  leichtere Woche an (90 %, auf die Stufe abgerundet). Ein abgehakter Satz kann
  seine Wiederholungen in Reserve tragen; mit Werten an jedem Satz steigt der
  Vorschlag um zwei Stufen (3+ übrig), eine Stufe (1–2) oder hält (0). Eine
  Karte listet Sätze und Volumen dieser Woche je Muskelgruppe und nennt
  Muskeln, die 14 Tage nicht trainiert wurden. *Warum:* Stillstand und
  Anstrengung bestimmen das nächste Gewicht besser als Wiederholungen allein,
  und vergessene Muskeln fallen auf. *Speicher:* `repsInReserve` ist ein neues
  optionales Feld eines Satzes in der Trainingsdatei; ältere Dateien lesen es
  als leer, eine Migration ist nicht nötig. *Tests:* neue Fälle in
  `ProgressiveOverloadTests` (Reserve, Deload, alte Dateien, Muskelvolumen).
- **Barcode-Scanner.** Foto › Barcode liest den Barcode eines Lebensmittels
  mit der Kamera auf dem Gerät (VisionKit) oder als eingetippte Ziffern und
  lädt die Nährwerte von Open Food Facts, skaliert auf die gegessenen Gramm
  (standardmäßig die Portion). Die Mahlzeit öffnet sich im Editor zum Prüfen.
  *Warum:* Verpacktes geht per Barcode schneller und genauer als per Foto.
  *Auswirkung:* Open Food Facts ist eine neue externe Quelle; gesendet wird
  nur der Barcode, genannt in der README und in GENERAL.md unter Datenschutz.
  Der Kamera-Hinweis nennt den Barcode. *Tests:* `BarcodeLookupTests`
  (Umrechnung, Skalierung, unbekannte Produkte).
- **Wochenplan fürs Essen.** Ernährung › Wochenplan plant Mahlzeiten je Tag
  einer Woche, jede mit Zutaten, und setzt die Zutaten der Woche auf den
  Einkaufszettel: zusammengefasst, gezählt und ohne Namen, die dort schon
  offen stehen. *Warum:* Die Woche planen und dafür einkaufen gehören
  zusammen. *Auswirkung:* Geplante Mahlzeiten zählen nicht als gegessen.
  *Speicher:* neues Modell `StoredPlannedMeal` in Schema-Version 8 (leichte
  Stufe von 7, nur eine neue Tabelle), im vollen und im Gesundheits-Backup als
  `mealPlan`; ein älteres Backup ohne ihn lässt den heutigen Plan stehen. Wird
  mit den Gesundheitsdaten und beim Zurücksetzen gelöscht. *Tests:*
  `MealPlanTests` (Zusammenfassen, Einkaufszettel, Woche, Backup-Kreislauf)
  und die Liste der abgedeckten Modelle in `MembershipTests`.
- **Tagesabschluss mit Stimmung und Energie.** Ein Ablauf in vier Schritten,
  jeder überspringbar: offene Challenges von heute abhaken, wartende
  Zuordnungen prüfen, die Mahlzeiten von heute sehen und Stimmung und Energie
  des Tages von 1 bis 5 bewerten. Start über eine Karte auf Home am Abend oder
  über eine tägliche Mitteilung zur gewählten Zeit (standardmäßig aus).
  *Warum:* Eine kurze Routine schließt den Tag ab und speist die
  Erkenntnisse. *Auswirkung:* Die Bewertungen nutzen nur die Erkenntnisse;
  eine Verlaufsansicht gibt es nicht. *Speicher:* neues Modell
  `StoredDayRating` in Schema-Version 9 (leichte Stufe von 8, nur eine neue
  Tabelle), im vollen und im Gesundheits-Backup als `dayRatings`; die
  Mitteilungs-Einstellungen `lifify.wrapUp.*` liegen im vollen Backup.
  *Tests:* `DayRatingTests` (Bereich, Löschen, Backup-Kreislauf, Zeit auf
  Home, Backup-Schlüssel) und die Liste der abgedeckten Modelle in
  `MembershipTests`.
- **Erkenntnisse im Profil.** Lifify vergleicht die letzten 90
  abgeschlossenen Tage über die Bereiche hinweg und zeigt kurze Sätze:
  Ausgaben an Trainingstagen, Fast Food nach Tagen unter 5.000 Schritten
  sowie Energie und Stimmung an Trainingstagen. *Warum:* Zusammenhänge
  zwischen den Bereichen sieht man in den einzelnen Ansichten kaum.
  *Auswirkung:* Ein Satz erscheint nur mit mindestens 7 Tagen je Seite und
  mindestens 10 % Abstand (Regel in GENERAL.md); die Fußzeile sagt, dass es
  kein medizinischer Rat ist und nichts über Ursachen aussagt. Gespeichert
  wird nichts. *Tests:* `InsightsTests` (Mindesttage, kleiner Abstand,
  unbekannte Ausgaben, Tag nach einem ruhigen Tag, Bewertungen).
- **Steuerelemente im Kontrollzentrum.** Ab iOS 18 bietet die
  Widget-Erweiterung drei Steuerelemente: das nächste geplante Training
  starten, eine Mahlzeit eintragen (öffnet die Ernährung) und das Restbudget,
  das Home öffnet und hinter der Finanzsperre verborgen bleibt. *Warum:* die
  häufigsten Handgriffe, ohne die App zu suchen. *Auswirkung:* Die
  Steuerelemente öffnen nur die App über einen Intent, der im Prozess der App
  läuft; aus der Erweiterung wird nichts gebucht. Unter iOS 17 erscheinen
  sie nicht. *Tests:* `ControlRouteTests` (Trainingsziel mit und ohne Plan,
  Budgettext mit und ohne Sperre).
- **Ausgaben teilen.** Eine Ausgabe lässt sich auf Personen aufteilen; jeder
  Anteil wird unter Schulden eine Schuld an die Person, die bezahlt hat. Eine
  Rückzahlung wird von der Schuld aus als neue Einnahme gebucht, der Ausgabe
  als Rückerstattung und der Schuld zugeordnet, und begleicht die Schuld, wenn
  der Anteil ganz zurückgezahlt ist. *Warum:* Geteilte Rechnungen sollen nur
  mit dem eigenen Teil zählen. *Auswirkung:* Eine Ausgabe zählt überall, wo
  die gezählte Ausgabe genutzt wird (Budgets, Zeitraum, Ausgaben-Kalender,
  Home), mit Betrag − Rückerstattungen − offene Anteile; eine Rückzahlung
  verschiebt ihren Betrag vom offenen Anteil zu den Rückerstattungen, so
  zählt nichts doppelt. Eine von Hand beglichene Schuld hält ihren Anteil
  weiter aus dem Budget. *Speicher:* keine Schema-Änderung; zwei neue
  Link-Arten `splitShare` und `debtRepayment` in den Finanz-Links des vollen
  und des Finanz-Backups; die Aufräumroutine entfernt Links, deren Schuld
  oder Ausgabe fehlt. *Tests:* `ExpenseSplitTests` (gezählter Betrag,
  teilweise und volle Rückzahlung, Begleichen von Hand, Prüfung der Eingabe,
  gleiche Anteile, Backup-Kreislauf, Aufräumen).
- **Ein Baustein für die Stilfarben.** Akzent, Kartenfläche und Kartenrand
  des gewählten Stils werden über einen Property Wrapper `@AppStyle` gelesen,
  statt dass 24 Views und Modifier in 14 Dateien Farbschema und gespeicherte Palette jeweils
  neu deklarieren und kombinieren. *Warum:* Die Code-Regeln verbieten Kopien,
  und eine Änderung an der Farbwahl geschieht jetzt an einer Stelle.
  *Auswirkung:* keine sichtbare Änderung; die Views aktualisieren sich wie
  bisher, wenn Erscheinungsbild oder Stil wechseln. *Tests:* Build und volle
  Suite.
- **„Heute“ im Depot misst gegen gestern.** Die Ansicht „Heute“ im Depot
  vergleicht jetzt mit dem Schlusskurs des vorigen Handelstags. *Warum:* Yahoo
  schickt seinen eigenen Vortageskurs nur bei kurzen Kursreihen; bei der
  Fünf-Jahres-Reihe, die Lifify lädt, ist der Ersatzwert `chartPreviousClose`
  der Kurs vor der ganzen Reihe, so dass „Heute“ den Gewinn von fünf Jahren
  zeigte. *Auswirkung:* Ohne Vortageskurs von Yahoo gilt der vorletzte
  Tagesschluss der Reihe. „Seit Kauf“ bleibt unverändert. *Tests:*
  `DepotBenchmarkTests` (Vortageskurs).
- **Aufgeräumtes Depot, ETF-Daten in den Einstellungen, Bereichssymbole und
  Reihenfolge in Gesundheit.** Das Depot zeigt nur die Sparpläne direkt;
  Anteile, Rebalancing, Kostenquote und der Vergleich mit dem MSCI World
  liegen auf einer eigenen Seite hinter „Weitere“, in der Liste und in der
  Kartenansicht gleich (eine gemeinsame Liste der Werkzeuge). Die
  Finanzseite macht es genauso: Budgetpools, Ausgabengruppen, Schulden,
  Zeitraumsrückblick und Ausgaben-Kalender liegen auf einer Seite hinter einem
  Link „Weitere Bereiche“, der sie in seiner Unterzeile nennt. Aktualisieren
  der ETF-Zusammensetzungen und eigene Dateien laden liegen nicht mehr in der
  Tiefenanalyse, sondern unter Einstellungen › Finanzen › ETF-Daten; dort steht
  auch, welche Fonds keine Länder und Sektoren haben. Einstellungen › Daten
  nutzt für Challenges und Gesundheit die Pokal- und Herzsymbole der
  Tableiste. Gesundheit › Training zeigt jetzt: Training anlegen, die
  Trainings, Muskelgruppen dieser Woche, den Verlauf, die Schritte und ganz
  unten die Pause für Urlaub und Krankheit, die aus den Einstellungen
  hierher kam. *Warum:* Das Depot war auf fünf Links gewachsen, und die
  ETF-Daten überluden die Analyse. *Auswirkung:* Kein geändertes Verhalten,
  nur Orte und Symbole.
- **Schnellerer Start: unveränderte Daten werden nicht mehr neu geschrieben.**
  Gemessen mit `LaunchTrace` auf dem iPhone des Eigentümers (iPhone Air,
  iOS 27, echte Daten), jeder Wert der Median von vier Starts nach dem ersten:

  | | 0.6.0 | 0.7.0 vorher | 0.7.0 jetzt |
  |---|---|---|---|
  | Hauptthread blockiert in den ersten 20 s | 4,6 s | 7,1–16,1 s | 1,4 s |
  | Längster einzelner Hänger | 0,9 s | 2,5–4,5 s | 0,5 s |
  | Fortschritt auf Home bereit | 1,0 s | 1,6–8,0 s | 0,6–0,9 s |

  *Warum:* SwiftData führt eine Historie jeder Änderung und arbeitet sie auf
  dem Hauptthread ab, wenn ein anderer Kontext speichert. Lifify schrieb Werte
  auch ohne Änderung neu: bei jeder Änderung alle Verknüpfungen einer Art, alle
  Trainingsverknüpfungen gelöscht und neu angelegt, Kalendertermine mit
  gleichen Werten, dazu Wiederholungsregeln und Renditen als JSON, dessen
  Schlüsselreihenfolge bei jedem Start anders war, so dass der gespeicherte
  Text nie passte. Auf dem Telefon des Eigentümers waren das etwa 10.000
  Historien-Einträge am Tag und 160.000 insgesamt. *Auswirkung:* Werte werden
  nur zugewiesen, wenn sie sich unterscheiden (`assignIfChanged`), JSON wird
  mit sortierten Schlüsseln geschrieben (`StableJSON`), Wiederholungsregeln
  werden nach Wert verglichen, Trainingsverknüpfungen in fester Reihenfolge an
  Ort und Stelle aktualisiert, und Historie älter als zwei Tage wird nach dem
  ersten Bild gelöscht (`HistoryPruning`, ab iOS 18). Das Ziel, den
  Hauptthread innerhalb einer Sekunde freizugeben, ist erreicht. Gespeicherte
  Daten ändern sich nicht. *Tests:* `HistoryChurnTests` (eine geänderte
  Verknüpfung ergibt eine Änderung in der Historie, ein gleicher Wert keine;
  Trainingsverknüpfungen und Wiederholungsregeln werden nicht neu geschrieben).
- **Abstinenz zahlt vor allem über ihre Stufen, und ein Rückfall kostet den
  Lauf.** Ein abstinenter Tag bringt jetzt ein Drittel der Basis-Coins der
  Challenge (mindestens einen), die Boni der Zeitstufen sind dafür dreimal so
  hoch (9 Coins und XP für die erste Stunde bis 2.100 für ein Jahr, mal
  Schwierigkeit; der Standardfaktor für schwer stieg von 2 auf 2,5). Ein
  Rückfall setzt die Stufen zurück und nimmt zurück, was der Lauf gezahlt hat:
  seine Tages- und Bonus-Coins als eine Buchung „Rückfall“, höchstens bis zu
  einem Guthaben von null, damit das Wallet nicht ins Minus geht, und seine
  XP, die nicht mehr zählen. Karte und Detail der Abstinenz zeigen XP neben den
  Coins, und das Formular nennt das tägliche Drittel. *Warum:* Lange abstinent
  zu bleiben soll viel mehr bringen als einzelne Tage, und ein Rückfall soll
  zählen. *Auswirkung:* XP werden aus dem gespeicherten Verlauf gezählt, daher
  zählen auch die XP von Läufen nicht mehr, die mit einem früheren Rückfall
  endeten, und das Level kann einmal sinken. Der geänderte Faktor für schwer
  gilt auch für Meilenstein-Leitern auf schwer, solange kein eigener Faktor
  gesetzt ist. Gespeicherte Daten ändern sich nicht. *Tests:*
  `CalendarPathTests` (Rückfall nimmt Coins und XP zurück, nie unter null; ein
  Drittel pro Tag, dreifache Stufen), `ProgressionTests` (nur der laufende Lauf
  zählt, neuer Faktor für schwer).
- **Einstellungen in kürzeren Bereichen mit eigenen Seiten; Abstinenz bekommt
  eine eigene Meilenstein-Box.** Allgemein verweist jetzt auf Mitteilungen
  (tägliches Briefing und Tagesabschluss). Finanzen behält Konten und Sperre
  und verweist auf Bank-Import und Trade Republic, Kurzbefehle und Mitteilungen,
  Depot (Gebühr, ETF-Daten, Rebalancing-Toleranz, Rendite, Dividenden, Zinsen)
  sowie Budget und Hinweise (Budgetwarnung, Notgroschen, Zeitraumsrückblick).
  Erfolge behält Kategorien und Kalenderabgleich und verweist auf Belohnungen
  (Streak-Freeze, Streak-Multiplikator, Meilenstein-Bonus). Auf der
  Meilenstein-Tafel verlassen die Abstinenzstufen Gesundheit und stehen in einer
  eigenen Box „Abstinenz“ zwischen Allgemein und Finanzen. Jeder Link auf eine
  Seite zeigt sein Symbol in einem getönten Kreis, und die Links einer Ebene
  stehen zusammen in einer Tabelle wie auf der ersten Einstellungsseite. *Warum:* Die
  Finanz-Einstellungen waren zu einer langen Liste gewachsen, und Abstinenz ist
  ein eigenes Thema. *Auswirkung:* Jede Einstellung ist noch da, einen Tipp
  tiefer; keine Einstellung, kein Schlüssel und kein gespeicherter Wert ändert
  sich. *Tests:* Build und die Fortschritts-Suites; keine Speicheränderung.
- **Mitteilungen in verspieltem Ton.** Jede Mitteilung ist in einem Ton neu
  geschrieben, wie bei Duolingo: kurz, warm, ein wenig frech, mit einem Emoji
  und immer mit dem, was zählt. Beispiele: „🔥 Deine Serie wackelt“,
  „Meilenstein geknackt: … 🎯“, „Level 12! 🎉“, „Netflix will mehr Geld 💸“,
  „Kündigungsfrist naht: … ✂️“, „Feierabend für heute? 🌙“. Der Titel des
  Briefings, der Abendstups einer offenen Challenge und der Level-Titel
  wechseln zwischen mehreren Fassungen über das neue `NoticeVoice.pick`, das
  nach einem festen Seed wählt (Tag oder Level); eine für denselben Tag neu
  geplante Mitteilung behält also ihren Wortlaut. Die Regel steht in
  CLAUDE.md. *Warum:* Die Mitteilungen lasen sich wie Systemmeldungen.
  *Auswirkung:* Nur die Texte ändern sich; Zeiten, Auslöser und Beträge
  bleiben. *Tests:* `NoticeVoiceTests` (feste Wahl, Wechsel über die Tage,
  jede Fassung des Abendstupses nennt die Challenge); die Szenario- und
  Schritt-Tests prüfen jetzt, was eine Mitteilung sagen muss, statt ihres
  genauen Wortlauts.
- **Echtes Liquid Glass auf schwebenden Bedienelementen.** Die Knöpfe, die
  über dem Inhalt schweben (Kurse aktualisieren, Kaufen und Verkaufen einer
  Position, Finanzen entsperren, die runden Plus-Knöpfe), zeichnen ab iOS 26
  Apples Liquid Glass und reagieren auf Berührung; iOS 17 bis 25 behalten das
  heutige dünne Material. Karten und Zeilen bleiben fest, wie es die
  Designregeln wollen. Formen, die das iOS-27-SDK abkündigt
  (`overlay`/`background` mit einer View als Argument,
  `ScrollView(showsIndicators:)`), nutzen jetzt ihre Closure-Form. *Warum:*
  Diese Bedienelemente ahmten Glas mit Unschärfe nach. *Auswirkung:* Nur diese
  Bedienelemente sehen ab iOS 26 anders aus. *Tests:* Build und der
  Glas-Linter (0 Fehler, 0 Warnungen); keine Speicheränderung.
- **Die ETF-Überschneidung zeigt die gemeinsamen Firmen.** Jedes Paar von
  Fonds ist eine Kachel, die zu den Firmen aufklappt, die beide Fonds halten,
  der größte gemeinsame Teil zuerst, mit dem Gewicht der Firma in Fonds 1 und
  Fonds 2. Der Link zur Überschneidung steht in der Tiefenanalyse unter der
  Ansichtswahl und über der Tabelle der Anteile; seine Erklärung liegt hinter
  einem „i“. „Weitere“ auf der Finanzseite ist jetzt dieselbe Kachel wie
  „Weitere“ im Depot, und ihre Seite heißt ebenfalls „Weitere“. *Warum:* Die
  Prozentzahl allein sagte nicht, welche Firmen doppelt sind. *Auswirkung:*
  Gespeicherte Daten ändern sich nicht. *Tests:* `FundAnalysisTests`
  (gemeinsame Firmen, ihre Gewichte und dass sie zusammen die Überschneidung
  ergeben).
- **Abstinenz bleibt aus dem Kalender, und ihre XP nutzen die Stilfarbe.** Der
  Challenge-Kalender listet Abstinenz-Challenges nicht mehr an einem Tag, wie
  Home es schon tat; die Regel steht jetzt in `ChallengeService.agenda`, damit
  jede Tagesliste ihr folgt. Die XP neben den Coins auf Karte, Detail und
  Stufen-Boni der Abstinenz nutzen die Stilfarbe wie die XP anderer
  Challenges. *Warum:* Abstinenz läuft mit eigenem Timer und ist keine
  Tagesaufgabe; die XP wirkten schwarz. *Auswirkung:* Gespeicherte Daten
  ändern sich nicht. *Tests:* `AgendaAndWalletTests` (Abstinenz steht nie in
  einer Tagesliste, auch nicht an einem vergangenen bezahlten Tag).
- **Erklärungen hinter einem „i“ statt Kleingedrucktem.** Rund 90
  erklärende Texte verlassen die Bildschirme: Abschnitts-Fußzeilen liegen
  hinter einem „i“ am rechten Rand der Abschnittsüberschrift (`InfoHeader`),
  die graue Zeile unter dem Titel einer Einstellung wurde zu einem „i“ nach
  dem Titel (`SettingLabel`), und lose Hinweise in Formularen und Karten
  wurden zu einer schmalen Zeile nur mit dem „i“ (`InfoNote`). Ein Tipp
  öffnet den Text in einer kleinen Blase, wie bei den Plus-Menüs.
  Statuszeilen, Fehler und Zahlen (letzte Sicherung, Apple Health nicht
  verfügbar, „noch x“, Ziele) bleiben sichtbar. Die Regel steht in CLAUDE.md.
  *Warum:* Die kleinen grauen Texte machten die Bildschirme unruhig.
  *Auswirkung:* Dieselben Erklärungen, einen Tipp entfernt; gespeicherte Daten
  ändern sich nicht. *Tests:* Build und die volle Suite.
- **Abstinenz: Eine neue Schwierigkeit bewegt auch die Coins, und Stufen
  zahlen halb so viele XP wie Coins.** Die Bonus-Buchungen des laufenden
  Laufs passen jetzt immer zur aktuellen Stufentabelle und Schwierigkeit: Bei
  jedem Abgleich und direkt nach einer neuen Schwierigkeit wird der Bonus jeder
  erreichten Stufe an Ort und Stelle auf seinen aktuellen Betrag gesetzt, ein
  fehlender gebucht, und ältere Korrekturen „Schwierigkeit angepasst“ des
  Laufs entfallen (`AbstinenceService.reconcileStepCoins`). Frühere Läufe
  bleiben, wie gebucht, weil ihr Rückfall ihre Coins zurückgenommen hat. Eine Stufe
  zahlt die Hälfte ihrer Coins als XP, kaufmännisch gerundet (1 h: 9 Coins,
  5 XP; 1 Jahr: 2.100 Coins, 1.050 XP, vor Schwierigkeit), damit Abstinenz
  wie eine Challenge vor allem Coins zahlt, ihre Stufen aber weit mehr XP
  bringen als ein Haken. Das Bearbeiten-Formular heißt „Abstinenz“.
  *Auswirkung:* XP werden abgeleitet, daher sinken die XP erreichter Stufen
  einmal auf die Hälfte, und das Level kann fallen. Gespeicherte Daten ändern
  sich nicht. *Tests:* `CalendarPathTests` (Schwierigkeitswechsel bucht und
  storniert die Differenz), `ProgressionTests` (halbe XP).
- **Der Ausgaben-Kalender zeigt die Tagessumme.** Ein angetippter Tag listet
  seine Ausgaben unter Datum und Tagessumme, derselben Summe, die seine Zelle
  einfärbt. *Auswirkung:* Gespeicherte Daten ändern sich nicht. *Tests:*
  Build; die Summe stammt aus `SpendingCalendar.days`, das seine Tests schon
  abdecken.
- **Neuer Stil „Messing“.** Obsidian Ash (#222222), Antique Brass (#CAC426)
  und Ivory Vapor (#FFFEEC): im hellen Modus elfenbeinfarbene Flächen mit
  Messing-Schimmer, im dunklen Modus aschgraue Flächen mit Messing-Akzenten.
  Der helle Akzent ist ein tieferes Messing, damit Text auf Elfenbein lesbar
  bleibt. Die Widgets nutzen den Messing-Akzent ebenfalls. *Speicher:* Die
  bestehende Stil-Einstellung erhält den neuen Wert `brass`; ältere Werte
  bleiben gültig, keine Migration. *Tests:* `FeatureScenariosTests` (fünf
  Stile, je mit eigener heller und dunkler Fläche).
- **Level-Seite mit jedem Rang, jedem Level und dem, was es brachte.** Ein
  Tipp auf die Level-Karte öffnet eine Aufstiegsseite: Bronze bis Legende mit
  allen Leveln, je mit XP-Schwelle, Coin-Belohnung und dem Tag, an dem es
  erreicht wurde; kommende Level zeigen die fehlenden XP. Ein erreichtes Level
  klappt auf zu den Challenges, Abstinenz-Tagen und -Stufen und
  Meilenstein-Stufen, die XP brachten, solange es das aktuelle Level war, nach
  Name zusammengefasst mit Anzahl. Der Verlauf nach Tagen ist ein Link oben auf
  dieser Seite. *Wie:* Das neue `ExperienceTimeline` listet jede XP-Zahlung mit
  ihrem Tag; die XP-Summe ist jetzt die Summe dieser Ereignisse, Karte und
  Seite können also nicht voneinander abweichen. *Auswirkung:* Gespeicherte
  Daten ändern sich nicht. *Tests:* `ProgressionTests` (XP landen im Level, in
  dem sie verdient wurden; die Summe entspricht der Zeitleiste).
- **Jedes „i“ sitzt an einem Titel, mit ausführlicheren Erklärungen, und die
  Einstellungen sind unter Überschriften gruppiert.** Kein „i“ belegt mehr
  eine eigene Zeile: Es sitzt neben einer Abschnittsüberschrift
  (`InfoHeader`), direkt nach dem Titel einer Zeile (`SettingLabel`) oder am
  Ende der Zeile eines Felds (das neue `infoAccessory`); `InfoNote` entfällt.
  Jeder Abschnitt mit „i“ hat eine Überschrift (z. B. Entwicklung, App, Apple
  Health und Schritte, Rückblick, Weitere Einstellungen), und die Blasen
  erklären jetzt vollständig, was eine Einstellung tut, ihre Regel und ein
  Beispiel (Entwicklermodus, Zeitraumsrückblick, Briefing, Gebühr,
  Dividenden, Zinsen, Freezes, Streak-Multiplikator, Sicherung, Zurücksetzen,
  Bankimport, Kurzbefehle, Trade Republic, Abstinenz-Stufen und mehr). Die
  Seite Allgemein fasst Mitteilungen und Version unter „App“ zusammen. Übrige
  graue Hinweise (Apple Health, Schritt-Diagramm, Prognose-Zuordnungen,
  Klassenanteile, die Statuszeile der automatischen Sicherung auf der
  Daten-Seite) liegen hinter einem „i“; die Daten-Seite zeigt den
  Sicherungsstand als kurzen Wert, nutzt für alle Bereiche dieselbe
  Symbolfamilie und lässt „(Training und Mahlzeiten)“ weg. *Auswirkung:*
  Gespeicherte Daten ändern sich nicht. *Tests:* Build und die volle Suite.
- **Bordeaux in Arterial Nocturne, Petal Inertia und Bleached Bone.** Der Stil
  Bordeaux nutzt jetzt #890105 als Akzent und Schimmer, Rosé #FEEAF6 und
  Knochenweiß #F6F5E1 als helle Flächen und im dunklen Modus ein fast
  schwarzes Rot mit hellerem Rot als Akzent; die Widgets nutzen das neue Rot.
  Der gespeicherte Stilwert bleibt `bordeaux`, keine Migration. *Tests:*
  `FeatureScenariosTests`.
- **Kürzere Tagesabschluss-Kachel.** Home zeigt „Tagesabschluss verfügbar“ mit
  „Hier starten“ in der Stilfarbe, statt die Schritte aufzuzählen.
- **Liquid Glass am Umschalter der Bereiche.** Der Umschalter oben in Erfolge
  und Gesundheit (Challenges/Meilensteine und Ähnliches) schwebt als
  Bedienelement über den Inhalten und ist deshalb ab iOS 26 echtes Liquid
  Glass, das auf Berührung reagiert, mit gleitender Auswahl; vor iOS 26 bleibt
  das Kartenaussehen. Der Kontofilter in Finanzen bleibt, wie er ist.
  *Tests:* Build und der Glas-Linter ohne Befund.
- **Niedrigere Coins der Abstinenz-Stufen, und keine Anlegen-Buttons in der
  Challenge-Liste.** Eine Abstinenz-Stufe zahlt jetzt 40 % der bisherigen
  Basis-Coins: 4 für die erste Stunde bis 840 für ein Jahr (bisher 9 bis
  2.100), mal Schwierigkeit; die XP bleiben halb so hoch wie die Coins. Die schon
  gebuchten Boni des laufenden Laufs ändern sich beim nächsten Start auf die
  neuen Beträge, ihre XP folgen sofort. Die Buttons „Abstinenz anlegen“ und „Sport
  anlegen“ unter ihren Abschnitten entfallen; beides bleibt im Plus-Menü oben
  rechts. *Tests:* `ProgressionTests`, `CalendarPathTests`,
  `FeatureScenariosTests`.
- **Ein wärmerer, verspielterer Look mit hervorgehobenen Aktionskacheln.** Die
  Schrift ist überall rund, Abschnittstitel sind kräftiger, Karten tragen statt
  eines grauen Schattens einen leichten Schimmer, Rand und Schein in der
  Stilfarbe, und der Hintergrund bekommt einen dritten weichen Schein.
  Kacheln, die etwas starten (Training anlegen, Tagesabschluss, Wochenplan,
  Foto und manuelle Mahlzeit, die Depot-Links, der Tagesverlauf auf der
  Level-Seite, Abzeichen, die Pause), sind jetzt Aktionskacheln
  (`appActionTile`): Verlauf und Rand in der Stilfarbe, das Symbol in einem
  gefüllten Kreis, ein Pfeil in der Akzentfarbe und ein federnder Druck
  (`.bouncy`). Hinweise auf Home, die etwas verlangen (heute abhaken,
  Streak-Freeze kaufen), sind ebenfalls Aktionskacheln, mit einer gefüllten
  Kapsel „Im Shop kaufen“; Hinweise, die nur berichten (Belohnung, erreichte
  Stufe), bleiben ruhig. Keine Funktion entfällt. *Tests:* Build und die volle Suite.
- **Weniger Level-Coins, und das Wallet enthält die Levelbelohnungen immer.**
  Ein neues Level zahlt 2 Coins je Level statt 5, und die Rang-Boni sinken auf
  40 % (Silber 40 bis Legende 2.000). Level-Buchungen folgen jetzt dem Level
  wie die Abstinenz-Boni: Jedes erreichte Level über der Untergrenze der
  ersten Prüfung hat genau eine Buchung zum aktuellen Betrag, eine doppelte
  entfällt, und die Buchungen nicht mehr erreichter Level entfallen und zahlen
  beim Wiederaufstieg erneut (`LevelRewards.settle`). Vorher blieb die Marke
  „bezahlt bis“ beim höchsten Level stehen, so dass nach einem gesunkenen
  Level (halbe Abstinenz-XP) neue Aufstiege bis zu dieser Marke nichts
  buchten. Die Untergrenze wird einmal gespeichert (`levelRewarded/floor`);
  für bestehende Stores liegt sie eins unter dem niedrigsten gebuchten Level.
  *Tests:* `ProgressionTests` (Beträge, Untergrenze, verlorene Level, erneute
  Zahlung).
- **Jede Meilenstein-Stufe zahlt einmal je Zeitraum, und das Wallet listet
  Level in Reihenfolge.** Die einmalige Umstellung der Monats- und
  Jahresleitern auf Zeiträume hat ihre Erreicht-Marken gelöscht, die Coins
  aber behalten, so dass Stufen des laufenden Jahres ein zweites Mal erreicht
  und bezahlt wurden. Bei jeder Meilenstein-Prüfung behält
  `MilestoneLedger.reconcile` jetzt eine Buchung je Leiter, Stufe und
  Zeitraum (die der Erreicht-Marke am nächsten), entfernt die übrigen und
  setzt eine Stufe mit Marke auf die aktuelle Belohnung; nach früheren Regeln
  bezahlte Stufen ohne Marke behalten ihre Beträge. Im Wallet stehen
  gleichzeitige Buchungen vom höchsten Level oder der höchsten Stufe abwärts
  statt in zufälliger Reihenfolge (`CoinLedgerOrder`). *Tests:*
  `ProgressionTests` (Doppelung in einem Zeitraum, anderes Jahr bleibt,
  Reihenfolge gleichzeitiger Buchungen).
- **Ersparnis bei Abstinenz und Wallet-Zeilen nach Art.** Eine Abstinenz kann
  zeigen, wie viel Geld sie spart: Ihr Formular bekommt einen Abschnitt
  „Ersparnis“ mit Schalter, Preis einer Einheit, Name der Einheit und wie
  lange eine Einheit gereicht hat (Stunden, Tage, Wochen), dazu den Betrag pro
  Monat. Die Detailansicht zeigt dann die Ersparnis des laufenden Laufs groß
  in Grün und die Summe über alle Läufe, wobei frühere Läufe bis zu ihrem
  Rückfall zählen (`AbstinenceSavings`, `AbstinenceSavingsStore`). Gebucht
  wird nichts. Im Wallet lautet jede Buchung jetzt „Art: Nachricht“ mit dem
  Symbol der Art in einem getönten Kreis: Meilenstein, Abstinenz, Challenge,
  Levelaufstieg, Shop, Geburtstag oder Sonstiges, unterschieden über Bezug
  und Titel der Buchung (`CoinBookingClassifier`). *Speicher:* eine neue
  Link-Art `abstinenceSavings` in den Challenge-Datensätzen, damit sie im
  Backup mitreist; ein altes Backup ohne sie lässt die Ersparnis aus; keine
  Schemaänderung. *Tests:* `AbstinenceSavingsTests` (Beträge, Summe mit
  Rückfällen, Backup-Kreislauf und Entfernen, jede Wallet-Art).
- **Kostenquoten füllen sich selbst, Depotzeilen zeigen ihre Art, Abstinenz-Ausnahmen sind zurück, und ein zufälliger Stil.**
  - Was: Die Kostenquote holt die TER jedes Fonds ohne Wert aus dem Fondsprofil von Yahoo Finance; eingetippte Werte werden nie überschrieben. Depotzeilen zeigen ein rundes Symbol für ETF, Aktie, Derivat oder Krypto, Stücke × Kurs und den Einstand Ø je Stück. Eine Abstinenz kann wieder eine Ausnahme im Shop anbieten, über einen Schalter im Formular; Lifify legt die Belohnung an und bepreist sie mit den Boni der letzten drei geschafften Stufen, mindestens der ersten drei. Die Stilwahl bekommt „Zufällig“, ein Stil je Start. Der Freeze-Hinweis auf Home ist eine einzige antippbare Kachel mit einer kurzen Zeile je Challenge.
  - Warum: Die Kostenquote blieb leer, weil nichts sie füllte; die Shop-Ausnahme war nur über das Belohnungsformular erreichbar; die Depotliste war reiner Text.
  - Auswirkung: Die meisten breiten Indexfonds bekommen ihre Quote beim Öffnen; kleine Themen- und Xtrackers-Fonds bleiben zum Eintragen offen. Speicher: eine neue Verknüpfungsart `abstinenceExceptionOffer` im Challenge-Backup (keine Schemaänderung); der Stilwert „random“ steht im bestehenden Schlüssel, ältere Versionen lesen ihn als Grün. Tests: `anExceptionCostsTheLastThreeReachedStepsAtLeastTheFirstThree`, `theCostRatioIsReadFromYahoosFundProfile`, `positionsAreSortedIntoTheirKinds`, `randomShowsOneRealPaletteForTheWholeRun`.
- **Wöchentliche Streaks haben ein festes Ziel, und „Heute“ im Depot zeigt die heutige Bewegung.**
  - Was: Eine wöchentliche Challenge hat ein Ziel pro Woche, von Hand gesetzt oder aus Wochentagen oder verknüpften Terminen gelesen; eine Woche darunter verbraucht je fehlendem Haken einen Freeze (einer von drei erledigt: zwei Freezes) oder bricht, wenn die Freezes nicht reichen, die Streak. Freezes lassen sich ohne Grenze kaufen. Die Finanzübersicht bewertet die laufende Periode für die Depot-Änderung mit heute.
  - Warum: Das Ziel kam aus den Kalenderterminen einer vergangenen Woche, die ohne Training gelöscht werden; eine verpasste Woche hatte so kein Ziel, und die GYM-Streak brach nie. Die Depot-Änderung nutzte das Periodenende, einen künftigen Tag, an dem sich ohne Renditeszenario kein Kurs bewegt, und zeigte 0 %.
  - Auswirkung: Streaks werden von Beginn an neu berechnet, verpasste Wochen verbrauchen jetzt Freezes oder setzen die Streak zurück. Speicher: neue Verknüpfungsart `weeklyTarget` im Challenge-Backup (keine Schemaänderung). Tests: `missedWeeksSpendFreezesThenBreakTheStreak`, `weeklyQuotaResetsAfterFreezes`, `aGoalTypedByHandCountsAnyDay`, `theAutomaticGoalReadsWeekdaysOrTheBusiestWeek`, `theRunningPeriodShowsTodaysMoveNotZero`.
- **Home-Mitteilungen sind als Mitteilungen erkennbar und schließbar; Abstinenz-Ausnahmen haben eine Grenze.**
  - Was: Mitteilungen und der Tagesabschluss stehen in der Willkommens-Box unter „Mitteilungen“ mit Zahl, jede als Kachel in der Stilfarbe mit einem x in der Stilfarbe; eine geschlossene bleibt nach einem Neustart zu, eine tägliche ist am nächsten Tag wieder da. „Streak in Gefahr“ nennt die Challenges und ist als Ganzes ein Knopf in den Shop, ohne eigenen Kaufknopf und ohne Hakenzahl. Die Shop-Ausnahme einer Abstinenz lässt sich auf eine Zahl pro Woche oder pro Monat begrenzen; ihre Shop-Kachel nennt die Abstinenz unter einem Etikett „Ausnahme“ und zeigt, was übrig ist, etwa „Noch 2 von 3 diese Woche“.
  - Warum: Eine einzelne Mitteilung sah nicht wie eine Mitteilung aus und ließ sich nicht wegräumen; Ausnahmen ließen sich ohne Ende kaufen, und ihre Kachel schnitt den Namen nach „Ausnahme:“ ab.
  - Auswirkung: Speicher: Verknüpfungsarten `dismissedNotice` und `abstinenceExceptionLimit` im Challenge-Backup (keine Schemaänderung). Tests: `aClosedDailyNoticeIsBackTheNextDay`, `aOneTimeNoticeStaysClosedAndOldOnesAreForgotten`, `aWeeklyLimitStartsAgainOnMonday`, `aMonthlyLimitDoesNotResetAfterAWeek`, `aUsedUpExceptionCannotBeBought`.
- **Acht Stile.**
  - Was: Grün, Blau und Violett heißen jetzt Jade, Ozean und Amethyst; neu sind Polarlicht (Mitternacht, Mint, Eisblau), Sunset (Koralle, Pfirsich, Sand) und Aurora (Violett, Pink, Türkis), jeweils mit eigenem hellen und dunklen Aussehen und Widget-Akzent.
  - Warum: Mehr Auswahl und Namen mit mehr Charakter.
  - Auswirkung: Die gespeicherten Werte „green“, „blue“ und „violet“ bleiben, gewählte Stile und Backups behalten ihren Stil; ältere Versionen lesen die drei neuen Werte als Grün.
- **Alle Texte liegen in Sprachdateien.**
  - Was: Die 1.670 Texte der App, der Packages und der Widgets sind aus dem Code in `de.lproj` und `en.lproj` in LififyCore gezogen, je Bereich eine Datei (General, Finance, Challenges, Health). Der Code liest sie über Konstanten wie `Strings.Finance.costRatio`; Texte mit Werten sind Funktionen mit nummerierten Platzhaltern. Texte von Abzeichen, Wochentagen, Muskeln und Widgets haben Schlüssel aus ihren Daten. Die Spracheinstellung wählt den Ordner; die Widgets bekommen sie aus ihrem Schnappschuss.
  - Warum: Texte mitten im Code waren schwer zu finden und zu ändern, und eine weitere Sprache hätte Änderungen überall gebraucht.
  - Auswirkung: Jede Ansicht zeigt dieselben Texte wie vorher. Ein Text, der in einer Datei fehlt, erscheint mit ⚠︎ markiert. Keine Änderung an Speicher oder Backup. Tests: `bothLanguagesHoldTheSameKeysAndPlaceholders`, `dataKeysFindTheirTexts`, `valuesFillTheirPlaceholdersInOrder`; die bestehenden Tests, die Texte vergleichen, laufen unverändert.
- **Wischen zwischen den Seiten von Gesundheit und Challenges, und keine doppelten automatischen Challenges.**
  - Was: Ein Wischen zur Seite blättert bei Gesundheit zwischen Training und Ernährung und bei Challenges zwischen Challenges und Meilensteinen; der Umschalter bleibt oben, die Seiten scrollen für sich. Automatische Challenges (Schritte, Kalorien) bieten „In Apple Erinnerungen speichern“ nicht mehr an; eine Kopie, die entstand, als dieser Schalter ihre Kennung ersetzte, wird beim Start ins Original zurückgeführt (`AutomaticChallengeRepair`): Das Original bekommt seine Kennung und die Haken der Kopie zurück, die Kopie wird gelöscht.
  - Warum: Zum Wechseln war ein Tipp oben nötig. Speichern einer automatischen Challenge mit eingeschalteten Erinnerungen gab ihr eine Erinnerungs-Kennung, Lifify fand sie nicht mehr und legte ein zweites „5.000 Schritte“ und „Kaloriendefizit“ mit eigenen Freezes an.
  - Auswirkung: Eine Seite je Wischen, ohne dass die Kachel unter dem Finger angetippt wird. Die Doppelten im Shop und in den Listen verschwinden beim nächsten Start; der Verlauf bleibt beim Original. Keine Schema- oder Backup-Änderung. Test: `theOriginalGetsItsMarkBackAndTheCopyGoes`.
- **Einmalige Challenges ohne Tag, und eine Rückfrage vor jedem Haken.**
  - Was: Das Formular einer einmaligen Challenge hat „An einem Tag“ mit Datum; aus, steht die Challenge an keinem Tag, und ihre Apple-Erinnerung bekommt kein Fälligkeitsdatum. Ein verknüpfter Termin setzt den Tag, und ein gewählter Tag zeigt seine Termine zuerst. Ein Tipp auf eine Challenge (Liste, Verlauf, Kalender, Home-Mitteilung) öffnet eine kleine Karte mit Coins, XP und Streak-Schritt; „Abhaken“ ist in der Stilfarbe gefüllt, „Abbrechen“ eine graue Fläche, und Zurücknehmen ist rot. Challenge-Kacheln, deren Text nur die Zeitplan-Zeile ist, zeigen XP, Coins und Streak in einer Zeile darunter statt in einer Spalte, und Home-Zeilen ohne Streak halten ihre Coins am rechten Rand. Beim ersten Start verlieren einmalige Challenges, deren Tag nur der Moment ihres Anlegens war, diesen einmal. Wischen von Training zu Ernährung rechnet die Coins des Tags erst nach dem Wischen ab.
  - Warum: Einmalige Challenges bekamen den Moment ihres Anlegens als Tag, so stand jede neue unter heute. Ein einzelner Tipp hakte eine Challenge versehentlich ab. Das Abrechnen der Coins während des Wischens ließ es ruckeln.
  - Auswirkung: Neue einmalige Challenges warten in der Liste, bis sie einen Tag bekommen; der Haken ist einen Tipp länger, aber nie aus Versehen. Die drei Kopien des Abhak-Ablaufs in Home, Liste und Kalender teilen sich jetzt `ChallengeFinish.begin`. Speicher: Das optionale `startDate` bleibt bei einer einmaligen Challenge ohne Tag leer (keine Schemaänderung; ältere Versionen lesen das ebenfalls als „kein Tag“); die einmalige Reparatur merkt sich der AppDefaults-Schlüssel `lifify.oneTimeDay.repaired`. Tests: `theQuestionNamesCoinsXPAndTheStreakStep`, `takingBackShowsTheBookedCoins`, `aOneTimeChallengeWithoutADayShowsOnNoDay`, `theCreationStampIsClearedOnceButChosenDaysStay`.
