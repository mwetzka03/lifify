# Changes in 0.6.0

[English](#english) · [Deutsch](#deutsch)

## English

### Overview

Version 0.6.0 first improves the code base (part A) and then adds new features
(part B). Part B is complete. From part A, the rebuild of two screens and part
of the method splitting are still open (see "A8: Data screen, naming, and what
is still open"). After that come the owner's feedback rounds, newest last:
achievements with levels, gem ranks, milestones, walking and depot badges;
Home, calendar, and history polish; and finance fixes such as the Trade
Republic knock-outs, the IPO allocation, and the depot value of the running
period.

### 0.6.0: Testable calendar access (A1)

- **What:** All access to the system calendar and Reminders now goes through
  the `CalendarGateway` protocol. The app uses `EventKitCalendarGateway`. Tests
  use a stand-in that records every call.
- **Why:** The paths that rewrite or delete real calendar events had no tests.
- **Effect:** No visible change. New tests cover the event rewrite after
  checking off, `WorkoutCalendarSync.apply` and `cleanup`, abstinence bonuses
  through `settle` and a relapse, the calendar import, and restoring full and
  Health backups.
- **Side effects:** Tests can no longer reach a real calendar. When several
  events move at once, their calendar rewrites now run one after another
  instead of in parallel. The duplicated recurrence translation is now shared.

### 0.6.0: Leaner screens (A2, in progress)

- **What:** The depot and the challenge board calculate through screen models
  (`PortfolioScreenModel`, `ChallengeBoardModel`). A booking row resolves its
  category and sale result once per render.
- **Why:** The depot repeated its calculations for every row. Every challenge
  card searched the completions of all challenges.
- **Effect:** Same values and same look, with faster first opens. Release build
  in the iPhone 17 simulator with 5,000 bookings, 30 holdings, 1,200 lots, 365
  prices per holding, 100 challenges, and 3,000 completions:

  | Screen | Before (median) | After (median) |
  | --- | ---: | ---: |
  | Depot | 1.9 s | 0.5 s |
  | Challenges, run 1 | 1.8 s | 0.6 s |
  | Challenges, run 2 | 3.6 s | 0.35 s |

- **Limits:** Simulator runs vary widely, so only clear differences count. The
  finance overview, transactions, and data management showed no measurable
  change. An extra forecast cache for the overview brought no gain and was
  removed again.
- **Measuring:** `ScreenPerformanceTests` is skipped in normal test runs and
  starts with `TEST_RUNNER_LIFIFY_MEASURE=1`.

### 0.6.0: Old group column removed (A3)

- **What:** Database schema V4 removes `ChallengeItem.groupID`. Before the
  column is dropped, the migration copies a group that exists only there into
  `groupIDsRaw`.
- **Why:** Group membership was stored twice.
- **Deviation from the plan:** `groupIDsRaw` stays, because it is the current
  source of all group memberships. Removing it would lose them. No other
  column turned out to be unused and safe to remove.
- **Effect:** No visible change. A database written by the real 0.5.5 code is
  now a test fixture with invented data. It opens with all data and groups.
- **Tests changed:** The single-group test now checks `groupIDs`. The old
  normalization test was replaced by the migration tests, because a record
  with only the old column can no longer exist after the migration.

### 0.6.0: Readable documents (A5)

- **What:** Long passages in `FINANCE.md` are now lists. The setup screen says
  Health (workouts and meals) instead of Training for a partial restore.
- **Why:** The rules were hard to scan, and the area has been called Health
  since 0.5.5.
- **Effect:** The wording of every finance rule is unchanged. A script compared
  all words before and after the reformatting.

### 0.6.0: Developer mode no longer changes real coins (A6)

- **What:** While developer mode shows another day, Lifify records coin
  bookings, check-offs, purchases, freezes, abstinence bonuses, and the
  birthday bonus. Back on the real day, at launch, or when the mode is turned
  off, exactly these changes are undone.
- **Why:** Simulated days used to pay coins permanently.
- **Effect:** Developer mode can be used for testing without changing the real
  wallet. Bonuses can be earned again on their real day.
- **Today:** Meal rewards now follow the simulated day.
- **Deliberately on the real clock:** The cleanup of past training events
  stays on the real date, so a simulated day can never delete real events from
  the iOS calendar.
- **Limits:** Meals entered on a simulated day stay, only their coins and
  fast-food charges are undone. A real booking removed during a simulation is
  not restored. A backup made during a simulation contains the simulated
  bookings as normal data.

### 0.6.0: Face ID for Finance (A7)

- **What:** The Finance tab unlocks with Face ID or the device passcode and
  locks again when the app goes to the background. The switch is under
  Settings, Finance, and is on by default. A second switch decides whether
  finance widgets may show amounts (off by default).
- **Why:** Financial data should stay private when someone else holds the
  unlocked phone.
- **Effect:** While locked, the finance screens are not built at all.
- **Added safeguards:** Turning the lock off or showing amounts in widgets asks
  for Face ID. A backup never carries these switches.
- **Limits:** Only the Finance tab is locked, as agreed. Home and the finance
  settings still show their content. A device without a passcode cannot be
  locked, so Finance stays open there.

### 0.6.0: Reference test for money paths (A8)

- **What:** `MoneyReferenceTests` runs bank import, Trade Republic statement and
  live session, bank notices, home budget, and forecasts on fixed data at a
  fixed date. It compares the full result with a stored reference.
- **Why:** The long finance methods are split next, and their results must stay
  the same.
- **Effect:** No visible change. `FinanceClock` makes the time fixable in tests.
  Tests no longer load live prices.
- **Limits:** The reference covers the main paths. Rarely used repair paths for
  older Trade Republic imports are only partly covered, so they stay unsplit
  until they have their own tests.

### 0.6.0: Progressive overload (B11)

- **What:** Each exercise in a running workout shows a suggested weight. It
  rises by an adjustable step (default 2.5 kg) when the last session reached
  every target rep, and stays the same otherwise. The plan shows the volume of
  each exercise per session.
- **Why:** The next weight should not have to be worked out by hand.
- **Effect:** The suggestion is applied only with a tap. The existing hint after
  three successful workouts stays and takes priority.

### 0.6.0: Meal favorites (B12)

- **What:** A heart marks a meal as a favorite. Favorites and recently eaten
  meals appear above the day's meals and are entered again with one tap.
- **Why:** Regular meals should not have to be typed or photographed each time.
- **Effect:** A new entry copies name, nutrients, and kind, but no photo. A
  repeated fast-food meal is charged again like any new one. Favorites are part
  of full and Health backups.

### 0.6.0: Monthly review and subscription detection (B4, B5)

- **What:** Finance, More now has a monthly review and subscription suggestions.
  The review compares the last finished period with up to six earlier ones per
  category, largest deviation first. It follows the chosen period mode. An
  optional notification opens it when a period ends.
- **Subscriptions:** Repeated payments to the same payee, within 10 % of the
  usual amount, at a weekly, biweekly, monthly, or yearly rhythm, with at least
  three payments, are suggested as fixed costs. Dismissed suggestions stay
  dismissed and are part of the backup.
- **Why:** Unusual spending and forgotten subscriptions should be easy to spot.
- **Effect:** Adding a suggestion creates the fixed cost and links its past
  payments. A subscription whose payments have stopped is not suggested.
- **Tests changed:** The navigation test now expects the two new links.

### 0.6.0: Budget warnings (B3)

- **What:** A local notification appears when a variable cost or budget pool
  reaches 80 % and 100 %, and when today's budget is exceeded. Thresholds and
  switches are under Settings, Finance.
- **Why:** An overspent budget should be noticed while it can still be changed.
- **Effect:** The check runs after every saved booking, including Shortcuts and
  imports. Each threshold notifies once per period. Only the running period
  counts, and several warnings arrive as one notification.

### 0.6.0: Dividend overview and forecast (B6)

- **What:** Finance, More now lists received dividends per position, month, and
  year, plus a forecast of the next twelve months.
- **Why:** Dividend income was only visible as single bookings.
- **Effect:** The forecast repeats each payment of the last twelve months one
  year later, using its dividend per share and the shares held then, including
  future savings plan shares. Accumulating ETFs pay nothing and do not appear.
- **Tests changed:** The navigation test expects the new link.

### 0.6.0: Optional return scenario (B7)

- **What:** A switch under Settings, Finance, Depot lets ETFs grow in future
  forecast periods at their own historic return: 10 years, else 5 years, else
  3 %. The screen lists each position's rate and basis, and the ETF detection
  can be corrected by hand.
- **Why:** A forecast with flat prices understates a long-term ETF depot.
- **Effect:** Off by default, and then every forecast stays exactly as before.
  Past periods and the running period never change. Values with the scenario
  are marked. Stocks, crypto, and other positions keep today's price.
- **Limits:** Past returns are no guarantee. Returns come from Yahoo Finance in
  the listing's currency.

### 0.6.0: Depot shares, design and deep analysis (B8)

- **What:** The shares screen now uses the app's styles and has a switch between
  Normal and Deep analysis. Deep analysis breaks ETFs into their companies and
  shows each company's share of the whole depot.
- **Data:** Xtrackers and VanEck files are downloaded at most once a week. Index
  ETFs from iShares and Amundi use the Xtrackers fund on the same index. For
  anything else, a CSV or Excel file can be imported by hand and takes priority.
- **Deviation from the plan:** The iShares website no longer offers a direct
  holdings download, so Xtrackers replaces iShares as the index stand-in.
- **Open:** iShares MSCI World Small Cap and iShares Space Technologies have no
  automatic source and need a manual import.
- **Effect:** Entries below 0.1 % are combined into Other. Leveraged ETFs count
  with their leverage, which is explained under the list.

### 0.6.0: Siri and Shortcuts (B2)

- **What:** New actions check off a challenge, log a meal, and read the remaining
  budget. They work by voice and in the Shortcuts app.
- **Why:** Small daily entries should not need the app to be opened.
- **Effect:** Sport with a linked training and abstinence cannot be checked off
  this way. A check-off never removes an existing one. A meal with a favorite's
  name takes its nutrients. The budget answer needs an unlocked device.

### 0.6.0: Apple Health (B10)

- **What:** An optional switch under Settings, Health connects Apple Health. It
  reads weight, steps, active energy, and resting pulse, and saves finished
  workouts. The Health tab shows today's values and a short history as numbers.
- **Why:** Body data and training should not have to be kept twice.
- **Effect:** Without permission, everything works as before. A newer weight
  updates the body data and so the calorie target. Each workout is saved once.
- **Setup:** The app now needs the HealthKit capability. See the setup steps for
  the Apple Developer account.
- **Not built:** Sleep stays out until the owner decides.

### B1 and B9: Widgets and workout Live Activity

- **Widgets:** Daily budget, Today (interactive), Coins & Streak, Portfolio, Next workout, Overview, and three Lock Screen widgets. Why: the plan for 0.6.0. Effect: key values are visible without opening the app.
- **Data path changed from the plan:** the database stays where it is. The app writes a small snapshot file into the App Group. Why: moving the store risks real data, and a widget writing to it could bypass the booking rules. Effect: no migration; widgets show the state of the last app update.
- **Check-off in a widget:** the tap is queued and disappears from the widget at once. The app books it with all rules the next time it runs. Effect: coins and streak change only after the app was opened.
- **Finance lock:** with the lock on, amounts are not even written to the snapshot unless "show finance values in widgets" is on.
- **Sport with a linked training** cannot be checked off in a widget. A tap opens the training and never replaces a running session.
- **Live Activity:** plan, exercise, set, session time, and rest timer on the Lock Screen and in the Dynamic Island, for running workouts only.
- **Setup:** the App Group `group.com.mwetzka03.lifify` and the target `com.mwetzka03.lifify.widgets` must exist in the Apple Developer account for a device build.

### A8: Data screen, naming, and what is still open

- **Data screen:** it no longer keeps 20 live queries. It reads the data only when a backup is made. Why: the queries served only the export. Effect: same backup, lighter screen.
- **Meal recognition:** `thinking` is now `disablesThinking`, which is what the flag does. The request is unchanged.
- **Still open from A8 and A2:** `DashboardView` and `TransactionsView` are not rebuilt, and about 160 methods stay over 30 lines, mostly in Trade Republic, backup, and views. Why: they touch money and backup paths and should change only after the first test on a real iPhone.

### Fix: Finance summary after editing a plan row

- **What:** The finance summary now recalculates when the amount, account, schedule, or state of a fixed cost, income forecast, budget, shopping item, split, or account changes. Before, it noticed only a new or removed row.
- **Why:** After editing, for example, the amount of a fixed cost, the summary kept the old value until another change happened.
- **Effect:** The summary is current right after saving. The booking list reacts the same way to changed accounts. A rename alone does not trigger a recalculation.

### Fix: Database stays in the app's folder

- **What:** The database path is now fixed to the app's own folder (`Application Support/default.store`).
- **Why:** Found on the iPhone. With the new App Group, SwiftData copied the database into the group container on its own and used that copy. The archive and recovery steps still looked in the app folder.
- **Effect:** The app uses its original database again. A copy from the first 0.6.0 launch stays unused in the App Group; nothing was deleted. A test pins the path.

### Owner feedback: Steps under Training

- **What:** A Steps area under Training, between the plans and the history: today, average of 7 and 30 days, best day, and a bar chart of 7 or 30 days with the average as a line. It replaces the Apple Health card above the tabs.
- **Why:** The owner found the card unhelpful and wants the steps where training is.
- **Effect:** Averages leave out today and days without data. Lifify now reads only weight and steps; active energy and resting pulse are no longer read. Writing finished workouts to Apple Health is unchanged and is now named in the switch's text.

### Owner feedback: Subscriptions, dividends, and the deep analysis

- **Subscriptions:** The suggestions moved from More to the top of the fixed costs, folded by default. Why: they belong where fixed costs are made.
- **Dividends:** They moved from More into Income, folded under the income forecasts. The list shows only positions that still pay; sold funds appear only in the received total. The forecast is only shown and does not count in any forecast or balance.
- **Deep analysis chart:** The chart combines everything below 0.5 % into Other; the list keeps 0.1 %. Why: the pie was unreadable with many thin slices.
- **Missing fund splits:** Trade Republic names funds without the provider, for example "Rare Earth & Strategic Metals USD (Acc)". Funds are now found by ISIN first. Effect: AI & Big Data, Rare Earth, Space Innovators, and World ex USA are split again. iShares World Small Cap and Space Technologies still need a manual import.

### Owner feedback: Calorie note and daily briefing

- **Calorie note:** At 20:00 the calorie challenge reports the day against the goal instead of "still waiting for a check": under the deficit target it praises and says the kcal left, when building muscle it says the kcal still missing. It is rescheduled after each change of the meals.
- **Daily briefing:** The salary line is gone. Why: the owner finds it useless every day.

### Owner feedback: Depot gains in future periods

- **What:** In a future period, a position's gain is the forecast value minus today's purchase cost plus every savings plan amount until the period end. "Today" shows the growth from today's value plus the new money. Depot screen and the depot tile both use it.
- **Why:** With the return scenario on, the value grew while the gain stayed at today's figure.
- **Effect:** With the scenario, the gains grow with the forecast. Without it they stay at today's gain, as before. Today and past periods are unchanged.

### Owner feedback: Step pages and the home activity card

- **Step pages:** A swipe on the step chart, or its arrows, shows the 7 or 30 days before; the line shows that page's average. Lifify now reads one year of steps for this.
- **Home:** Under the calendar, a card shows the steps and the planned trainings of the chosen day, week, or month. Week and month show the sum and the daily average. Trainings come from calendar events with linked plans, directly or through their challenge, and show a check once a session of that plan finished that day.
- **Why:** The owner wants to look back and see activity next to the calendar. Effect: a moved or deleted event changes the card at once.

### Owner feedback: Steps in the Overview widget

- **What:** The large Overview widget shows today's steps under the next training, with the time they were read.
- **Why:** Requested by the owner. A widget cannot read Apple Health itself, so the app reads today's steps whenever it comes to the front and writes them into the widget data.
- **Effect:** The number is as fresh as the last app start; the time says so. With Apple Health off, or on a new day before the app ran, the line stays away.

### Owner feedback: iShares holdings load by themselves

- **What:** iShares is a third provider. Its holdings come as CSV from BlackRock's product data service, the same file the fund page offers. iShares MSCI World Small Cap and iShares Space Technologies are mapped by ISIN.
- **Why:** Both needed a manual import before.
- **Effect:** All of the owner's funds are split automatically. Only fund identifiers are sent. README names the new source under privacy.

### Owner feedback: Dividends in the income forecast (switch)

- **What:** A switch "Dividends in income forecast" under Settings, Finance, Portfolio, off by default. When on, each expected dividend after today counts as planned income in the period's income, projected balance, and events, on the account of the position's last payment.
- **Why:** The owner wants the dividends in the forecast, but only after turning it on.
- **Effect:** Off changes nothing; the money reference test is unchanged. On, the forecast and the projected balance grow by the expected dividends. The switch is in the backup.

### Owner feedback: Position details per period, plan purchases at forecast price

- **Details per period:** A position's details show value, quantity, and lots as of the selected period's last day. Past periods leave out later lots; future periods add each expected savings plan purchase as "Savings plan (forecast)", which cannot be edited.
- **Forecast price:** With the return scenario, each future plan execution of an ETF buys at the price expected on its day, so later executions buy fewer shares. Without the scenario nothing changes.
- **Why:** The details showed today's lots and value in every period, and plan shares were bought at today's price even when the forecast price had grown.

### Owner feedback: Step goal with its own challenge

- **What:** A daily step goal in setup and under Settings, Health (0 = off). With Apple Health on, it becomes a daily challenge worth 20 coins with streak and freezes. It checks itself off when Apple Health reports the goal and cannot be checked by hand or put into a time slot. At 20:00 a note says the steps read last and how many are left.
- **Why:** Requested by the owner; this settles the open proposal of automatic challenges from Health values for steps.
- **Effect:** The app reads the steps when it comes to the front and books every reached day since the challenge began, so a day is booked late if the app was not opened. The goal is in the full backup.

### Owner feedback: Booking and steps in the background

- **Bank notices:** The Shortcuts action no longer opens Lifify. It books in the background, updates budget alerts and widget amounts before it ends, and answers like "12,50 € gebucht: REWE". The booking rules are unchanged.
- **Steps:** Lifify watches the step count through Apple Health's background delivery, about once an hour. Each update books reached step-challenge days, refreshes the widget's steps, and reschedules the evening note. New entitlement: HealthKit background delivery, already in the owner's profile.
- **README:** The Shortcuts guide now says which triggers iOS offers (Wallet, message, email) instead of a push trigger that does not exist.

### Owner decision: The unused transfer question is gone

- **What:** The import question "Is this a transfer?" is removed: `ImportTransferChoice`, the review's transfer list, its section in the review sheet, the code that applied the answers, and the two builders `transferChoice` and `transferMatch`.
- **Why:** The import had not asked it for a long time; own-account transfers are linked automatically. The owner confirmed he only knows the duplicate-booking question.
- **Effect:** No visible change. The money reference was re-recorded; the diff contains only the removed count fields, the empty section header, and the hand-made answers of the removed path. All other amounts and bookings are identical. Nothing stored or in a backup changed.

### Owner feedback: Importing older months later

- **What:** An import from Settings books rows dated before the account's oldest booking directly. The opening balance of every touched account moves to the new first day and drops by exactly those bookings.
- **Why:** The owner imported a 90-day export in setup and then the full year. The 658 older rows ended up as review questions, and the opening stayed in August.
- **Effect:** Older months can be added at any time; every later balance and today's stand stay the same. Days inside the known range keep the duplicate review. Test: `ImportBackfillTests`.

### Owner feedback: Saveback is cashback

- **What:** Trade Republic Saveback is booked as cashback income on the depot, not as a purchase from the Trade Republic account. Its shares carry no purchase cost, like a portfolio gift, so their whole value shows green. The session still reads Saveback like a buy to size the shares and rewrites it before the cash is reconciled; existing bookings are rewritten at launch (`SavebackRepair`).
- **Why:** The 2 Nov Saveback of 15 € showed as "Kauf: MSCI World" and lowered the Trade Republic balance.
- **Effect:** Trade Republic cash is no longer charged for Saveback. Until the next Trade Republic refresh, an existing balance adjustment can leave its stand 15 € higher; a refresh reconciles it. Test: `SavebackRepairTests`.

### Owner feedback: Share list in the app style

- **What:** The rows of the share list (normal and deep analysis) use the card color of the chosen style; the selected share adds a light tint.
- **Why:** Each row set its own background only for the selection and left the others to the system color, so the list was black in dark mode.

### Owner feedback: Live balance pin at the moment of reading

- **What:** The Trade Republic balance adjustment (the stand read from the session) is dated at the moment of reading, not at midnight.
- **Why:** At midnight, every trade booked later that day was added to a stand that already contained it.
- **Effect:** Only bookings after the reading change the stand. The money reference changed only in the time of that adjustment (00:00 to the fixed test time); all amounts are identical. Test: `LiveBalancePinTests`.

### Owner feedback: Income and expense lists in the app style

- **What:** The total and the booking rows under Income and Expenses sit in a styled section with the card color of the chosen style.
- **Why:** They stood outside any section and showed the plain system color, black in dark mode.

### Owner feedback: Interest forecast on the depot's cash account

- **What:** A switch "Interest forecast on cash account" with a yearly rate (2.5 % unless changed) under Settings, Finance, Portfolio, off by default. When on, each future month end's projected balance of the trade checking account (else Trade Republic) earns a twelfth of the rate, paid on the next first; earlier payouts raise later balances, so it compounds.
- **Why:** Requested by the owner; booked interest existed, forecast interest did not.
- **Effect:** Off changes nothing. On, the forecast income, projected balance, and events contain "Interest (forecast)". Both settings are in the full backup. Test: `CashInterestTests`.

### Owner decision: One rules file, app lock dropped

- **What:** The lasting parts of the 0.6.0 work plan (working together, workflow, technical guardrails, confirmed rules, decisions, open work) joined the rules in both languages. The rules file is now CLAUDE.md (formerly RULES.md), so Claude Code reads it at every start; the finished plan is gone. The planned app lock with Screen Time (B13) is dropped.
- **Why:** Most of the 0.6.0 plan is done. The app lock needs Family Controls, which the owner's free personal developer team cannot get.
- **Effect:** No code change. CLAUDE.md is the one place for project rules.

### Owner decision: All documents in Documentation, one file per area

- **What:** The folder Changes Documentation is now Documentation, with English file names. FINANZEN.md is FINANCE.md, ERNAEHRUNG.md is HEALTH.md (now with training, steps, and Apple Health), and CHALLENGES.md and GENERAL.md are new. Each explains what its area can do and how it works, in both languages. FEATURES.md is gone; its content is split into these files. Only README.md and CLAUDE.md stay at the top.
- **Why:** One place for documentation, sorted by the app's areas.
- **Effect:** All links in README, CLAUDE.md, and the changelogs point to the new paths.

### Owner feedback: Reminders list for challenges

- **What:** New challenges are created as reminders in a list chosen under Settings, Calendar sync. Automatic picks a list named To-Do, else the system default. Existing reminders keep their list. The choice is in the full backup.
- **Why:** Challenges landed in the shopping list, the system default on the owner's devices.
- **Effect:** With a To-Do list present, nothing needs to be set. Test: `ReminderListChoiceTests`.

### Owner feedback: Finance polish

- **Income forecasts:** Expected dividends and forecast interest of the selected period are entries among the income forecasts. The folded twelve-month dividend block is gone.
- **Forms:** All 38 forms use the shared `AppForm`, so their rows take the style's card color instead of the system gray.
- **Fixed costs:** The savings plan card and the costs form one rounded card; the period line is its header.
- **Variable costs:** An icon can be chosen and shows in the list.
- **Plan names:** Savings plans that only carried an ISIN get the fund's name from Yahoo Finance; a later Trade Republic sync no longer overwrites a real name with the ISIN.

### Owner feedback: Depot details and challenge fixes

- **Depot lots:** Each purchase lot in a holding's details shows its gain or loss at today's price, green or red. Gifts and cashback count from a cost of zero; sales show none. Logic: `HoldingLotGain` in LififyFinance. Test: `LotGainTests`.
- **Deep analysis:** A spinner shows while the analysis is computed, and a capsule while fund compositions load, so the screen no longer looks frozen.
- **Challenge from a calendar series:** After adopting, the full challenge form opens, so coins and the other fields can be set.
- **Freezes at streak 0:** A missed period at streak 0 without any progress spends no freeze. A started period still uses one. Why: the owner saw freezes vanish without a streak to protect. Tests: `aZeroStreakSpendsNoFreeze`, nutrition scenario updated.
- **Pinning:** Pins of deleted challenges filled the limit, so sport and automatic challenges could not be pinned. Stale pins are now pruned before pinning (`ChallengePinStore.prune`). Test: `ChallengePinPruneTests`.
- **Dismissing suggestions:** Challenge suggestions get "Dismiss", like fixed-cost suggestions. Storage: new link kind `recommendationRejection` in the existing link table, no schema change; it is part of the challenge backup scope, and old backups simply have none. Test: `RecommendationRejectionTests`.

### Owner feedback: Training plans and weekly rotation

- **Copy:** A plan's context menu has "Duplicate". The copy gets new IDs for plan, exercises, and sets, so calendar links and history stay with the original; the editor opens on the copy. Test: `aCopySharesNoIDsButKeepsTheContent`.
- **Order:** Plans are sorted by name (number-aware) instead of by last change. Only the shown order changes; the stored file is unchanged. Test: `plansSortByNameNumberAware`.
- **Tiles:** A tile shows every exercise icon that fits its width and a "+n" badge for the rest, instead of always three (`OverlapStrip`). Test: `theIconStripShowsAllWhenThereIsRoomAndABadgeOtherwise`.
- **Home and widget:** With several plans on the same recurring events, each plan is due once per week. Each event now shows one plan, finished plans on their day first, then the open ones, instead of every plan at every event. A single day still sees its whole week. The widget's next training follows the same rule. Test: `threePlansOnThreeWeeklyEventsShowEachPlanOnce`.

### Owner feedback: Steps by hour

- **Day view:** The step chart has a third range, "Day", with one bar per hour and the day's total. Arrows and swipes page through earlier days. Why: the owner wanted to see when in the day the steps came. Effect: Apple Health is asked for hourly sums of the shown day only; nothing is stored. Tests: `theDayViewFillsAllHoursAndStaysSilentUntilAllowed` (24 hours, the 23-hour clock-change day, silent until allowed).

### Owner feedback: Fixed cost from a booking, refund links, safe re-imports

- **Fixed cost from a booking:** An expense's detail offers "Add as fixed cost". The sheet lists the payments to the same payee (same recipient IBAN, else same payee name) on the same account, amounts may differ; the chosen ones are linked and the fixed cost gets name, icon, amount, day, and rhythm from them. Why: the owner wanted to build fixed costs from real bookings with changing prices. Storage: new link kind `fixedCostPayee` (fixed cost → payee) in the existing link table, part of the finance backup; no schema change, old backups have none. Effect: later imports assign new bookings of that payee automatically, only while they have no fixed cost. Deleting the fixed cost forgets the rule. Test: `aFixedCostFromABookingTakesTheSamePayeeAndAssignsNewImports`.
- **Booking icons:** Booking rows in the lists and on Home show the icon picked for their fixed cost or variable cost instead of the category icon (`BookingSymbol`).
- **Link an income as refund:** An income's detail offers "Link as refund" with a list of expenses of the past year, same payee first; the link can be removed on the refund. Test: `anIncomeLinksToAnExpenseAndBookingsShowTheFixedCostIcon`.
- **Re-imports keep user changes:** A repeated Trade Republic statement used to delete and rebuild its bookings with new IDs, which dropped refund links, assignments, splits, and icons. `ImportCarryOver` now captures them by import fingerprint and moves them to the rebuilt bookings; splits of bookings that vanished are removed. Rebuilt bookings are not touched by the payee rules. Test: `aRepeatedStatementKeepsRefundLinksAssignmentsAndSplits`. Side effect: a title the person renamed on such a booking still comes back from the statement.

### Owner feedback: Loading, start, widgets, and chip contrast

- **Loading animation:** One shared `LififyLoader` (a turning arc in the style color around a pulsing dot, still under Reduce Motion) replaces the system spinners on Home, the ledger lists, the deep analysis, and the resume overlay. The card around the Home loader is gone. Small spinners inside buttons stay.
- **Start:** While the app checks its data, a start screen shows the name "Lifify" in the style color with the loader, instead of a lone spinner.
- **Widgets:** A soft gradient of the chosen style as background, headers with a colored symbol, larger figures, and less empty room: the portfolio widget adds the day's budget ring in the medium size, the workout widget shows today's steps, Today and Overview show coins and streak. No new data; everything comes from the existing snapshot.
- **Selected chips:** The chosen account chip used a full accent fill with white or black text, which the owner found hard to read in Violet. It now shows the style color as text on a light tint with an outline, the same pattern as the Health filter.

### Owner feedback: Plan tiles, forecast gains, smooth loader

- **Plan tiles:** Two tiles side by side grew very tall. Cause: a spacer inside the tile fed the measured height back into the equal-height pair, which grew it on every layout pass. The spacer is gone. Icons now sit side by side without overlap, and the tile shows when the plan was last trained instead of empty room.
- **Forecast gains:** In a holding's details on a future day, each forecast savings plan purchase now shows its gain at that day's forecast price, like the real purchases. With the return scenario this is the expected growth; without it the price is fixed, so it shows ±0. Test: `aForecastPurchaseGainsOnlyWhenThePriceMoves`.
- **Loader:** The loading ring stuttered because SwiftUI drew each frame on the main thread, which is busy exactly while loading. The ring and dot now run as Core Animation on the render server, like the system spinner, and stay smooth.

### Owner feedback: Loader with three rings

- **Jumping loader:** The ring jumped back to its start again and again, because every SwiftUI update and layout pass restarted its rotation. A running rotation is now never restarted; only a missing one is added (after leaving and re-entering the window).
- **New look:** Following an example the owner chose: three concentric rings, each showing its top quarter in the style color, turning counterclockwise at 0.85, 0.95, and 1.05 seconds per turn. It still runs as Core Animation on the render server and stands still under Reduce Motion.

### Owner feedback: Refund suggestions and the full fixed-cost form

- **Refund link:** The expense list is split into two boxes, "Suggestions" (same payee name, or paid to the IBAN the income came from) and "All expenses", so it is clear why an expense stands on top. Matching by IBAN is new. Test: `anIncomeLinksToAnExpenseAndBookingsShowTheFixedCostIcon` (name and IBAN cases).
- **Fixed cost from a booking:** The sheet now shows every field of the normal fixed-cost form on top (name, amount, icon, account, rhythm, first due date, due rule, day, active), prefilled from the payments; the related payments sit at the bottom. The fields and the saving live once in `FixedCostDraft` (LififyFinance) and `FixedCostFields`, used by both forms, so the normal form behaves as before. Test: `aFixedCostFromABookingTakesTheSamePayeeAndAssignsNewImports` checks the prefilled values.

### Owner feedback: Assignment rules for variable costs and a check after import and notices

- **Rules:** A variable cost can list IBANs and payee names in its form ("Assign automatically"). New expenses from a bank import or a bank notice are assigned when the recipient IBAN fits or the payee name contains a rule, on the cost's accounts only. Fixed-cost payee rules come first; bookings that already have an assignment are never changed. Storage: new link kind `variableBudgetPayees` in the existing link table, part of the finance backup; no schema change, old backups have none. Deleting the variable cost removes its rules.
- **Import check:** After a bank import, a sheet lists the automatically assigned bookings with a picker per booking (none, a fixed cost, or a variable cost). The import result carries `autoAssignedIDs`.
- **Notice check:** Every booking from a notice waits in a list; when the app opens next, a sheet shows them with their assignment and the same picker. "Done" clears the list, "Later" keeps it. Storage: link kind `assignmentInbox`, deliberately not backed up, because it is a to-do list, not data.
- Tests: `BookingRuleTests` (IBAN and name rules, account limits, fixed cost first, no overwrite, notice waits in the list, import reports its assignments, backup coverage).

### Owner feedback: Rules from earlier bookings

- **Pick from bookings:** The variable cost form can take rules from earlier expenses. A searchable list shows the newest expenses with the rule each would give: the recipient IBAN when the notes carry one, otherwise the payee name without an appended place. Picked bookings add their rules, and on saving they are assigned to the variable cost if they are still free; bookings with another assignment stay as they are. No new storage. Test: `aPickedBookingBecomesARuleAndIsAssignedWhenFree`.

### Owner feedback: Rules cover the past, payees instead of bookings, add bookings by hand

- **Retroactive:** Saving a variable cost now assigns every earlier expense without an assignment that fits one of its rules, not only the bookings picked (`BudgetPayeeRules.applyToExisting`). Bookings with another assignment stay as they are.
- **Payees:** "Pick from bookings" lists each payee once (IBAN or name) with count, total, and last payment instead of every single booking (`BudgetPayeeRules.payeeGroups`).
- **Add by hand:** The variable cost's detail has a plus at the top right that lists all expenses to add single ones; a picked booking moves here even from another assignment, which the row shows.
- No new storage. Test: `payeesAreGroupedAndARuleCoversThePast`.

### Owner feedback: The same rules for budget pools

- **Pool rules:** Budget pools get the same "Assign automatically" section as variable costs (IBAN or name, typed or picked from payees). Saving applies the rules to earlier expenses that are in no pool yet; bank imports and notices apply them to new ones. A pool assignment is a split over the whole amount, as when linking by hand. Pools stay a separate layer beside fixed and variable costs. Storage: new link kind `budgetPoolPayees`, part of the finance backup; no schema change. Deleting a pool removes its rules.
- **Shared code:** The rule section and the payee picker moved into `PayeeRulesSection`, used by both forms; the rule storage takes an owner (`BudgetPayeeRules.Owner`).
- **Detail:** The pool detail's "Assign transaction" moved to a plus at the top right, like variable costs. The assignment check shows the pool of a booking.
- Test: `poolsTakeNewAndEarlierBookingsByRule`.

### Owner feedback: Picker fix, pools in the check, swipes, automatic challenges, finance settings

- **Pick from bookings closed the form:** The payee picker's sheet hung on a row inside the form; opening it dismissed the whole variable cost or pool form (no crash report). The sheet is presented from the form again (`payeeRulePicker`).
- **Pools in the check:** The assignment check after import and notices has a pool picker per booking besides fixed and variable cost (`PoolPayeeRules.setPool`).
- **Swipes in details:** In a pool's and a variable cost's details, swiping left unlinks a booking (the booking stays), swiping right opens the booking's own form.
- **Automatic challenges:** Steps and nutrition challenges can no longer be deleted by hand; the delete entry points to their switch in the settings, and deleting a group with its challenges keeps them (`ChallengeCheckoff.canDelete`). Test: `onlyManualChallengesCanBeDeleted`.
- **Finance settings:** New order: accounts, bank import, Trade Republic, shortcuts and notices, portfolio, budget alerts and review notice, finance lock. The separate accounts screen is gone; the accounts are a section with tap to edit, swipe to delete, and "Add account" (`AccountsSection`).

### Owner feedback: Variable costs as splits, one rule per cost, account-free rules, period review

- **Booking form:** "Assignment" is now "Direct assignment" with fixed cost and shopping item only. A variable cost appears in the split section, with the full amount when it is the only one; splitting it into two changes it everywhere, because one cost with the whole amount is stored on the booking and several as splits (`VariableShares`). A single variable cost follows a changed amount. Assigning a variable cost elsewhere (review, detail, forecast) removes earlier variable splits, so nothing counts twice. No storage change: the existing field and splits are used as before.
- **One cost per rule:** A name or IBAN rule belongs to one variable cost; saving it in another moves it (`BudgetPayeeRules.set`). Pools may still share rules.
- **Account-free:** Rules match bookings on any account. When a variable cost limited to some accounts takes a booking from another account, that account is added to its accounts (`VariableBudgetAccounts.include`).
- **Period review:** "Monatsrückblick" is renamed "Zeitraumsrückblick" (screen, notice switch) and moved below Debts in More.
- Tests: `aRuleBelongsToOneVariableCostButPoolsMayShare`, `oneCostTakesTheWholeAmountDirectlyAndSeveralAreSplits`, `rulesMatchByIBANOrNameOnAnyAccount`; the navigation scenario checks the new order.

### Owner feedback: Notice bookings filled in by the import, PayPal payees, training calendar, no loader in training

- **Notice and import:** A bank import no longer books a second time what a notice already booked. A row on the same account, same amount, same day, and with the same name or IBAN fills in the notice booking in place (title, notes, date, fingerprint), so its ID and all assignments, splits, pools, and refund links stay. Storage: new link kind `noticeBooking` marks notice bookings until their import, part of the finance backup; no schema change. Bookings from notices before this change carry no mark and still go through the existing duplicate check. Test: `anImportFillsInTheNoticeBookingAndKeepsItsAssignments`.
- **PayPal:** Bookings with PayPal as counterparty are named after the real payee from the reference ("Netflix.com (PayPal)"), on import and once at launch for older ones; titles changed by hand stay. Rules, payee groups, and fixed costs use the payee instead of PayPal's shared IBAN. Test: `payPalBookingsTakeTheRealPayee`.
- **Training calendar:** A finished training that updated or created no event (no slot that day) now gets its own event at the real time, linked to the plan, in the calendar of earlier training events. Test: `aTrainingWithoutAnySlotGetsItsOwnEventInTheTrainingCalendar`.
- **Loading screen:** Returning to the app never shows the loading overlay while a training is open; elsewhere it appears only after half a second of catching up (`WorkoutRunState`).

### Owner feedback: New savings plan positions and the exercise picture on the Lock Screen

- **New savings plans:** A plan for an ETF or share not held yet used to count only as money without a position, so the depot forecast did not show it. Each active plan now gets an empty position (no shares) at launch, priced by the usual Yahoo Finance refresh; today's depot hides it, future periods show it from the first planned execution. Storage: an ordinary position with zero shares, no new field. A Trade Republic import that drops the position recreates it at the next launch. Test: `aNewPlanGetsAnEmptyPositionThatTheForecastFills`.
- **Live Activity picture:** The Lock Screen activity shows the current exercise's picture on the right. The app writes a small picture (first frame, 120 px, white removed) into the App Group folder, which the widget extension reads; the activity state carries the exercise code (`WorkoutActivityImages`, `ExerciseActivityImage`). Test: `theStateNamesTheOpenExerciseAndItsPictureFile`.

### Owner feedback: Training off its day copies the linked series

- **Copy of the series:** The event for a training on a day without its slot is now a copy of the plan's linked recurring event (title, calendar, color, symbol, and challenge) at the real training time, instead of a plain event; the linked challenge is checked as on its normal day. Without any linked event it stays a plain event named after the plan.
- **Backfill:** Once after this update, trainings of the last seven days that ended without an event get theirs (`WorkoutCalendarSync.backfillMissingEvents`, marked done in a UserDefaults flag that needs no backup, since a repeat only checks again).
- Test: `aTrainingOffItsDayCopiesTheLinkedSeriesAndChecksItsChallenge`.

### Owner feedback: PayPal account from export and e-mails

- **PayPal account:** PayPal now has its own account "PayPal", created on first use. The PayPal activity export (CSV) is recognized by its columns under bank import and books completed euro payments and refunds there, without asking for a destination or balance; top-ups and payouts are skipped because the bank account has them. Why: the owner chose a separate PayPal account over only adding payee details.
- **E-mails:** The Shortcuts action "Record bank notice" has the account "PayPal". An automation on PayPal's payment e-mails books each payment on the PayPal account ("Sie haben eine Zahlung über 10,99 € EUR an Netflix.com gesendet", also received payments and English mails); the export later fills it in through the notice merge. `lifify://notice?account=paypal` works the same.
- **Debits become transfers:** A checking-account debit to PayPal becomes a transfer to the PayPal account once a PayPal payment of the same amount from up to three days earlier exists. The debit's fixed cost, variable cost, splits, pool, and refund links move to the payment when the payment has none. Debits without a payment stay expenses, so existing data changes only where the export or an e-mail supplies the real payment. Storage: new link kind `payPalPairing` (debit → payment), part of the finance backup; no schema change.
- **Privacy:** README names PayPal as a data source that only comes in through files and e-mails; Lifify makes no PayPal requests.
- Side effect: incoming money on PayPal from other people and payouts to the bank are not paired yet; a payout stays an income on the checking account.
- Tests: `aPayPalExportBooksPaymentsOnlyAndPairsTheBankDebit`, `aPayPalMailBooksOnThePayPalAccount`.

### Owner feedback: Training copy keeps the series name and place

- **Title and place:** The copied event is now titled "Series: Plan" (such as "GYM: Unterkörper") and takes over the series' place (location and map entry) along with its calendar. Why: the first copy was named after the plan only and had no place.
- **Finding the series:** The series is the linked event nearest to the training, past or coming. Before, only past events counted, and those are often removed by the cleanup of missed training days, so the series was not found and a plain event was made. Events Lifify made itself never count as the series. The challenge path now makes the same copy.
- **Repair:** Once after the update, plain events made by the first version (named after the plan, without a challenge) in the last seven days are replaced by the series copy, also in the iOS calendar (`WorkoutCalendarSync.replacePlainCopies`).
- Tests: `aComingSeriesCountsAndAPlainCopyIsReplacedOnce`, updated `aTrainingOffItsDayCopiesTheLinkedSeriesAndChecksItsChallenge`.

### Owner feedback: Add a past workout

- **Add past workout:** A plan's detail can add a training afterwards: start, length (default: median of the plan's last five sessions, else 60 minutes), and "Use the usual values", on by default, which takes the plan's current weights and repetitions (they follow the last trainings); turned off, each set is entered by hand, and sets with zero repetitions do not count. Saving runs the same path as a finished session: the day's calendar event moves to the real time or a series copy is made, the linked challenge is checked for that day so the streak is recomputed, and the workout goes to Apple Health when enabled (`WorkoutBackfill`, `WorkoutBackfillView`). No storage change: it is an ordinary session. Test: `aWorkoutAddedAfterwardsMovesItsEventAndChecksThatDay`.
- **Install job (outside the repository):** The nightly install failed from 2 to 8 December because the iPhone was only "available", not "connected", when the job checked; a wireless iPhone connects only when something asks for it. The script now wakes the connection with `devicectl device info details` and retries six times, runs hourly instead of once at 21:00, and sends a reminder only from day 6 and at most once a day.

### Owner feedback: Levels, ranks, and milestones

- **XP from effort:** Check-offs earn XP from the planned minutes (10–120) or the category, times the streak bonus read from the paid coins (up to 3×); steps and calorie days 15, abstinence days 10, abstinence bonus steps of every run 10–2,000. Counted from all past check-offs, so nothing has to be entered and nothing is stored for it (`ExperienceRules`).
- **Levels and ranks:** Level n needs 20 × (n − 1)^1.6 XP (level 2 after 20). Ranks at levels 1, 5, 10, 25, 50, 100, 200 (Neuling to Legende). New levels pay 5 coins per level, a new rank 100–5,000 extra; levels already reached on the first start pay nothing (`LevelRules`, `ExperienceRank`, `LevelRewards`).
- **Milestones:** Ladders of steps for depot value (depot only), trainings, checked challenges, and the longest running streak, seeded once with defaults and editable. Steps pay XP 100–5,000 and a fifth as coins once and stay reached; steps reached before the first check count for XP only. Abstinence challenges show their running bonus steps there (`MilestoneStore`, `MilestoneRules`, `ProgressionService`).
- **Challenges tab:** A level card on top (rank, level, XP to the next level and rank) and a switch "Challenges | Milestones".
- **Storage:** New link kinds `milestoneLadders`, `milestoneReached`, and `levelRewarded`, all in the challenge backup; no schema change; old backups have none and start like a first launch.
- Tests: `ProgressionTests` (curve and ranks, XP rules, abstinence runs, milestone payout and keeping, level coins).

### Owner feedback: Create menu, milestone detail, freeze tiles, level on Home

- **Suggestions in the form:** Reminder suggestions left the Challenges page; they are a folded card at the top of a new challenge's form, where "Accept" fills title, description, start, and repeat, and "Dismiss" hides one.
- **Plus menu:** Challenge, Sport challenge, Milestone (abstinence or a ladder), Group, in this order; the add button at the bottom of the milestones is gone. Milestone ladders open a detail with each step, its XP and coins, and the day reached, with edit and delete. Abstinence challenges stay where they were and open their timer from the milestones too.
- **Shop:** Streak freezes are tiles in the same two-column grid as the rewards (`ShopTileGrid`), with an icy blue head, snowflake, and dashed outline, so they read as something different from rewards.
- **Depot:** "Savings plans" has a symbol like "Shares" (`PortfolioLinkLabel`).
- **Deep analysis:** VanEck Quantum Computing (IE0007Y8Y157) is found by its ISIN, since Trade Republic names it without the provider. Test: extended `DepotLookThroughTests`. WisdomTree Physical AI, Humanoids and Drones (IE000LCKJ888) is not added: WisdomTree's site blocks automated downloads, so the app cannot load its holdings.
- **Stale abstinence notices:** Planned step notices of deleted or restarted abstinence challenges stayed in iOS and arrived with coins never paid ("a whole month smoke-free"). Planning now first removes every abstinence notice that no running challenge needs (`AbstinenceNoticePlan`). Test: `plannedAbstinenceNoticesBelongOnlyToRunningChallenges`.
- **Level on Home:** The greeting shows the level with its rank symbol in the style color, without a bar. Each rank has its own symbol. Test: `everyRankHasItsOwnSymbol`.

### Owner feedback: Achievements area, built-in and own milestones, one bonus per difficulty, manual bookings and imports

- **Name:** The tab and the settings area for challenges, milestones, shop, and coins are now called "Achievements" ("Erfolge").
- **Suggestions:** "Accept" and "Dismiss" stay on one line below the suggestion's title.
- **Plus menu:** Challenge (Sport challenge, Other challenge), Milestone (Abstinence, Other milestone), Group.
- **Built-in milestones:** Checked challenges, longest streak, trainings, depot value (with a depot), and total steps (with Apple Health) exist on their own once their data exists; they can be edited and hidden, not deleted. Total steps come from one Apple Health sum since 2000, cached in `lifify.appleHealthTotalSteps` (a cache, not backed up).
- **Own milestones:** Abstinence as before, and "Other milestone" with name, unit, steps, and a value changed by hand in its detail; steps then fill themselves.
- **Difficulty everywhere:** Every milestone has easy, medium, or hard. One multiplier per difficulty (×1, ×1.5, ×2, editable under Settings › Achievements › Milestone bonus) scales XP and coins of every step, abstinence included. The per-step abstinence bonus table in the settings is gone; abstinence steps now pay a fixed base (3 to 700 coins) times the multiplier, so a month at medium still pays 300 coins. The milestone form now has the same parts as the abstinence form (name, difficulty, steps).
- **Manual bookings:** A bank import fills in a booking entered by hand like a notice booking (same account, amount, day, and name or IBAN): its title and own notes stay, the bank's notes, IBAN, date, and fingerprint come in, and every assignment stays (`NoticeBookings.isManual`). Generated bookings such as opening balances are left out.
- **Storage:** Milestone ladders gain optional fields (hidden, difficulty, name, unit, own value); ladders stored before read as medium and visible. New settings keys `lifify.milestoneMultiplier.easy/medium/hard`, backed up when set; without them the standard applies. The old abstinence multiplier key stays readable but is no longer used.
- Tests: `builtInsAppearWhenTheirDataExistsAndStayHidden`, `anOwnMilestoneFillsFromItsValueAndDifficultyScalesRewards`, `anImportFillsInABookingEnteredByHandAndKeepsItsTitle`, updated abstinence XP and menu scenarios.

### Owner feedback: Rebuilt statements keep transfers, abstinence form like milestones

- **Trade Republic rebuild:** A repeated statement already carried assignments, splits, pools, refund links, and icons to the rebuilt bookings. A booking that had become a transfer (such as a PayPal debit paired with a PayPal payment) came back as an expense and would have counted twice; it now stays a transfer with its accounts (`ImportCarryOver.Kept` keeps kind, accounts, and amount). No storage change. Test: `aRebuiltStatementKeepsADebitThatBecameATransfer`.
- **Abstinence form:** Like every other milestone's form: name, symbol, start, and coins per day on top, then the difficulty with the same note on the milestone bonus, then the steps from 1 hour to 1 year with their XP and coins at the chosen difficulty.

### Owner feedback: Milestone areas, even steps, steps by month and year, modest rewards

- **Areas:** Milestones sit in folding boxes General, Finance, and Health (`MilestoneArea`); abstinence sits under Health.
- **Even steps:** The depot climbs by 10,000 € and total steps by 5 million without an end (`MilestoneLadder.stepSize`); stored ladders move to this once. New built-ins "Steps in a month" (150,000–500,000) and "Steps in a year" (1–5 million) use the best calendar month and year from Apple Health's monthly sums, cached in `lifify.appleHealthBestMonthSteps` and `…BestYearSteps` (caches, not backed up).
- **Rewards lowered:** The owner reached level 15 mostly from step milestones. Fixed steps now pay 50–1,500 XP, even steps 150 XP, times the difficulty; built-in ladders pay a twentieth as coins. Abstinence pays XP and coins evenly (3–700 each, times the difficulty). Because XP are counted, not stored, the level follows at once and may drop; levels already paid are not paid again.
- **Weighting:** An own milestone can lean to more XP, balanced, or more coins (`MilestoneFocus`).
- **Switch and level:** Achievements uses the same capsule switch with symbols as Health (`CapsuleSwitch`, shared), at the top, with the level card below. Home shows "Lvl".
- **Storage:** Ladders gain optional `stepSize` and `focusRaw`; older ones read without them. No schema change.
- Tests: updated `ProgressionTests`, new `stepsGroupByMonthAndYearAndKindsSitInAreas`.

### Owner feedback: Depot ladder in two parts, weekly bonus, achievement notices, price rise warning

- **Depot ladder:** The depot milestone climbs by 10,000 € up to 100,000 €, then by 50,000 € up to 1 million (fixed steps instead of an endless step size). A stored depot ladder with a step size moves to this once in `MilestoneStore.ensureBuiltIns`; reached steps stay. Test: `anEndlessDepotLadderMovesToTheTwoPartLadder`.
- **Weekly bonus:** Each week a tenth of the challenges, rounded half up and at least one, earns double XP. The pick is stored per week in the new link kind `weeklyBonus` (challenge backup), so past weeks keep their XP. A card under the level card shows the picks. Test: `aTenthOfTheChallengesEarnsDoubleXPEachWeek`.
- **Notices:** New levels, ranks, and milestone steps send a notification that opens Achievements (`ProgressionNotices`). The first count sends none. Test: `aRankLevelAnnouncesTheRank`.
- **Price rise warning:** A fixed-cost booking above the planned amount sends one notification per new price (`FixedCostPriceWatch`, link kind `priceIncreaseNotice` in the finance backup). Runs after bank imports and notices. Test: `aPricierFixedCostChargeWarnsOncePerNewPrice`.
- **Siri:** The level and depot shortcuts from the suggestion list were not wanted and are not part of the app.
- **Storage:** Two new link kinds, both optional when reading. No schema change, no migration.

### Owner feedback: One widget in three sizes

- **What:** The six Home Screen widgets (daily budget, Today, coins, depot, next workout, overview) are one widget "Lifify" in small, medium, and large. Small shows level, coins, and the budget ring; medium adds the level bar and three of today's challenges; large adds the next workout, steps, six challenges, and the depot. Lock Screen widgets and the Live Activity stay.
- **Why:** The owner wanted one widget per size with the most important content that fits, not one widget per topic.
- **Effect:** The widget keeps the kind of the former overview widget, so a placed large overview stays. Other placed widgets disappear and are added again from the gallery.
- **Storage:** `WidgetSnapshot` gains an optional `level` (level, rank title and symbol, progress). Snapshots without it still read. No database change. Test: `theSnapshotCarriesTheLevelAndOldSnapshotsStillRead`.

### Owner feedback: Weekly automatic backup into a chosen folder

- **What:** Data › Automatic backup picks a folder (for example in iCloud Drive). When the app opens and the last automatic backup is at least seven days old, Lifify writes a full backup `Lifify-Auto-YYYY-MM-DD.json` there (`AutoBackup`), and right away after choosing the folder. The four newest automatic files stay; other files in the folder are never touched. "Back up now" and "Turn off" are on the same screen; the Data screen shows the last run or the last error.
- **Why:** Protection against data loss without remembering to export. A free developer team has no iCloud entitlement, so the app keeps a bookmark of a folder from the Files picker; iOS uploads the file like any file in iCloud Drive.
- **Shared code:** `BackupService.exportAll(context:scope:workoutSnapshot:)` reads all models for the manual export and the automatic one; the manual export uses it now instead of its own fetch list.
- **Storage:** New UserDefaults keys `lifify.autoBackup.folder`, `.lastRun`, `.lastError`. They are device state (a bookmark only works on this device) and are deliberately not in a backup; without them the feature is off, as before. No database or backup format change. Tests: `AutoBackupTests` (due after a week, pruning only own files, a run writes a readable full backup).

### Owner feedback: Rebalancing against a target split

- **What:** Depot › Rebalancing sets a target share per position (per ISIN). Lifify shows today's share, the target, and from a gap of five percentage points the amount to buy or sell to even it out. The depot link shows how many positions are off.
- **Why:** The owner wanted to fix a target allocation and see deviations.
- **Effect:** Pure hint; nothing is booked or traded. Values are today's, without fees, taxes, or future savings plans. The logic sits in `LififyFinance` (`Rebalancing`, `RebalanceRow`).
- **Storage:** New link kind `rebalanceTarget` (basis points by ISIN) in the finance backup, optional when reading. No schema change, no migration. Tests: `RebalancingTests` (gaps, tolerance, equal ISINs added up, backup round trip).

### Owner feedback: Weekly bonus in the level card, milestone window, nested workout history

- **Weekly bonus:** The double-XP picks sit at the bottom of the level card instead of their own card (`WeeklyBonusList`).
- **Milestone tiles:** A tile shows the last reached step first, then the next five; ladders with six steps or fewer show all, and near the end the last six (`MilestoneWindow`). Before, the depot showed its last six steps. Test: `aTileShowsTheLastReachedStepAndTheNextFive`.
- **Workout history:** The folded history is one card; each session is a tile inside it.
- No storage change.

### Owner feedback: Gem ranks, challenge difficulty, XP from coins, new milestones, history view

- **Ranks:** Bronze 1, Silver 5, Gold 10, Platinum 25, Emerald 50, Sapphire 75, Ruby 100, Diamond 125–199, Legend 200, each with tiers IV to I (`ExperienceRank.tier`, `label`) and its own color. Why: the owner wanted ranks like in games.
- **Difficulty and XP:** challenges get a difficulty (very easy to very hard) that suggests 5/10/25/50/100 coins. XP = base coins × factor (0.4–0.9), so coins stay above XP; each further check-off of a recurring challenge pays 2 % less XP, at least 30 % (`ExperienceRules`). This replaces XP from minutes and category. XP are counted from all check-offs, so the level is recalculated; level coins already paid stay. Tiles show the next check-off's XP; the weekly bonus shows its concrete XP.
- **Milestones:** emergency fund (today's balance of chosen accounts, all checking accounts by default; 1,000–25,000 €), a check-off ladder per recurring challenge (switch in the form, on by default; 10–500), and refreshing ladders: steps in a month and a year count the running period, start again each period, and pay a fifth. Before, they counted the best period ever, which marked steps the owner had not walked this month; those old marks are removed once (`stepsRefresh.v1`), coins already paid stay. Own milestones can refresh monthly.
- **Challenges tab:** the Active/Completed and All/Groups/Single filters are gone; all challenges and groups show together. A clock button at the top opens the history, whose tiles look like challenge cards.
- **Storage:** new link kind `challengeDifficulty` (challenge backup); `MilestoneLadder` gains optional `refreshes`, `challengeID`, `accountIDs`, `ownValuePeriod`; reached keys of refreshing ladders carry their period. New UserDefaults caches `lifify.appleHealthMonthSteps`, `…YearSteps`, `…PeriodStepsDate` (caches, not backed up). No schema change. Tests: `xpFollowCoinsAndDifficultyAndFallForRepeats`, `refreshingStepsStartAgainEachMonthAndPayAFifth`, `anEmergencyFundCountsChosenAccountsAndAChallengeLadderCountsItsChecks`, updated rank tests.

### Owner feedback: Calendar, Home, late coins, wallet reset, profile

- **Past days:** the calendar and Home show only challenges that were done on a past day (`ChallengeService.agenda`). Why: a missed GYM day stayed listed as if open. Today and later days are unchanged.
- **Day cards:** challenge rows share one view (`AgendaChallengeRow`) with fixed columns for icon, coins, and streak, and no check circle. Events use the same icon width and spacing. Effect: Home and calendar line up the same way; checking off still works by tapping a row in the calendar.
- **Home activity:** steps and trainings share one heading; the month view hides the training list.
- **Late coins:** check-offs book their coins with the check-off's date instead of now, so an entered training shows its coins on its own day. Coins booked before keep their date.
- **Developer mode:** "Clear wallet" deletes all coin bookings after a confirmation (`WalletReset`). Check-offs, purchases, levels, and milestones stay and are not paid again.
- **Profile:** the user settings are a profile with a large photo, the name, rank with tier and level, a statistics grid, and the groups Personal and Body (`UserSettingsView.swift`).
- **Storage:** no new fields or keys. Tests: `pastDaysOnlyShowDoneChallengesWhileTodayShowsAllDue`, `aLateCheckOffBooksItsCoinsOnItsOwnDay`, `clearingTheWalletRemovesBookingsButKeepsCheckOffs`.

### Owner feedback: Training on a free day, daily quests, faded done rows, rebalancing help, simpler form

- **Bug, training on a free day:** a training on a day its challenge was not planned for (Saturday for a GYM challenge on weekdays) was checked off and counted toward the week, but the day agenda only listed planned challenges, so it looked missing. `ChallengeService.agenda` now also lists challenges done that day. Streaks were not affected: weekly quotas count every check-off in the week.
- **Home:** each row names its repetition (`RecurrenceText`); daily challenges sit in a "Daily quests" tile below the others (day and week); done rows of today and later are faded; the step count sits on its heading line.
- **Rebalancing:** the 0 everywhere was the empty target fields, not a bug. Rows now show today's share and value, a note explains the screen, and "Use today's split as target" fills the fields, adding up to exactly 100 % (`Rebalancing.currentSplit`).
- **Challenges:** history moves from the toolbar to a link tile below the level bar (`LinkTileLabel`, shared with the depot links). Tiles show XP, coins, streak in that order, stacked or side by side by the height of the text. The form keeps only the essentials on top; the rest is under "More settings".
- **Storage:** no new fields or keys. Tests: `aCheckOffOnAnUnplannedDayStillShowsOnThatDay`, `recurrenceTextsNameTheDaysAndDailyChallengesBecomeQuests`, `todaysSplitAddsUpToExactlyOneHundredPercent`.

### Owner feedback: Folded daily tile, full history tiles, reward layout fix

- **Daily tile:** "Daily quests" is now "Daily" with a done count, folded by default (`DailyChallengeTile`).
- **History:** tiles show the same lines as challenge tiles: repetition, calendar link, and the XP, coins, and streak of that check-off. New `ExperienceRules.paidXP` gives the XP one past check-off paid, with the fall for repeats and the weekly double.
- **Bug, rewards cut off:** since the last change, XP, coins, and streak sat side by side whenever the text had fewer lines, and in half-width tiles they were squeezed and cut off. They now sit side by side only when the whole line fits at its natural width (`ViewThatFits`); otherwise they stack and keep their width while the text wraps. Tile schedules also name their repetition, such as "Weekly · Mon, Wed".
- **Storage:** none. Test: `aPastCheckOffShowsTheXPItPaidWithTheFallForRepeats`.

### Owner feedback: Walking badges, trainings always check, daily tile in the calendar

- **Walking badges:** 25 badges named after places and routes about as long as their steps (0.75 m per step, `StepBadges`): 8 in a month (Manhattan 30,000 to Scotland 500,000), 8 in a year (Grand Canyon 500,000 to Route 66 5 million), 9 in total (USA coast to coast 5 million to the Moon 512 million). The three step ladders now use exactly these steps; total steps no longer climb in endless 5-million steps. Why: the owner wanted badges instead of bare numbers and chose them from a list.
- **Badges stay:** a badge is stored with its first day (`StepBadgeStore`) and stays when its month or year starts again. Health › Steps and the profile statistics show the highest one; a tap opens all badges by month, year, and total, earned ones with their day. Milestone tiles and their notices name the badge.
- **Trainings:** a finished training always checks its linked challenge, also on a day the challenge is not planned for and without an event (`WorkoutCalendarSync.apply`). Before, it only did so on a planned day or with a linked event. A check beyond the week's quota already paid full coins; that stays.
- **Calendar:** the folded "Daily" tile now also sits on every day card of the calendar.
- **Storage:** new link kind `stepBadges` in the challenge backup. Migration `stepBadges.v1` moves stored step ladders once to the badge steps; reached steps and their XP stay. Tests: `aBadgeStaysWhenTheMonthStartsAgain`, `oldStepLaddersMoveOnceToTheBadgeSteps`, `badgesClimbInOrderAndNameTheStepLadders`, `earnedWalkingBadgesSurviveAChallengeBackup`, `aTrainingOnAnUnplannedDayStillChecksItsChallenge`.

### Owner feedback: Depot badges, medals, lag after Finance, clearer settings texts

- **Lag after Finance:** `SavingsPlanFixedCosts.sync` rewrote every savings-plan fixed cost with the same values and saved each time Finance or the depot opened. The save woke the widget, budget-alert, and notification refresh two seconds later and redrew every open list, which felt like a freeze when switching tabs. It now writes only changed values and saves only when something changed. Test: `aSavingsPlanSyncWithoutChangesLeavesTheStoreClean` counts the saves.
- **Depot badges:** 15 steps from 10,000 € to 1 million, each something that costs about as much (used small car, new small car, a year around the world, compact car, a year's salary, motorhome, Porsche 911, sailing yacht, two-room flat, Lamborghini Huracán, light aircraft, family house, Ferrari, private island, millionaire). Why: the owner picked favourites and asked for sensible gaps instead of 28 even steps. The depot ladder now has exactly these steps.
- **Medals:** every badge is a round medal with its symbol, filled in the style color once earned. The profile shows the highest walking badge and the highest depot badge; each opens all badges.
- **Names only in detail:** milestone tiles show step values again, the ladder detail shows medal and name over the value. The six-step window on the tiles was never off; the long names wrapped into several lines and looked like more.
- **Order:** Health milestones read trainings, all steps, month, year.
- **Look:** the Health tab shows a runner, training a dumbbell. In the history a lone check-off of a day fills the row; one shared `PairedCards` view replaces four copies of the two-per-row layout. On Home the step and training headings start at the same edge.
- **Texts:** the birthday no longer advertises coins but says that age goes into the calorie target; Body explains how the target is made. Finance settings put short hints at their switches instead of long footers.
- **Storage:** migration `depotBadges.v1` moves a stored depot ladder once to the badge steps and keeps every step already reached, so XP and level stay. Depot badges need no new storage: they read the reached depot steps. Test: `theDepotLadderFollowsItsBadgesAndKeepsReachedSteps`, plus `healthLaddersReadTrainingsThenAllStepsThenMonthAndYear`.

### Owner feedback: Finance only while open, badge celebration

- **Finance only while open:** the Finance screen is now built only while its tab is selected. Before, it stayed alive behind the other tabs and redrew its queries over every booking on each save anywhere in the app. Effect: no background work from Finance; the open page and the filters stay, the figures load again briefly on return. Side effect: coming back to Finance shows the short loading state again.
- **Badge celebration:** a badge earned while the app is open now appears over the app as a large medal with its name and comparison; several come one after the other (`BadgeCelebration`). Only first-time walking badges and newly reached depot steps count, so a month ladder reaching a step again shows nothing. The system notice stays. Test: `newDepotAndWalkingBadgesQueueOneAfterTheOther`.
- **Storage:** none; the queue lives only in memory.

### Owner feedback: Trade Republic knock-outs, IPO allocation, depot value of the running period

- **Knock-outs are no longer stock trades:** a knock-out whose title is only direction and strike ("Short 116,4816 $", "Long 25.408,5729 Pt.") carries the logo ISIN of its underlying and was booked as a buy and sale of that stock. Anthropic showed a buy and sale on 19 Nov that were really a short knock-out. Now such titles count as derivatives like factor warrants and move cash only. Effect: the next Trade Republic sign-in rebuilds the bookings without the false Anthropic trades.
- **IPO allocation is the buy:** `IPO_SUBSCRIPTION_ALLOCATION` is now a trade at the IPO price with its share count, so the Anthropic share has its cost basis (76.66 €) and the sale on 4 Dec (104.38 €) its gain. Before, it was only a cash booking without a lot.
- **Knock-outs are valued:** Yahoo Finance has no prices for knock-outs, so they showed 0 €. The session's terms (direction, strike, ratio, underlying) are stored per ISIN and the product is valued at its inner value from the underlying's price (index symbols such as ^NDX for the Nasdaq 100). Side effect: the issuer's small premium is missing; factor certificates keep their stored price. Storage: new link kind `derivativeTerms`, a link table row, no schema change, part of the finance backup; test `knockOutTermsSurviveAFinanceBackup`.
- **Running period without future plan buys:** in the running period the depot, net worth, and share chart are valued today. Planned savings plan buys still ahead stay listed in a position's details as forecasts but no longer count. Future periods still count every forecast.
- **Docs:** the 0.6.0 overview names the feedback rounds; FINANCE, GENERAL, and README cover the new rules and the tab bar.
- **Tests:** `DerivativeAndIPOTests` (title detection, allocation, valuation math, portfolio parsing, valuation day) and the backup round trip; 456 tests pass.

### Owner feedback: Faster start

Measured on the simulator with a copy of the owner's data (Debug build, three cold starts each, 20 seconds from the first screen). Main thread blocked: 19.4 s before, 2.4 s after; longest freeze: 1.6 s before, 0.8 s after; prices refreshed after about 12 s instead of 19 s.

- **Price history out of UserDefaults:** the daily prices of all positions sat in one UserDefaults entry of 10 MB. Each Trade Republic sign-in rebuilds the positions with new IDs, so 497 histories were stored for 33 positions. iOS reads the whole settings file at launch and rewrites it with every setting. Now each position has its own file under `PriceHistory`, read only when needed; histories of deleted positions are removed at launch. Migration: `LegacyDataMigration.tidyPriceHistory` moves the entry once and deletes it. It is a cache and stays out of the backup, so the backup format does not change. Tests: `theOldEntryMovesOnlyForExistingPositionsAndIsDeleted`, `historiesOfDeletedPositionsAreRemoved`.
- **Date keys without a formatter:** `dayKey` and `monthKey` created a new `DateFormatter` on every call and are read for every booking, price, and check-off. They now use calendar components with the same result; `AppDate` keeps its formatters. Test: `dayAndMonthKeysMatchTheFormerFormatterAcrossAYear`.
- **Price conversion off the main thread:** converting five years of daily prices to euros, and decoding Yahoo's answers, ran on the main thread; a day without its own exchange rate scanned all rates. Now it runs in the background and finds the rate by binary search.
- **Home draws less:** the budget card computed the full budget five times per drawing, the notices twice (each checking every challenge's streak), and the period's bookings five times with the period range recalculated per booking. Budget and notices are now kept per data state (`HomeBudget.cached`, `RenderMemo`), the rest is computed once per drawing. Cheaper checks come first in `variableSpent` and in the challenge schedule.
- **Launch timings:** `LaunchTrace` writes each start's milestones and main-thread stalls to `Library/Caches/launch-trace.log` on the device, so later changes can be compared.
- **Side effects:** none in behavior. The first launch after the update spends a moment moving the price history once.
- **Prices written in one step:** the price update changed each position as soon as its price arrived. Every change made the open Home screen reload all its queries (1,255 bookings among them) and draw again, once per position. Now all prices load first and are written together with one save. On the iPhone the main thread during the 15 seconds after start was busy 6.5 s before and 1.3 s after.
- **Retired setting removed:** `workoutAPIKey`, the key of the former exercise API that the local catalog replaced, still sat in plain settings. The launch now deletes it (`LegacyDataMigration.removeRetiredKeys`, test `theRetiredExerciseKeyIsDeletedAtLaunch`).

### Owner feedback: Trophy and heart symbols, history without streak, no forecasts in past periods, "Verbleibend"

- **Symbols:** Achievements uses a trophy instead of the target, since the target stands for challenges and the flag for milestones. Health uses a heart with a pulse line instead of the runner; it is drawn for the app as a vector template (`heartPulse` asset), because the system has no such symbol, and takes the style color like the others. Settings uses the same two symbols for Achievements (before: a flame) and Health (before: a filled heart).
- **History without streak:** finished challenges in the history no longer show a streak. Next to an old check-off it read like today's streak, which may have run out or grown since. XP and coins of that check-off stay.
- **No forecasts in past periods:** a finance period that ended before today has no forecasts left, so its forecast section is left out instead of always showing "no forecasts" (`ForecastPeriod.isPast`, test `onlyAPeriodThatEndedBeforeTodayIsPast`).
- **"Verbleibend" instead of "Offen":** the Home budget card, its ring, and the breakdown say "Verbleibend", so the amount reads as budget still available, not as costs still due. English stays "Remaining" and "left".

## Deutsch

### Überblick

Version 0.6.0 verbessert zuerst die Codebasis (Teil A) und ergänzt danach neue
Funktionen (Teil B). Teil B ist fertig. Aus Teil A sind der Umbau von zwei
Screens und ein Teil der Methoden-Zerlegung noch offen (siehe „A8:
Daten-Screen, Benennung und was noch offen ist“). Danach folgen die
Rückmeldungsrunden des Eigentümers, die neueste zuletzt: Erfolge mit Level,
Edelstein-Rängen, Meilensteinen, Lauf- und Depotabzeichen; Feinschliff an
Home, Kalender und Verlauf; und Finanz-Korrekturen wie die Trade-Republic-
Knock-outs, die IPO-Zuteilung und der Depotwert im laufenden Zeitraum.

### 0.6.0: Testbarer Kalenderzugriff (A1)

- **Was:** Alle Zugriffe auf den Systemkalender und die Erinnerungen laufen
  jetzt über das Protokoll `CalendarGateway`. Die App nutzt
  `EventKitCalendarGateway`, Tests eine Attrappe, die jeden Aufruf aufzeichnet.
- **Warum:** Die Pfade, die echte Kalendertermine umschreiben oder löschen,
  hatten keine Tests.
- **Auswirkung:** Sichtbar ändert sich nichts. Neue Tests decken das
  Umschreiben nach dem Abhaken, `WorkoutCalendarSync.apply` und `cleanup`,
  Abstinenz-Boni über `settle` und Rückfall, den Kalenderimport sowie die
  Wiederherstellung von Gesamt- und Gesundheits-Backup ab.
- **Nebenwirkungen:** Tests erreichen keinen echten Kalender mehr. Verschieben
  sich mehrere Termine gleichzeitig, werden sie im Kalender jetzt nacheinander
  statt parallel umgeschrieben. Die doppelte Übersetzung der Wiederholungen ist
  zusammengeführt.

### 0.6.0: Schlankere Screens (A2, in Arbeit)

- **Was:** Depot und Challenge-Übersicht rechnen über Screen-Modelle
  (`PortfolioScreenModel`, `ChallengeBoardModel`). Eine Buchungszeile ermittelt
  Kategorie und Verkaufsergebnis nur noch einmal pro Darstellung.
- **Warum:** Das Depot wiederholte seine Berechnungen für jede Zeile. Jede
  Challenge-Karte durchsuchte die Abschlüsse aller Challenges.
- **Auswirkung:** Gleiche Werte und gleiches Aussehen, aber schnellere erste
  Aufrufe. Release-Build im iPhone-17-Simulator mit 5.000 Buchungen, 30
  Positionen, 1.200 Lots, 365 Kursen je Position, 100 Challenges und 3.000
  Abschlüssen:

  | Screen | Vorher (Median) | Nachher (Median) |
  | --- | ---: | ---: |
  | Depot | 1,9 s | 0,5 s |
  | Challenges, Lauf 1 | 1,8 s | 0,6 s |
  | Challenges, Lauf 2 | 3,6 s | 0,35 s |

- **Grenzen:** Simulatorläufe schwanken stark, deshalb zählen nur deutliche
  Unterschiede. Finanzübersicht, Buchungen und Datenverwaltung zeigten keine
  messbare Änderung. Ein zusätzlicher Prognose-Zwischenspeicher für die
  Übersicht brachte nichts und wurde wieder entfernt.
- **Messen:** `ScreenPerformanceTests` wird in normalen Testläufen übersprungen
  und startet mit `TEST_RUNNER_LIFIFY_MEASURE=1`.

### 0.6.0: Alte Gruppenspalte entfernt (A3)

- **Was:** Das Datenbankschema V4 entfernt `ChallengeItem.groupID`. Bevor die
  Spalte wegfällt, kopiert die Migration eine Gruppe, die nur dort steht, nach
  `groupIDsRaw`.
- **Warum:** Die Gruppenzugehörigkeit lag doppelt vor.
- **Abweichung vom Plan:** `groupIDsRaw` bleibt, weil diese Spalte die aktuelle
  Quelle aller Gruppenzugehörigkeiten ist. Ohne sie gingen sie verloren. Keine
  weitere Spalte erwies sich als ungenutzt und sicher entfernbar.
- **Auswirkung:** Sichtbar ändert sich nichts. Eine mit dem echten 0.5.5-Code
  geschriebene Datenbank mit erfundenen Daten ist jetzt Testbestand. Sie öffnet
  mit allen Daten und Gruppen.
- **Geänderte Tests:** Der Test zur Einzelgruppe prüft jetzt `groupIDs`. Der
  alte Normalisierungstest wurde durch die Migrationstests ersetzt, weil es
  nach der Migration keinen Eintrag mehr gibt, der nur die alte Spalte kennt.

### 0.6.0: Lesbare Dokumente (A5)

- **Was:** Lange Passagen in `FINANCE.md` sind jetzt Listen. Die Einrichtung
  nennt beim teilweisen Wiederherstellen Gesundheit (Trainings und Mahlzeiten)
  statt Training.
- **Warum:** Die Regeln waren schwer zu überblicken, und der Bereich heißt seit
  0.5.5 Gesundheit.
- **Auswirkung:** Der Wortlaut aller Finanzregeln bleibt gleich. Ein Skript hat
  alle Wörter vor und nach der Umformatierung verglichen.

### 0.6.0: Entwicklermodus verändert keine echten Coins mehr (A6)

- **Was:** Solange der Entwicklermodus einen anderen Tag zeigt, merkt sich
  Lifify Coin-Buchungen, Abhaken, Käufe, Freezes, Abstinenz-Boni und den
  Geburtstagsbonus. Zurück auf dem echten Tag, beim Start oder beim Ausschalten
  des Modus werden genau diese Änderungen rückgängig gemacht.
- **Warum:** Simulierte Tage haben bisher dauerhaft Coins ausgezahlt.
- **Auswirkung:** Der Entwicklermodus lässt sich zum Testen nutzen, ohne das
  echte Wallet zu verändern. Boni lassen sich an ihrem echten Tag wieder
  verdienen.
- **Heute:** Mahlzeiten-Belohnungen folgen jetzt dem simulierten Tag.
- **Bewusst auf der echten Uhr:** Das Aufräumen vergangener Trainingstermine
  bleibt beim echten Datum, damit ein simulierter Tag nie echte Termine aus dem
  iOS-Kalender löscht.
- **Grenzen:** Mahlzeiten, die an einem simulierten Tag eingetragen wurden,
  bleiben, nur ihre Coins und Fast-Food-Abbuchungen werden zurückgenommen. Eine
  echte Buchung, die während der Simulation entfernt wird, kommt nicht zurück.
  Ein Backup aus einer laufenden Simulation enthält die simulierten Buchungen
  als normale Daten.

### 0.6.0: Face ID für Finanzen (A7)

- **Was:** Der Tab Finanzen wird mit Face ID oder dem Gerätecode entsperrt und
  sperrt sich wieder, wenn die App in den Hintergrund geht. Der Schalter liegt
  unter Einstellungen, Finanzen, und ist standardmäßig an. Ein zweiter Schalter
  legt fest, ob Finanz-Widgets Beträge zeigen dürfen (standardmäßig aus).
- **Warum:** Finanzdaten sollen privat bleiben, wenn jemand anderes das
  entsperrte iPhone in der Hand hat.
- **Auswirkung:** Solange gesperrt ist, werden die Finanz-Screens gar nicht
  aufgebaut.
- **Zusätzliche Absicherung:** Das Ausschalten der Sperre und das Anzeigen von
  Beträgen in Widgets verlangen Face ID. Ein Backup enthält diese Schalter nie.
- **Grenzen:** Gesperrt ist wie vereinbart nur der Tab Finanzen. Home und die
  Finanz-Einstellungen zeigen ihre Inhalte weiter. Ein Gerät ohne Code lässt
  sich nicht sperren, dort bleibt Finanzen offen.

### 0.6.0: Referenztest für die Geld-Pfade (A8)

- **Was:** `MoneyReferenceTests` führt Bankimport, Trade-Republic-Auszug und
  Live-Sitzung, Bankmitteilungen, Home-Budget und Prognosen mit festen Daten an
  einem festen Datum aus. Das gesamte Ergebnis wird mit einer gespeicherten
  Referenz verglichen.
- **Warum:** Als Nächstes werden die langen Finanzmethoden zerlegt, und ihre
  Ergebnisse müssen gleich bleiben.
- **Auswirkung:** Sichtbar ändert sich nichts. `FinanceClock` macht die Zeit in
  Tests festlegbar. Tests laden keine Live-Kurse mehr.
- **Grenzen:** Die Referenz deckt die Hauptpfade ab. Selten genutzte
  Reparaturpfade für ältere Trade-Republic-Importe sind nur teilweise erfasst
  und bleiben unzerlegt, bis sie eigene Tests haben.

### 0.6.0: Progressive Overload (B11)

- **Was:** Jede Übung im laufenden Training zeigt einen Gewichtsvorschlag. Er
  steigt um eine einstellbare Stufe (Standard 2,5 kg), wenn im letzten Training
  alle Zielwiederholungen geschafft wurden, sonst bleibt er gleich. Der Plan
  zeigt das Volumen jeder Übung pro Training.
- **Warum:** Das nächste Gewicht soll man nicht von Hand ausrechnen müssen.
- **Auswirkung:** Der Vorschlag wird nur per Tipp übernommen. Der bisherige
  Hinweis nach drei erfolgreichen Trainings bleibt und hat Vorrang.

### 0.6.0: Mahlzeiten-Favoriten (B12)

- **Was:** Ein Herz markiert eine Mahlzeit als Favorit. Favoriten und zuletzt
  gegessene Mahlzeiten stehen über den Mahlzeiten des Tages und lassen sich mit
  einem Tipp erneut eintragen.
- **Warum:** Regelmäßige Mahlzeiten sollen nicht jedes Mal neu getippt oder
  fotografiert werden.
- **Auswirkung:** Ein neuer Eintrag übernimmt Name, Nährwerte und Art, aber kein
  Foto. Eine wiederholte Fast-Food-Mahlzeit wird wie jede neue abgebucht.
  Favoriten sind Teil des Gesamt- und Gesundheits-Backups.

### 0.6.0: Monatsrückblick und Abo-Erkennung (B4, B5)

- **Was:** Unter Finanzen, Weitere Bereiche gibt es jetzt den Monatsrückblick und
  Abo-Vorschläge. Der Rückblick vergleicht den letzten abgeschlossenen Zeitraum
  je Kategorie mit bis zu sechs früheren, die größte Abweichung zuerst. Er folgt
  dem gewählten Zeitraum. Eine optionale Mitteilung öffnet ihn zum Zeitraumende.
- **Abos:** Wiederkehrende Zahlungen an denselben Empfänger, höchstens 10 % vom
  üblichen Betrag entfernt, wöchentlich, zweiwöchentlich, monatlich oder
  jährlich, mit mindestens drei Zahlungen, werden als Fixkosten vorgeschlagen.
  Abgelehnte Vorschläge bleiben weg und sind Teil des Backups.
- **Warum:** Ungewöhnliche Ausgaben und vergessene Abos sollen leicht auffallen.
- **Auswirkung:** Ein angenommener Vorschlag legt die Fixkosten an und verknüpft
  die bisherigen Zahlungen. Ein Abo, dessen Zahlungen aufgehört haben, wird nicht
  vorgeschlagen.
- **Geänderte Tests:** Der Navigationstest erwartet die zwei neuen Links.

### 0.6.0: Budget-Warnungen (B3)

- **Was:** Eine lokale Mitteilung erscheint, wenn eine variable Kostenposition
  oder ein Budgetpool 80 % und 100 % erreicht und wenn das Tagesbudget
  überschritten ist. Schwellen und Schalter liegen unter Einstellungen, Finanzen.
- **Warum:** Ein überzogenes Budget soll auffallen, solange man noch reagieren
  kann.
- **Auswirkung:** Die Prüfung läuft nach jeder gespeicherten Buchung, auch aus
  Kurzbefehlen und Importen. Jede Schwelle meldet sich einmal pro Zeitraum. Nur
  der laufende Zeitraum zählt, mehrere Warnungen kommen als eine Mitteilung.

### 0.6.0: Dividenden-Übersicht und Prognose (B6)

- **Was:** Unter Finanzen, Weitere Bereiche stehen jetzt die erhaltenen
  Dividenden je Position, Monat und Jahr, dazu eine Prognose der nächsten zwölf
  Monate.
- **Warum:** Dividenden waren bisher nur als einzelne Buchungen sichtbar.
- **Auswirkung:** Die Prognose wiederholt jede Zahlung der letzten zwölf Monate
  ein Jahr später, mit ihrer Dividende je Stück und dem dann gehaltenen Bestand,
  inklusive künftiger Sparplan-Stücke. Thesaurierende ETFs zahlen nichts und
  erscheinen nicht.
- **Geänderte Tests:** Der Navigationstest erwartet den neuen Link.

### 0.6.0: Optionales Renditeszenario (B7)

- **Was:** Ein Schalter unter Einstellungen, Finanzen, Depot lässt ETFs in
  künftigen Prognosezeiträumen mit ihrer eigenen historischen Rendite wachsen:
  10 Jahre, sonst 5 Jahre, sonst 3 %. Die Seite zeigt Satz und Grundlage jeder
  Position, die ETF-Erkennung lässt sich von Hand korrigieren.
- **Warum:** Eine Prognose mit festen Kursen unterschätzt ein langfristiges
  ETF-Depot.
- **Auswirkung:** Standardmäßig aus, dann bleibt jede Prognose exakt wie bisher.
  Vergangene Zeiträume und der laufende ändern sich nie. Werte mit Szenario sind
  gekennzeichnet. Aktien, Krypto und Sonstiges bleiben beim heutigen Kurs.
- **Grenzen:** Vergangene Renditen sind keine Garantie. Die Renditen stammen von
  Yahoo Finance in der Währung des Handelsplatzes.

### 0.6.0: Depot-Anteile, Design und Tiefenanalyse (B8)

- **Was:** Die Anteile-Ansicht nutzt jetzt die Stile der App und hat einen
  Umschalter zwischen Normal und Tiefenanalyse. Die Tiefenanalyse bricht ETFs in
  ihre Unternehmen auf und zeigt deren Anteil am gesamten Depot.
- **Daten:** Dateien von Xtrackers und VanEck werden höchstens einmal pro Woche
  geladen. Index-ETFs von iShares und Amundi nutzen den Xtrackers-Fonds auf
  denselben Index. Für alles andere lässt sich eine CSV- oder Excel-Datei von
  Hand importieren, sie hat Vorrang.
- **Abweichung vom Plan:** Die iShares-Seite bietet keinen direkten Download der
  Bestände mehr, deshalb ersetzt Xtrackers iShares als Index-Stellvertreter.
- **Offen:** iShares MSCI World Small Cap und iShares Space Technologies haben
  keine automatische Quelle und brauchen einen manuellen Import.
- **Auswirkung:** Einträge unter 0,1 % stehen zusammen unter Sonstige. Hebel-ETFs
  zählen mit ihrem Hebel, das wird unter der Liste erklärt.

### 0.6.0: Siri und Kurzbefehle (B2)

- **Was:** Neue Aktionen haken eine Challenge ab, tragen eine Mahlzeit ein und
  nennen das Restbudget. Sie funktionieren per Sprache und in der Kurzbefehle-App.
- **Warum:** Kleine tägliche Einträge sollen ohne Öffnen der App gehen.
- **Auswirkung:** Sport mit verknüpftem Training und Abstinenz lassen sich so
  nicht abhaken. Ein Abhaken entfernt nie einen vorhandenen Haken. Eine Mahlzeit
  mit dem Namen eines Favoriten übernimmt dessen Nährwerte. Die Budget-Antwort
  braucht ein entsperrtes Gerät.

### 0.6.0: Apple Health (B10)

- **Was:** Ein optionaler Schalter unter Einstellungen, Gesundheit verbindet
  Apple Health. Gelesen werden Gewicht, Schritte, aktive Energie und Ruhepuls,
  beendete Trainings werden als Workouts gesichert. Der Gesundheit-Tab zeigt
  Tageswerte und einen kurzen Verlauf als Zahlen.
- **Warum:** Körperdaten und Training sollen nicht doppelt gepflegt werden.
- **Auswirkung:** Ohne Freigabe funktioniert alles wie bisher. Ein neueres Gewicht
  aktualisiert die Körperdaten und damit das Kalorienziel. Jedes Training wird
  einmal gesichert.
- **Einrichtung:** Die App braucht jetzt die HealthKit-Berechtigung. Siehe die
  Schritte für das Apple-Developer-Konto.
- **Nicht gebaut:** Schlaf bleibt draußen, bis der Eigentümer entschieden hat.

### B1 und B9: Widgets und Live Activity fürs Training

- **Widgets:** Tagesbudget, Heute (interaktiv), Coins & Streak, Depot, Nächstes Training, Überblick und drei Widgets für den Sperrbildschirm. Warum: Plan für 0.6.0. Auswirkung: Die wichtigsten Werte sind ohne Öffnen der App sichtbar.
- **Datenweg abweichend vom Plan:** Die Datenbank bleibt, wo sie ist. Die App schreibt eine kleine Snapshot-Datei in die App Group. Warum: Der Umzug des Stores gefährdet echte Daten, und ein schreibendes Widget könnte die Buchungsregeln umgehen. Auswirkung: keine Migration; Widgets zeigen den Stand der letzten App-Aktualisierung.
- **Abhaken im Widget:** Der Tipp wird vorgemerkt und verschwindet sofort aus dem Widget. Die App bucht ihn mit allen Regeln, sobald sie das nächste Mal läuft. Auswirkung: Coins und Streak ändern sich erst nach dem Öffnen der App.
- **Finanzsperre:** Bei aktiver Sperre landen Beträge gar nicht erst im Snapshot, außer „Finanzwerte in Widgets zeigen“ ist an.
- **Sport mit verknüpftem Training** ist im Widget nicht abhakbar. Ein Tipp öffnet das Training und ersetzt nie eine laufende Session.
- **Live Activity:** Plan, Übung, Satz, Trainingszeit und Pausen-Timer auf Sperrbildschirm und Dynamic Island, nur für laufende Trainings.
- **Einrichtung:** Die App Group `group.com.mwetzka03.lifify` und das Target `com.mwetzka03.lifify.widgets` müssen für den Build aufs iPhone im Apple-Developer-Konto vorhanden sein.

### A8: Daten-Screen, Benennung und was noch offen ist

- **Daten-Screen:** Er hält keine 20 Live-Abfragen mehr, sondern liest die Daten erst beim Erstellen einer Sicherung. Warum: Die Abfragen dienten nur dem Export. Auswirkung: gleiche Sicherung, leichterer Screen.
- **Mahlzeitenerkennung:** `thinking` heißt jetzt `disablesThinking`, denn genau das tut der Schalter. Die Anfrage ist unverändert.
- **Offen aus A8 und A2:** `DashboardView` und `TransactionsView` sind nicht umgebaut, und rund 160 Methoden bleiben über 30 Zeilen, vor allem bei Trade Republic, Backup und in Views. Warum: Sie betreffen Geld- und Backup-Pfade und sollen sich erst nach dem ersten Test auf einem echten iPhone ändern.

### Fehlerbehebung: Finanzübersicht nach dem Bearbeiten

- **Was:** Die Finanzübersicht rechnet neu, wenn sich Betrag, Konto, Rhythmus oder Status einer Fixkosten, Einnahmeprognose, eines Budgets, Einkaufs, Splits oder Kontos ändert. Vorher bemerkte sie nur neue oder gelöschte Einträge.
- **Warum:** Nach dem Bearbeiten, etwa des Betrags einer Fixkosten, zeigte die Übersicht den alten Wert, bis sich etwas anderes änderte.
- **Auswirkung:** Die Übersicht ist direkt nach dem Speichern aktuell. Die Buchungsliste reagiert ebenso auf geänderte Konten. Eine reine Umbenennung löst keine Neuberechnung aus.

### Fehlerbehebung: Datenbank bleibt im App-Ordner

- **Was:** Der Pfad der Datenbank ist jetzt fest auf den eigenen App-Ordner gelegt (`Application Support/default.store`).
- **Warum:** Auf dem iPhone gefunden. Mit der neuen App Group hat SwiftData die Datenbank selbstständig in den Gruppen-Container kopiert und diese Kopie genutzt. Archiv und Wiederherstellung suchten weiter im App-Ordner.
- **Auswirkung:** Die App nutzt wieder ihre ursprüngliche Datenbank. Eine Kopie vom ersten Start von 0.6.0 bleibt ungenutzt in der App Group liegen; gelöscht wurde nichts. Ein Test sichert den Pfad.

### Rückmeldung des Eigentümers: Schritte unter Training

- **Was:** Ein Bereich Schritte unter Training, zwischen den Plänen und dem Verlauf: heute, Durchschnitt über 7 und 30 Tage, bester Tag und ein Balkendiagramm über 7 oder 30 Tage mit dem Durchschnitt als Linie. Er ersetzt die Apple-Health-Karte über den Tabs.
- **Warum:** Der Eigentümer fand die Karte wenig hilfreich und will die Schritte beim Training.
- **Auswirkung:** Durchschnitte lassen heute und Tage ohne Daten weg. Lifify liest nur noch Gewicht und Schritte; aktive Energie und Ruhepuls werden nicht mehr gelesen. Das Schreiben beendeter Trainings nach Apple Health bleibt und steht jetzt im Text des Schalters.

### Rückmeldung des Eigentümers: Abos, Dividenden und Tiefenanalyse

- **Abo-Vorschläge:** Sie stehen nicht mehr unter Weitere Bereiche, sondern oben in den Fixkosten, standardmäßig eingeklappt. Warum: Dort entstehen Fixkosten.
- **Dividenden:** Sie stehen nicht mehr unter Weitere Bereiche, sondern eingeklappt unter den Einnahmeprognosen in Einnahmen. Die Liste zeigt nur Positionen, die noch zahlen; verkaufte Fonds stehen nur im Erhaltenen. Die Prognose wird nur angezeigt und zählt in keine Prognose und keinen Saldo.
- **Grafik der Tiefenanalyse:** Die Grafik fasst alles unter 0,5 % zu Sonstige zusammen; die Liste bleibt bei 0,1 %. Warum: Mit vielen dünnen Stücken war die Grafik nicht lesbar.
- **Fehlende Aufteilungen:** Trade Republic benennt Fonds ohne Anbieter, etwa „Rare Earth & Strategic Metals USD (Acc)“. Fonds werden jetzt zuerst über die ISIN gefunden. Auswirkung: AI & Big Data, Rare Earth, Space Innovators und World ex USA werden wieder aufgeteilt. iShares World Small Cap und Space Technologies brauchen weiter einen manuellen Import.

### Rückmeldung des Eigentümers: Kalorien-Mitteilung und Tagesbriefing

- **Kalorien-Mitteilung:** Um 20:00 Uhr meldet die Kalorien-Challenge den Stand gegenüber dem Ziel statt „wartet noch auf den Haken“: Im Defizit lobt sie und nennt die verbleibenden kcal, beim Aufbau die noch fehlenden. Sie wird nach jeder Änderung der Mahlzeiten neu geplant.
- **Tagesbriefing:** Die Zeile zum Gehalt entfällt. Warum: Sie bringt dem Eigentümer täglich nichts.

### Rückmeldung des Eigentümers: Depot-Gewinne in künftigen Zeiträumen

- **Was:** In einem künftigen Zeitraum ist der Gewinn einer Position der Prognosewert minus heutigem Einstand plus allen Sparplan-Beträgen bis zum Zeitraumende. „Heute“ zeigt das Wachstum ab dem heutigen Wert plus dem neuen Geld. Depot-Ansicht und Depot-Kachel nutzen beide diese Rechnung.
- **Warum:** Mit Renditeszenario wuchs der Wert, der Gewinn blieb aber beim heutigen Stand.
- **Auswirkung:** Mit Szenario wachsen die Gewinne mit der Prognose. Ohne Szenario bleiben sie wie bisher beim heutigen Gewinn. Heute und vergangene Zeiträume sind unverändert.

### Rückmeldung des Eigentümers: Schritte blättern und Aktivität auf der Startseite

- **Schritte blättern:** Ein Wisch über das Diagramm oder die Pfeile zeigt die 7 oder 30 Tage davor; die Linie zeigt den Durchschnitt dieser Seite. Dafür liest Lifify jetzt ein Jahr Schritte.
- **Startseite:** Unter dem Kalender zeigt eine Karte Schritte und geplante Trainings des gewählten Tages, der Woche oder des Monats. Woche und Monat zeigen Summe und Tagesdurchschnitt. Trainings kommen aus Kalenderterminen mit verknüpftem Plan, direkt oder über die Challenge, und bekommen einen Haken, sobald an dem Tag eine Session des Plans beendet wurde.
- **Warum:** Der Eigentümer will zurückblättern und die Aktivität neben dem Kalender sehen. Auswirkung: Ein verschobener oder gelöschter Termin ändert die Karte sofort.

### Rückmeldung des Eigentümers: Schritte im Widget Überblick

- **Was:** Das große Widget Überblick zeigt unter dem nächsten Training die heutigen Schritte mit der Uhrzeit, zu der sie gelesen wurden.
- **Warum:** Wunsch des Eigentümers. Ein Widget kann Apple Health nicht selbst lesen. Deshalb liest die App die heutigen Schritte bei jedem Öffnen und schreibt sie in die Widget-Daten.
- **Auswirkung:** Die Zahl ist so aktuell wie der letzte App-Start; die Uhrzeit zeigt das. Ist Apple Health aus oder lief die App an einem neuen Tag noch nicht, fehlt die Zeile.

### Rückmeldung des Eigentümers: iShares-Zusammensetzungen laden automatisch

- **Was:** iShares ist ein dritter Anbieter. Die Bestände kommen als CSV vom Produktdatendienst von BlackRock, dieselbe Datei, die die Fondsseite anbietet. iShares MSCI World Small Cap und iShares Space Technologies sind über die ISIN zugeordnet.
- **Warum:** Beide brauchten bisher einen manuellen Import.
- **Auswirkung:** Alle Fonds des Eigentümers werden automatisch aufgeteilt. Gesendet werden nur Fonds-Kennungen. Die README nennt die neue Quelle unter Datenschutz.

### Rückmeldung des Eigentümers: Dividenden in der Einnahmeprognose (Schalter)

- **Was:** Ein Schalter „Dividenden in Einnahmeprognose“ unter Einstellungen, Finanzen, Depot, standardmäßig aus. Ist er an, zählt jede erwartete Dividende nach heute als geplante Einnahme in Einnahmen, prognostiziertem Saldo und Ereignissen des Zeitraums, auf dem Konto der letzten Zahlung dieser Position.
- **Warum:** Der Eigentümer will die Dividenden in der Prognose, aber erst nach dem Einschalten.
- **Auswirkung:** Aus ändert nichts; der Referenztest der Geldrechnung ist unverändert. An wachsen Prognose und prognostizierter Saldo um die erwarteten Dividenden. Der Schalter ist im Backup.

### Rückmeldung des Eigentümers: Positionsdetails je Zeitraum, Sparplan zum Prognosekurs

- **Details je Zeitraum:** Die Details einer Position zeigen Wert, Stückzahl und Einzelpositionen zum letzten Tag des gewählten Zeitraums. Vergangene Zeiträume lassen spätere Einzelpositionen weg; künftige zeigen zusätzlich jeden erwarteten Sparplan-Kauf als „Sparplan (Prognose)“, der nicht bearbeitbar ist.
- **Prognosekurs:** Mit Renditeszenario kauft jede künftige Sparplan-Ausführung eines ETFs zum für ihren Tag erwarteten Kurs; spätere Ausführungen kaufen weniger Stücke. Ohne Szenario ändert sich nichts.
- **Warum:** Die Details zeigten in jedem Zeitraum die heutigen Einzelpositionen und den heutigen Wert, und Sparplan-Stücke wurden zum heutigen Kurs gekauft, auch wenn der Prognosekurs gestiegen war.

### Rückmeldung des Eigentümers: Schrittziel mit eigener Challenge

- **Was:** Ein tägliches Schrittziel in der Einrichtung und unter Einstellungen, Gesundheit (0 = aus). Mit Apple Health wird daraus eine tägliche Challenge über 20 Coins mit Streak und Freezes. Sie hakt sich selbst ab, wenn Apple Health das Ziel meldet, und lässt sich weder von Hand abhaken noch in einen Termin legen. Um 20:00 Uhr nennt eine Mitteilung die zuletzt gelesenen Schritte und den Rest bis zum Ziel.
- **Warum:** Wunsch des Eigentümers; damit ist der offene Vorschlag automatischer Challenges aus Health-Werten für Schritte entschieden.
- **Auswirkung:** Die App liest die Schritte beim Öffnen und bucht jeden erreichten Tag seit Beginn der Challenge nach; ohne Öffnen wird ein Tag also später gebucht. Das Ziel ist im Gesamt-Backup.

### Rückmeldung des Eigentümers: Buchen und Schritte im Hintergrund

- **Bankmitteilungen:** Die Kurzbefehl-Aktion öffnet Lifify nicht mehr. Sie bucht im Hintergrund, aktualisiert Budget-Warnungen und Widget-Beträge, bevor sie endet, und antwortet etwa mit „12,50 € gebucht: REWE“. Die Buchungsregeln sind unverändert.
- **Schritte:** Lifify beobachtet die Schritte über die Hintergrund-Zustellung von Apple Health, etwa einmal pro Stunde. Jede Meldung bucht erreichte Tage der Schritt-Challenge, aktualisiert die Schritte im Widget und plant die Abendmitteilung neu. Neues Entitlement: HealthKit-Hintergrund-Zustellung, im Profil des Eigentümers schon enthalten.
- **README:** Die Kurzbefehl-Anleitung nennt jetzt die Auslöser, die iOS anbietet (Wallet, Nachricht, E-Mail), statt eines Push-Auslösers, den es nicht gibt.

### Entscheidung des Eigentümers: Die ungenutzte Umbuchungs-Rückfrage ist entfernt

- **Was:** Die Import-Rückfrage „Ist das eine Umbuchung?“ ist entfernt: `ImportTransferChoice`, die Umbuchungsliste im Prüfbogen, ihr Abschnitt in der Prüfansicht, der Code, der die Antworten anwendete, und die beiden Bausteine `transferChoice` und `transferMatch`.
- **Warum:** Der Import stellte sie seit Langem nicht mehr; Umbuchungen zwischen eigenen Konten werden automatisch verknüpft. Der Eigentümer kennt nur die Rückfrage zu doppelten Buchungen.
- **Auswirkung:** Sichtbar ändert sich nichts. Die Geld-Referenz wurde neu aufgezeichnet; der Unterschied enthält nur die entfernten Zählerfelder, die leere Abschnittsüberschrift und die von Hand gebauten Antworten des entfernten Wegs. Alle übrigen Beträge und Buchungen sind identisch. Am Speicher und am Backup ändert sich nichts.

### Rückmeldung des Eigentümers: Ältere Monate nachträglich importieren

- **Was:** Ein Import aus den Einstellungen bucht Zeilen vor der ältesten Buchung des Kontos direkt. Der Eröffnungssaldo jedes betroffenen Kontos rückt auf den neuen ersten Tag und sinkt um genau diese Buchungen.
- **Warum:** Der Eigentümer hatte in der Einrichtung einen 90-Tage-Export und danach das ganze Jahr importiert. Die 658 älteren Zeilen landeten als Rückfragen, und der Eröffnungssaldo blieb im August.
- **Auswirkung:** Ältere Monate lassen sich jederzeit ergänzen; jeder spätere Stand und der heutige Kontostand bleiben gleich. Tage im bekannten Zeitraum behalten die Duplikat-Prüfung. Test: `ImportBackfillTests`.

### Rückmeldung des Eigentümers: Saveback ist Cashback

- **Was:** Trade-Republic-Saveback wird als Cashback-Einnahme im Depot gebucht, nicht als Kauf vom Trade-Republic-Konto. Die Stücke haben keinen Einstand, wie ein Depotgeschenk, ihr ganzer Wert erscheint also grün. Die Sitzung liest Saveback weiter wie einen Kauf, um die Stücke zu bestimmen, und schreibt es vor dem Kontoabgleich um; bestehende Buchungen werden beim Start umgeschrieben (`SavebackRepair`).
- **Warum:** Das Saveback vom 2. November über 15 € stand als „Kauf: MSCI World“ und senkte den Trade-Republic-Saldo.
- **Auswirkung:** Das Trade-Republic-Konto wird für Saveback nicht mehr belastet. Bis zur nächsten Trade-Republic-Aktualisierung kann eine bestehende Saldo-Korrektur den Stand um 15 € zu hoch lassen; eine Aktualisierung gleicht das aus. Test: `SavebackRepairTests`.

### Rückmeldung des Eigentümers: Anteile-Liste im App-Stil

- **Was:** Die Zeilen der Anteile-Liste (Normal und Tiefenanalyse) nutzen die Kartenfarbe des gewählten Stils; der gewählte Anteil bekommt eine leichte Tönung.
- **Warum:** Jede Zeile setzte ihren Hintergrund nur für die Auswahl und überließ die übrigen der Systemfarbe, deshalb war die Liste im Dunkelmodus schwarz.

### Rückmeldung des Eigentümers: Saldo-Korrektur zum Auslesezeitpunkt

- **Was:** Die Trade-Republic-Saldo-Korrektur (der aus der Sitzung gelesene Stand) wird auf den Zeitpunkt des Auslesens datiert, nicht auf Mitternacht.
- **Warum:** Um Mitternacht kam jeder später am selben Tag gebuchte Handel noch auf einen Stand, der ihn schon enthielt.
- **Auswirkung:** Nur Buchungen nach dem Auslesen ändern den Stand. Die Geld-Referenz änderte sich nur in der Uhrzeit dieser Korrektur (0:00 auf die feste Testzeit); alle Beträge sind gleich. Test: `LiveBalancePinTests`.

### Rückmeldung des Eigentümers: Einnahmen- und Ausgabenlisten im App-Stil

- **Was:** Summe und Buchungszeilen unter Einnahmen und Ausgaben stehen in einem gestylten Abschnitt mit der Kartenfarbe des gewählten Stils.
- **Warum:** Sie standen außerhalb jedes Abschnitts und zeigten die Systemfarbe, im Dunkelmodus schwarz.

### Rückmeldung des Eigentümers: Zinsprognose für das Depot-Verrechnungskonto

- **Was:** Ein Schalter „Zinsprognose Verrechnungskonto“ mit Zinssatz pro Jahr (2,5 %, solange nicht geändert) unter Einstellungen, Finanzen, Depot, standardmäßig aus. Ist er an, bekommt der prognostizierte Monatsend-Stand des Girokontos für Käufe (sonst Trade Republic) ein Zwölftel des Satzes, ausgezahlt am nächsten Monatsersten; frühere Auszahlungen erhöhen spätere Stände, es entsteht Zinseszins.
- **Warum:** Wunsch des Eigentümers; gebuchte Zinsen gab es, Prognosezinsen nicht.
- **Auswirkung:** Aus ändert nichts. An enthalten Einnahmeprognose, prognostizierter Saldo und Ereignisse „Zinsen (Prognose)“. Beide Einstellungen sind im Gesamt-Backup. Test: `CashInterestTests`.

### Entscheidung des Eigentümers: Eine Regeldatei, App-Sperre verworfen

- **Was:** Die bleibenden Teile des Arbeitsplans für 0.6.0 (Zusammenarbeit, Arbeitsweise, technische Leitplanken, bestätigte Regeln, Entscheidungen, offene Arbeit) stehen zweisprachig bei den Regeln. Die Regeldatei heißt jetzt CLAUDE.md (vorher RULES.md), damit Claude Code sie bei jedem Start liest; der erledigte Plan entfällt. Die geplante App-Sperre über Bildschirmzeit (B13) ist verworfen.
- **Warum:** Der Plan für 0.6.0 ist weitgehend umgesetzt. Die App-Sperre braucht Family Controls, die das kostenlose persönliche Entwicklerteam des Eigentümers nicht bekommt.
- **Auswirkung:** Keine Code-Änderung. Die CLAUDE.md ist der eine Ort für Projektregeln.

### Entscheidung des Eigentümers: Alle Dokumente in Documentation, eine Datei je Bereich

- **Was:** Der Ordner Changes Documentation heißt jetzt Documentation, mit englischen Dateinamen. FINANZEN.md heißt FINANCE.md, ERNAEHRUNG.md heißt HEALTH.md (jetzt mit Training, Schritten und Apple Health), und CHALLENGES.md und GENERAL.md sind neu. Jede erklärt zweisprachig, was ihr Bereich kann und wie er funktioniert. FEATURES.md entfällt; ihr Inhalt ist auf diese Dateien verteilt. Nur README.md und CLAUDE.md bleiben oben.
- **Warum:** Ein Ort für die Doku, nach den Bereichen der App sortiert.
- **Auswirkung:** Alle Links in README, CLAUDE.md und den Changelogs zeigen auf die neuen Pfade.

### Rückmeldung des Eigentümers: Erinnerungsliste für Challenges

- **Was:** Neue Challenges entstehen als Erinnerung in der Liste, die unter Einstellungen, Kalender-Sync gewählt ist. Automatisch nimmt eine Liste namens To-Do, sonst die Standardliste. Bestehende Erinnerungen bleiben in ihrer Liste. Die Wahl ist im Gesamt-Backup.
- **Warum:** Challenges landeten in der Einkaufsliste, der Standardliste auf den Geräten des Eigentümers.
- **Auswirkung:** Gibt es eine To-Do-Liste, muss nichts eingestellt werden. Test: `ReminderListChoiceTests`.

### Rückmeldung des Eigentümers: Feinschliff Finanzen

- **Einnahmeprognosen:** Erwartete Dividenden und Prognosezinsen des gewählten Zeitraums stehen als Einträge bei den Einnahmeprognosen. Der eingeklappte Zwölf-Monats-Block entfällt.
- **Formulare:** Alle 38 Formulare nutzen das gemeinsame `AppForm`, ihre Zeilen haben die Kartenfarbe des Stils statt Systemgrau.
- **Fixkosten:** Sparplan-Karte und Kosten bilden eine abgerundete Karte; die Zeitraumzeile ist ihre Überschrift.
- **Variable Kosten:** Ein Symbol ist wählbar und erscheint in der Liste.
- **Plan-Namen:** Sparpläne, die nur eine ISIN trugen, bekommen den Fondsnamen von Yahoo Finance; ein späterer Trade-Republic-Abgleich überschreibt einen echten Namen nicht mehr mit der ISIN.

### Rückmeldung des Eigentümers: Depotdetails und Challenge-Korrekturen

- **Depot-Einzelkäufe:** Jeder Kauf in der Detailansicht einer Position zeigt Gewinn oder Verlust zum heutigen Kurs, grün oder rot. Geschenke und Cashback zählen ab Einstand null; Verkäufe zeigen nichts. Logik: `HoldingLotGain` in LififyFinance. Test: `LotGainTests`.
- **Tiefenanalyse:** Während der Berechnung dreht ein Ladezeichen, beim Laden der Fondszusammensetzungen eine Kapsel, damit die Ansicht nicht eingefroren wirkt.
- **Challenge aus einer Kalenderserie:** Nach dem Übernehmen öffnet sich das volle Challenge-Formular, damit Coins und die übrigen Felder gesetzt werden.
- **Freezes bei Streak 0:** Ein verpasster Zeitraum bei Streak 0 ohne Fortschritt verbraucht keinen Freeze. Ein angefangener Zeitraum nutzt weiter einen. Warum: Der Eigentümer sah Freezes verschwinden, ohne dass ein Streak zu schützen war. Tests: `aZeroStreakSpendsNoFreeze`, Ernährungs-Szenario angepasst.
- **Anpinnen:** Pins gelöschter Challenges füllten das Limit, daher ließen sich Sport- und automatische Challenges nicht anpinnen. Veraltete Pins werden vor dem Anpinnen entfernt (`ChallengePinStore.prune`). Test: `ChallengePinPruneTests`.
- **Vorschläge ablehnen:** Challenge-Vorschläge bekommen „Ablehnen“ wie die Fixkosten-Vorschläge. Speicher: neue Verknüpfungsart `recommendationRejection` in der bestehenden Verknüpfungstabelle, keine Schemaänderung; sie gehört zum Challenge-Backup, alte Backups haben einfach keine. Test: `RecommendationRejectionTests`.

### Rückmeldung des Eigentümers: Trainingspläne und Wochenrotation

- **Kopieren:** Das Kontextmenü eines Plans hat „Kopieren“. Die Kopie bekommt neue IDs für Plan, Übungen und Sätze, Kalenderverknüpfungen und Verlauf bleiben am Original; der Editor öffnet die Kopie. Test: `aCopySharesNoIDsButKeepsTheContent`.
- **Reihenfolge:** Pläne sind nach Namen sortiert (mit Zahlen in natürlicher Reihenfolge) statt nach letzter Änderung. Nur die Anzeige ändert sich, die gespeicherte Datei nicht. Test: `plansSortByNameNumberAware`.
- **Kacheln:** Eine Kachel zeigt alle Übungssymbole, die in ihre Breite passen, und für den Rest ein „+n“, statt immer drei (`OverlapStrip`). Test: `theIconStripShowsAllWhenThereIsRoomAndABadgeOtherwise`.
- **Home und Widget:** Hängen mehrere Pläne an denselben wiederkehrenden Terminen, ist jeder Plan einmal pro Woche fällig. Jeder Termin zeigt jetzt einen Plan, erledigte an ihrem Tag zuerst, dann die offenen, statt aller Pläne an jedem Termin. Auch ein einzelner Tag kennt seine ganze Woche. Das nächste Training im Widget folgt derselben Regel. Test: `threePlansOnThreeWeeklyEventsShowEachPlanOnce`.

### Rückmeldung des Eigentümers: Schritte nach Stunden

- **Tagesansicht:** Das Schrittdiagramm hat einen dritten Zeitraum „Tag“ mit einem Balken je Stunde und der Tagessumme. Pfeile und Wischen blättern zu früheren Tagen. Warum: Der Eigentümer wollte sehen, wann am Tag die Schritte anfielen. Auswirkung: Apple Health wird nur nach den Stundensummen des gezeigten Tages gefragt; gespeichert wird nichts. Tests: `theDayViewFillsAllHoursAndStaysSilentUntilAllowed` (24 Stunden, der 23-Stunden-Tag der Zeitumstellung, still bis zur Freigabe).

### Rückmeldung des Eigentümers: Fixkosten aus Buchung, Rückerstattung verknüpfen, sichere Reimporte

- **Fixkosten aus einer Buchung:** Die Detailansicht einer Ausgabe bietet „Als Fixkosten anlegen“. Das Blatt listet die Zahlungen an denselben Empfänger (gleiche Empfänger-IBAN, sonst gleicher Empfängername) auf demselben Konto, Beträge dürfen abweichen; die gewählten werden verknüpft, und die Fixkosten bekommen Name, Symbol, Betrag, Tag und Rhythmus daraus. Warum: Der Eigentümer wollte Fixkosten aus echten Buchungen mit wechselnden Preisen anlegen. Speicher: neue Verknüpfungsart `fixedCostPayee` (Fixkosten → Empfänger) in der bestehenden Verknüpfungstabelle, Teil des Finanz-Backups; keine Schemaänderung, alte Backups haben keine. Auswirkung: Spätere Importe ordnen neue Buchungen dieses Empfängers automatisch zu, nur solange sie keine Fixkosten haben. Wer die Fixkosten löscht, löscht auch die Regel. Test: `aFixedCostFromABookingTakesTheSamePayeeAndAssignsNewImports`.
- **Buchungssymbole:** Buchungszeilen in den Listen und auf Home zeigen das Symbol ihrer Fixkosten oder variablen Kosten statt des Kategoriesymbols (`BookingSymbol`).
- **Einnahme als Rückerstattung verknüpfen:** Die Detailansicht einer Einnahme bietet „Als Rückerstattung verknüpfen“ mit den Ausgaben des letzten Jahres, derselbe Empfänger zuerst; an der Rückerstattung lässt sich die Verknüpfung wieder lösen. Test: `anIncomeLinksToAnExpenseAndBookingsShowTheFixedCostIcon`.
- **Reimporte behalten Änderungen:** Ein erneut importierter Trade-Republic-Auszug löschte seine Buchungen und legte sie mit neuen IDs neu an. Dabei gingen Rückerstattungen, Zuordnungen, Splits und Symbole verloren. `ImportCarryOver` merkt sie sich jetzt über den Import-Fingerabdruck und überträgt sie auf die neuen Buchungen; Splits verschwundener Buchungen werden entfernt. Die Empfängerregeln fassen neu angelegte Buchungen nicht an. Test: `aRepeatedStatementKeepsRefundLinksAssignmentsAndSplits`. Nebenwirkung: Ein Titel, den die Person an so einer Buchung geändert hat, kommt weiterhin aus dem Auszug.

### Rückmeldung des Eigentümers: Laden, Start, Widgets und Chip-Kontrast

- **Ladeanimation:** Ein gemeinsamer `LififyLoader` (ein drehender Bogen in der Stilfarbe um einen pulsierenden Punkt, bei „Bewegung reduzieren“ ruhend) ersetzt die System-Spinner auf Home, in den Buchungslisten, in der Tiefenanalyse und beim Fortsetzen. Die Karte um die Ladeanzeige auf Home entfällt. Kleine Spinner in Buttons bleiben.
- **Start:** Während die App ihre Daten prüft, zeigt ein Startbildschirm den Namen „Lifify“ in der Stilfarbe mit der Ladeanimation statt eines einzelnen Spinners.
- **Widgets:** Ein leichter Verlauf im gewählten Stil als Hintergrund, Überschriften mit farbigem Symbol, größere Zahlen und weniger leerer Platz: Das Depot-Widget zeigt in mittlerer Größe zusätzlich den Budgetring des Tages, das Trainings-Widget die Schritte von heute, Heute und Überblick zeigen Coins und Streak. Keine neuen Daten; alles kommt aus dem bestehenden Schnappschuss.
- **Gewählte Chips:** Der gewählte Konto-Chip hatte eine volle Akzentfläche mit weißer oder schwarzer Schrift, die der Eigentümer bei Violett schlecht lesen konnte. Jetzt steht die Stilfarbe als Schrift auf einer hellen Tönung mit Rand, wie beim Filter in Gesundheit.

### Rückmeldung des Eigentümers: Plan-Kacheln, Prognose-Gewinne, flüssige Ladeanimation

- **Plan-Kacheln:** Zwei Kacheln nebeneinander wurden sehr hoch. Ursache: Ein Abstandhalter in der Kachel gab die gemessene Höhe an das gleich hohe Paar zurück, das dadurch bei jedem Layout-Durchlauf wuchs. Der Abstandhalter ist entfernt. Die Symbole stehen jetzt nebeneinander statt überlappend, und die Kachel zeigt statt leerem Platz, wann der Plan zuletzt trainiert wurde.
- **Prognose-Gewinne:** In der Detailansicht einer Position an einem künftigen Tag zeigt jetzt auch jeder prognostizierte Sparplankauf seinen Gewinn zum Prognosekurs des Tages, wie die echten Käufe. Mit Renditeszenario ist das der erwartete Zuwachs; ohne bleibt der Kurs fest, daher ±0. Test: `aForecastPurchaseGainsOnlyWhenThePriceMoves`.
- **Ladeanimation:** Der Ring ruckelte, weil SwiftUI jedes Bild auf dem Hauptthread zeichnete, der genau beim Laden ausgelastet ist. Ring und Punkt laufen jetzt als Core Animation auf dem Render-Server wie der System-Spinner und bleiben flüssig.

### Rückmeldung des Eigentümers: Ladeanimation mit drei Ringen

- **Springende Animation:** Der Ring sprang immer wieder an seinen Anfang zurück, weil jedes SwiftUI-Update und jeder Layout-Durchlauf die Drehung neu startete. Eine laufende Drehung wird jetzt nie neu gestartet; nur eine fehlende kommt dazu (nach Verlassen und Wiederkehren ins Fenster).
- **Neues Aussehen:** Nach einem Beispiel des Eigentümers: drei Ringe ineinander, jeder zeigt sein oberes Viertel in der Stilfarbe und dreht sich gegen den Uhrzeigersinn mit 0,85, 0,95 und 1,05 Sekunden pro Umdrehung. Sie läuft weiter als Core Animation auf dem Render-Server und steht bei „Bewegung reduzieren“ still.

### Rückmeldung des Eigentümers: Rückerstattungs-Vorschläge und volles Fixkosten-Formular

- **Rückerstattung verknüpfen:** Die Ausgabenliste ist in zwei Boxen geteilt, „Vorschläge“ (gleicher Empfängername oder an die IBAN, von der die Einnahme kam) und „Alle Ausgaben“, damit klar ist, warum eine Ausgabe oben steht. Der Abgleich über die IBAN ist neu. Test: `anIncomeLinksToAnExpenseAndBookingsShowTheFixedCostIcon` (Name und IBAN).
- **Fixkosten aus einer Buchung:** Das Blatt zeigt oben jetzt alle Felder des normalen Fixkosten-Formulars (Name, Betrag, Symbol, Konto, Rhythmus, erste Fälligkeit, Fälligkeitsregel, Tag, aktiv), vorausgefüllt aus den Zahlungen; die zugehörigen Zahlungen stehen ganz unten. Felder und Speichern gibt es nur einmal in `FixedCostDraft` (LififyFinance) und `FixedCostFields`, die beide Formulare nutzen; das normale Formular verhält sich wie bisher. Test: `aFixedCostFromABookingTakesTheSamePayeeAndAssignsNewImports` prüft die vorausgefüllten Werte.

### Rückmeldung des Eigentümers: Zuordnungsregeln für variable Kosten und Prüfung nach Import und Mitteilungen

- **Regeln:** Eine variable Kosten kann im Formular IBANs und Empfängernamen führen („Automatisch zuordnen“). Neue Ausgaben aus Bankimport oder Bankmitteilung werden zugeordnet, wenn die Empfänger-IBAN passt oder der Empfängername eine Regel enthält, nur auf den Konten der variablen Kosten. Empfängerregeln von Fixkosten gehen vor; Buchungen mit Zuordnung werden nie geändert. Speicher: neue Verknüpfungsart `variableBudgetPayees` in der bestehenden Verknüpfungstabelle, Teil des Finanz-Backups; keine Schemaänderung, alte Backups haben keine. Wer die variablen Kosten löscht, löscht auch ihre Regeln.
- **Import-Prüfung:** Nach einem Bankimport listet ein Blatt die automatisch zugeordneten Buchungen mit einer Auswahl je Buchung (keine, eine Fixkosten oder eine variable Kosten). Das Importergebnis trägt `autoAssignedIDs`.
- **Mitteilungs-Prüfung:** Jede Buchung aus einer Mitteilung wartet in einer Liste; beim nächsten Öffnen der App zeigt ein Blatt sie mit ihrer Zuordnung und derselben Auswahl. „Fertig“ leert die Liste, „Später“ behält sie. Speicher: Verknüpfungsart `assignmentInbox`, bewusst nicht im Backup, weil sie eine Aufgabenliste ist, keine Daten.
- Tests: `BookingRuleTests` (IBAN- und Namensregeln, Kontengrenzen, Fixkosten zuerst, kein Überschreiben, Mitteilung wartet in der Liste, Import meldet seine Zuordnungen, Backup-Abdeckung).

### Rückmeldung des Eigentümers: Regeln aus alten Buchungen

- **Aus Buchungen wählen:** Das Formular der variablen Kosten kann Regeln aus alten Ausgaben übernehmen. Eine durchsuchbare Liste zeigt die neuesten Ausgaben mit der Regel, die jede ergibt: die Empfänger-IBAN, wenn die Notizen eine tragen, sonst den Empfängernamen ohne angehängten Ort. Gewählte Buchungen bringen ihre Regeln mit und werden beim Speichern der variablen Kosten zugeordnet, wenn sie noch frei sind; Buchungen mit anderer Zuordnung bleiben, wie sie sind. Kein neuer Speicher. Test: `aPickedBookingBecomesARuleAndIsAssignedWhenFree`.

### Rückmeldung des Eigentümers: Regeln rückwirkend, Abbucher statt Buchungen, Buchungen von Hand

- **Rückwirkend:** Beim Speichern einer variablen Kosten wird jetzt jede bisherige Ausgabe ohne Zuordnung, die zu einer ihrer Regeln passt, zugeordnet, nicht nur die gewählten Buchungen (`BudgetPayeeRules.applyToExisting`). Buchungen mit anderer Zuordnung bleiben, wie sie sind.
- **Abbucher:** „Aus Buchungen wählen“ listet jeden Abbucher einmal (IBAN oder Name) mit Anzahl, Summe und letzter Zahlung statt jeder einzelnen Buchung (`BudgetPayeeRules.payeeGroups`).
- **Von Hand hinzufügen:** Die Detailansicht der variablen Kosten hat oben rechts ein Plus, das alle Ausgaben zum Hinzufügen einzelner listet; eine gewählte Buchung wechselt hierher, auch aus einer anderen Zuordnung, die die Zeile anzeigt.
- Kein neuer Speicher. Test: `payeesAreGroupedAndARuleCoversThePast`.

### Rückmeldung des Eigentümers: Dieselben Regeln für Budgetpools

- **Pool-Regeln:** Budgetpools bekommen denselben Bereich „Automatisch zuordnen“ wie variable Kosten (IBAN oder Name, getippt oder aus Abbuchern gewählt). Beim Speichern greifen die Regeln für bisherige Ausgaben, die in keinem Pool sind; Bankimport und Mitteilungen wenden sie auf neue an. Eine Pool-Zuordnung ist ein Split über den ganzen Betrag, wie beim Verknüpfen von Hand. Pools bleiben eine eigene Ebene neben Fixkosten und variablen Kosten. Speicher: neue Verknüpfungsart `budgetPoolPayees`, Teil des Finanz-Backups; keine Schemaänderung. Wer einen Pool löscht, löscht auch seine Regeln.
- **Gemeinsamer Code:** Regelbereich und Abbucher-Auswahl liegen in `PayeeRulesSection`, die beide Formulare nutzen; die Regelablage kennt einen Besitzer (`BudgetPayeeRules.Owner`).
- **Detailansicht:** „Buchung zuordnen“ im Pool ist als Plus oben rechts umgezogen, wie bei den variablen Kosten. Die Zuordnungsprüfung zeigt den Pool einer Buchung.
- Test: `poolsTakeNewAndEarlierBookingsByRule`.

### Rückmeldung des Eigentümers: Auswahl-Fehler, Pools in der Prüfung, Wischen, automatische Challenges, Finanz-Einstellungen

- **„Aus Buchungen wählen“ schloss das Formular:** Das Blatt der Abbucher-Auswahl hing an einer Zeile im Formular; beim Öffnen schloss sich das ganze Formular der variablen Kosten oder des Pools (kein Absturzbericht). Das Blatt öffnet wieder vom Formular aus (`payeeRulePicker`).
- **Pools in der Prüfung:** Die Zuordnungsprüfung nach Import und Mitteilungen hat je Buchung eine Pool-Auswahl neben Fixkosten und variablen Kosten (`PoolPayeeRules.setPool`).
- **Wischen in Details:** In der Detailansicht eines Pools und einer variablen Kosten löst Linkswischen eine Buchung (die Buchung bleibt), Rechtswischen öffnet das Formular der Buchung selbst.
- **Automatische Challenges:** Schritt- und Ernährungs-Challenges lassen sich nicht mehr von Hand löschen; der Löschen-Eintrag verweist auf ihren Schalter in den Einstellungen, und beim Löschen einer Gruppe mitsamt Challenges bleiben sie (`ChallengeCheckoff.canDelete`). Test: `onlyManualChallengesCanBeDeleted`.
- **Finanz-Einstellungen:** Neue Reihenfolge: Konten, Bankimport, Trade Republic, Kurzbefehle und Mitteilungen, Depot, Budget-Warnungen und Monatsrückblick, Finanzsperre. Die eigene Kontenansicht entfällt; die Konten sind ein Abschnitt mit Tippen zum Bearbeiten, Wischen zum Löschen und „Konto anlegen“ (`AccountsSection`).

### Rückmeldung des Eigentümers: Variable Kosten als Split, eine Regel je Kostenstelle, kontenunabhängige Regeln, Zeitraumsrückblick

- **Buchungsformular:** „Zuordnung“ heißt jetzt „Direkte Zuordnung“ und enthält nur Fixkosten und Einkauf. Eine variable Kosten steht im Split-Abschnitt, mit vollem Betrag, wenn sie die einzige ist; wird sie in zwei geteilt, ändert sich das überall, denn eine Kostenstelle mit dem ganzen Betrag wird an der Buchung gespeichert, mehrere als Splits (`VariableShares`). Eine einzelne variable Kosten folgt einem geänderten Betrag. Wird eine variable Kosten anderswo zugeordnet (Prüfung, Detailansicht, Prognose), entfallen frühere variable Splits, damit nichts doppelt zählt. Keine Speicheränderung: Feld und Splits werden wie bisher genutzt.
- **Eine Kostenstelle je Regel:** Eine Namens- oder IBAN-Regel gehört zu einer variablen Kosten; wird sie bei einer anderen gespeichert, wechselt sie (`BudgetPayeeRules.set`). Pools dürfen Regeln weiter teilen.
- **Kontenunabhängig:** Regeln greifen auf jedem Konto. Nimmt eine auf einige Konten begrenzte variable Kosten eine Buchung eines anderen Kontos, kommt dieses Konto zu ihren Konten (`VariableBudgetAccounts.include`).
- **Zeitraumsrückblick:** „Monatsrückblick“ heißt jetzt „Zeitraumsrückblick“ (Ansicht und Mitteilungs-Schalter) und steht unter Schulden in Weitere Bereiche.
- Tests: `aRuleBelongsToOneVariableCostButPoolsMayShare`, `oneCostTakesTheWholeAmountDirectlyAndSeveralAreSplits`, `rulesMatchByIBANOrNameOnAnyAccount`; das Navigations-Szenario prüft die neue Reihenfolge.

### Rückmeldung des Eigentümers: Mitteilungsbuchungen vom Import gefüllt, PayPal-Empfänger, Trainingskalender, kein Ladebildschirm im Training

- **Mitteilung und Import:** Ein Bankimport bucht nicht mehr ein zweites Mal, was eine Mitteilung schon gebucht hat. Eine Zeile auf demselben Konto, mit demselben Betrag, am selben Tag und mit demselben Namen oder derselben IBAN füllt die Mitteilungsbuchung an Ort und Stelle (Titel, Notizen, Datum, Fingerabdruck); ihre ID und alle Zuordnungen, Splits, Pools und Rückerstattungen bleiben. Speicher: neue Verknüpfungsart `noticeBooking` markiert Mitteilungsbuchungen bis zu ihrem Import, Teil des Finanz-Backups; keine Schemaänderung. Mitteilungsbuchungen von vor dieser Änderung tragen keine Markierung und laufen weiter durch die bestehende Dublettenprüfung. Test: `anImportFillsInTheNoticeBookingAndKeepsItsAssignments`.
- **PayPal:** Buchungen mit PayPal als Gegenpartei heißen nach dem echten Empfänger aus dem Verwendungszweck („Netflix.com (PayPal)“), beim Import und einmalig beim Start für ältere; von Hand geänderte Titel bleiben. Regeln, Abbucher-Gruppen und Fixkosten nutzen den Empfänger statt der gemeinsamen PayPal-IBAN. Test: `payPalBookingsTakeTheRealPayee`.
- **Trainingskalender:** Ein beendetes Training, das keinen Termin angepasst oder angelegt hat (kein Termin an dem Tag), bekommt jetzt einen eigenen Termin zur echten Zeit, mit dem Plan verknüpft, im Kalender der früheren Trainingstermine. Test: `aTrainingWithoutAnySlotGetsItsOwnEventInTheTrainingCalendar`.
- **Ladebildschirm:** Die Rückkehr in die App zeigt bei offenem Training nie die Ladeansicht; sonst erst nach einer halben Sekunde Nachladen (`WorkoutRunState`).

### Rückmeldung des Eigentümers: Neue Sparplan-Positionen und das Übungsbild auf dem Sperrbildschirm

- **Neue Sparpläne:** Ein Plan für einen ETF oder eine Aktie, die noch nicht im Depot ist, zählte bisher nur als Geld ohne Position, daher zeigte die Depotprognose ihn nicht. Jeder aktive Plan bekommt jetzt beim Start eine leere Position (keine Stücke), die der übliche Yahoo-Finance-Abgleich bepreist; das heutige Depot blendet sie aus, künftige Zeiträume zeigen sie ab der ersten geplanten Ausführung. Speicher: eine gewöhnliche Position mit null Stücken, kein neues Feld. Entfernt ein Trade-Republic-Import die Position, entsteht sie beim nächsten Start neu. Test: `aNewPlanGetsAnEmptyPositionThatTheForecastFills`.
- **Bild in der Live Activity:** Die Aktivität auf dem Sperrbildschirm zeigt rechts das Bild der aktuellen Übung. Die App legt ein kleines Bild (erstes Bild, 120 px, ohne Weiß) in den App-Group-Ordner, den die Widget-Erweiterung liest; der Zustand der Aktivität trägt den Übungscode (`WorkoutActivityImages`, `ExerciseActivityImage`). Test: `theStateNamesTheOpenExerciseAndItsPictureFile`.

### Rückmeldung des Eigentümers: Training außerhalb des Termins kopiert die verknüpfte Serie

- **Kopie der Serie:** Der Termin für ein Training an einem Tag ohne seinen Termin ist jetzt eine Kopie des verknüpften Serientermins des Plans (Titel, Kalender, Farbe, Symbol und Challenge) zur echten Trainingszeit statt eines einfachen Termins; die verknüpfte Challenge wird wie am normalen Tag abgehakt. Ohne verknüpften Termin bleibt es ein einfacher Termin mit dem Plannamen.
- **Nachtragen:** Einmal nach diesem Update bekommen Trainings der letzten sieben Tage ohne Termin ihren Termin (`WorkoutCalendarSync.backfillMissingEvents`, als erledigt markiert in einem UserDefaults-Schalter, der kein Backup braucht, weil eine Wiederholung nur erneut prüft).
- Test: `aTrainingOffItsDayCopiesTheLinkedSeriesAndChecksItsChallenge`.

### Rückmeldung des Eigentümers: PayPal-Konto aus Export und E-Mails

- **PayPal-Konto:** PayPal hat jetzt ein eigenes Konto „PayPal“, das beim ersten Mal entsteht. Der PayPal-Aktivitäten-Export (CSV) wird unter Bankimport an seinen Spalten erkannt und bucht abgeschlossene Euro-Zahlungen und Erstattungen dorthin, ohne nach Zielkonto oder Saldo zu fragen; Aufladungen und Auszahlungen bleiben außen vor, weil das Bankkonto sie hat. Warum: Der Eigentümer hat ein eigenes PayPal-Konto statt nur ergänzter Empfänger gewählt.
- **E-Mails:** Die Kurzbefehle-Aktion „Bankmitteilung buchen“ kennt das Konto „PayPal“. Eine Automation auf die Zahlungs-E-Mails von PayPal bucht jede Zahlung auf das PayPal-Konto („Sie haben eine Zahlung über 10,99 € EUR an Netflix.com gesendet“, auch erhaltene Zahlungen und englische Mails); der Export füllt sie später über den Mitteilungsabgleich. `lifify://notice?account=paypal` funktioniert genauso.
- **Lastschriften werden Umbuchungen:** Eine Lastschrift vom Girokonto an PayPal wird zur Umbuchung auf das PayPal-Konto, sobald eine PayPal-Zahlung desselben Betrags von bis zu drei Tagen vorher existiert. Fixkosten, variable Kosten, Splits, Pool und Rückerstattungen der Lastschrift wandern zur Zahlung, wenn diese keine hat. Lastschriften ohne Zahlung bleiben Ausgaben; bestehende Daten ändern sich also nur, wo Export oder E-Mail die echte Zahlung liefern. Speicher: neue Verknüpfungsart `payPalPairing` (Lastschrift → Zahlung), Teil des Finanz-Backups; keine Schemaänderung.
- **Datenschutz:** Die README nennt PayPal als Datenquelle, die nur über Dateien und E-Mails kommt; Lifify stellt keine Anfragen an PayPal.
- Nebenwirkung: Geld, das andere auf PayPal schicken, und Auszahlungen an die Bank werden noch nicht gepaart; eine Auszahlung bleibt eine Einnahme auf dem Girokonto.
- Tests: `aPayPalExportBooksPaymentsOnlyAndPairsTheBankDebit`, `aPayPalMailBooksOnThePayPalAccount`.

### Rückmeldung des Eigentümers: Trainingskopie behält Seriennamen und Ort

- **Titel und Ort:** Der kopierte Termin heißt jetzt „Serie: Plan“ (etwa „GYM: Unterkörper“) und übernimmt neben dem Kalender den Ort der Serie (Adresse und Karteneintrag). Warum: Die erste Kopie hieß nur nach dem Plan und hatte keinen Ort.
- **Serie finden:** Die Serie ist der verknüpfte Termin, der dem Training am nächsten liegt, vergangen oder kommend. Bisher zählten nur vergangene, und die entfernt das Aufräumen verpasster Trainingstage oft, daher fand sich keine Serie und es entstand ein einfacher Termin. Termine, die Lifify selbst angelegt hat, zählen nie als Serie. Der Weg über die Challenge legt jetzt dieselbe Kopie an.
- **Reparatur:** Einmal nach dem Update werden einfache Termine der ersten Version (nach dem Plan benannt, ohne Challenge) der letzten sieben Tage durch die Serienkopie ersetzt, auch im iOS-Kalender (`WorkoutCalendarSync.replacePlainCopies`).
- Tests: `aComingSeriesCountsAndAPlainCopyIsReplacedOnce`, angepasst `aTrainingOffItsDayCopiesTheLinkedSeriesAndChecksItsChallenge`.

### Rückmeldung des Eigentümers: Training nachtragen

- **Training nachtragen:** In der Detailansicht eines Plans lässt sich ein Training nachträglich eintragen: Beginn, Dauer (standardmäßig der Median der letzten fünf Trainings des Plans, sonst 60 Minuten) und „Standardwerte übernehmen“, standardmäßig an, das die aktuellen Gewichte und Wiederholungen des Plans übernimmt (sie folgen den letzten Trainings); ausgeschaltet trägst du jeden Satz selbst ein, Sätze mit null Wiederholungen zählen nicht. Speichern läuft denselben Weg wie ein beendetes Training: Der Termin des Tages rückt auf die echte Zeit oder es entsteht eine Serienkopie, die verknüpfte Challenge wird für den Tag abgehakt und die Streak damit neu berechnet, und das Training geht an Apple Health, wenn eingeschaltet (`WorkoutBackfill`, `WorkoutBackfillView`). Keine Speicheränderung: Es ist ein gewöhnliches Training. Test: `aWorkoutAddedAfterwardsMovesItsEventAndChecksThatDay`.
- **Installations-Job (außerhalb des Repositorys):** Die nächtliche Installation scheiterte vom 2. bis 8. Dezember, weil das iPhone beim Prüfen nur „verfügbar“, nicht „verbunden“ war; ein iPhone über WLAN verbindet sich erst, wenn etwas danach fragt. Das Skript weckt die Verbindung jetzt mit `devicectl device info details` und versucht es sechsmal, läuft stündlich statt einmal um 21 Uhr und schickt eine Erinnerung erst ab Tag 6 und höchstens einmal am Tag.

### Rückmeldung des Eigentümers: Level, Ränge und Meilensteine

- **XP aus dem Aufwand:** Haken bringen XP aus den geplanten Minuten (10–120) oder der Kategorie, mal dem Streak-Bonus aus den gezahlten Coins (bis 3×); Schritt- und Kalorientage 15, abstinente Tage 10, Abstinenz-Bonusstufen jedes Laufs 10–2.000. Gezählt aus allen bisherigen Haken, daher muss nichts eingegeben und nichts dafür gespeichert werden (`ExperienceRules`).
- **Level und Ränge:** Level n braucht 20 × (n − 1)^1,6 XP (Level 2 nach 20). Ränge bei Level 1, 5, 10, 25, 50, 100, 200 (Neuling bis Legende). Neue Level bringen 5 Coins je Level, ein neuer Rang 100–5.000 zusätzlich; beim ersten Start schon erreichte Level bringen nichts (`LevelRules`, `ExperienceRank`, `LevelRewards`).
- **Meilensteine:** Stufenleitern für Depotwert (nur Depot), Trainings, erledigte Challenges und die längste laufende Streak, einmal mit Standardwerten angelegt und bearbeitbar. Stufen bringen einmalig 100–5.000 XP und ein Fünftel als Coins und bleiben erreicht; vor der ersten Prüfung erreichte Stufen zählen nur für XP. Abstinenz-Challenges zeigen dort ihre laufenden Bonusstufen (`MilestoneStore`, `MilestoneRules`, `ProgressionService`).
- **Challenges-Tab:** Oben eine Level-Karte (Rang, Level, XP bis zum nächsten Level und Rang) und eine Umschaltung „Challenges | Meilensteine“.
- **Speicher:** Neue Verknüpfungsarten `milestoneLadders`, `milestoneReached` und `levelRewarded`, alle im Challenge-Backup; keine Schemaänderung; alte Backups haben keine und starten wie ein erster Start.
- Tests: `ProgressionTests` (Kurve und Ränge, XP-Regeln, Abstinenz-Läufe, Meilenstein-Auszahlung und -Erhalt, Level-Coins).

### Rückmeldung des Eigentümers: Anlege-Menü, Meilenstein-Details, Freeze-Kacheln, Level auf Home

- **Vorschläge im Formular:** Die Vorschläge aus Erinnerungen sind von der Challenges-Seite verschwunden; sie stehen als einklappbare Karte oben im Formular einer neuen Challenge, wo „Übernehmen“ Titel, Beschreibung, Start und Wiederholung füllt und „Ablehnen“ einen ausblendet.
- **Plus-Menü:** Challenge, Sport-Challenge, Meilenstein (Abstinenz oder eine Leiter), Gruppe, in dieser Reihenfolge; der Hinzufügen-Knopf unten bei den Meilensteinen entfällt. Meilenstein-Leitern öffnen eine Detailansicht mit jeder Stufe, ihren XP und Coins und dem Tag des Erreichens, mit Bearbeiten und Löschen. Abstinenz-Challenges bleiben, wo sie waren, und öffnen ihren Timer auch aus den Meilensteinen.
- **Shop:** Streak-Freezes sind Kacheln im selben zweispaltigen Raster wie die Belohnungen (`ShopTileGrid`), mit eisblauem Kopf, Schneeflocke und gestricheltem Rand, damit sie als etwas anderes als Belohnungen erkennbar sind.
- **Depot:** „Sparpläne“ hat ein Symbol wie „Anteile“ (`PortfolioLinkLabel`).
- **Tiefenanalyse:** VanEck Quantum Computing (IE0007Y8Y157) wird über die ISIN gefunden, weil Trade Republic ihn ohne Anbieter nennt. Test: erweiterter `DepotLookThroughTests`. WisdomTree Physical AI, Humanoids and Drones (IE000LCKJ888) ist nicht dabei: Die WisdomTree-Seite sperrt automatische Downloads, daher kann die App die Bestände nicht laden.
- **Veraltete Abstinenz-Mitteilungen:** Geplante Stufen-Mitteilungen gelöschter oder neu gestarteter Abstinenz-Challenges blieben in iOS und kamen mit nie gezahlten Coins an („ein ganzer Monat rauchfrei“). Das Planen entfernt jetzt zuerst jede Abstinenz-Mitteilung, die keine laufende Challenge braucht (`AbstinenceNoticePlan`). Test: `plannedAbstinenceNoticesBelongOnlyToRunningChallenges`.
- **Level auf Home:** Die Begrüßung zeigt das Level mit dem Rangsymbol in der Stilfarbe, ohne Balken. Jeder Rang hat ein eigenes Symbol. Test: `everyRankHasItsOwnSymbol`.

### Rückmeldung des Eigentümers: Bereich Erfolge, eingebaute und eigene Meilensteine, ein Bonus je Schwierigkeit, manuelle Buchungen und Importe

- **Name:** Tab und Einstellungsbereich für Challenges, Meilensteine, Shop und Coins heißen jetzt „Erfolge“.
- **Vorschläge:** „Übernehmen“ und „Ablehnen“ stehen einzeilig unter dem Titel des Vorschlags.
- **Plus-Menü:** Challenge (Sport-Challenge, Sonstige Challenge), Meilenstein (Abstinenz, Sonstiger Meilenstein), Gruppe.
- **Eingebaute Meilensteine:** Erledigte Challenges, längste Streak, Trainings, Depotwert (mit Depot) und Schritte gesamt (mit Apple Health) entstehen von selbst, sobald ihre Daten da sind; sie lassen sich bearbeiten und ausblenden, nicht löschen. Schritte gesamt kommen aus einer Apple-Health-Summe seit 2000, zwischengespeichert in `lifify.appleHealthTotalSteps` (ein Cache, nicht im Backup).
- **Eigene Meilensteine:** Abstinenz wie bisher und „Sonstiger Meilenstein“ mit Name, Einheit, Stufen und einem Wert, den du in der Detailansicht von Hand änderst; die Stufen erfüllen sich dann selbst.
- **Schwierigkeit überall:** Jeder Meilenstein hat leicht, mittel oder schwer. Ein Faktor je Schwierigkeit (×1, ×1,5, ×2, änderbar unter Einstellungen › Erfolge › Meilenstein-Bonus) vervielfacht XP und Coins jeder Stufe, Abstinenz eingeschlossen. Die Abstinenz-Bonus-Tabelle je Stufe in den Einstellungen entfällt; Abstinenzstufen zahlen jetzt eine feste Basis (3 bis 700 Coins) mal Faktor, ein Monat bei mittel bringt also weiter 300 Coins. Das Meilenstein-Formular hat jetzt dieselben Teile wie das Abstinenz-Formular (Name, Schwierigkeit, Stufen).
- **Manuelle Buchungen:** Ein Bankimport füllt eine von Hand angelegte Buchung wie eine Mitteilungsbuchung (gleiches Konto, Betrag, Tag und Name oder IBAN): Titel und eigene Notizen bleiben, Notizen, IBAN, Datum und Fingerabdruck der Bank kommen dazu, und jede Zuordnung bleibt (`NoticeBookings.isManual`). Erzeugte Buchungen wie Startsalden bleiben außen vor.
- **Speicher:** Meilenstein-Leitern bekommen optionale Felder (ausgeblendet, Schwierigkeit, Name, Einheit, eigener Wert); früher gespeicherte Leitern lesen sich als mittel und sichtbar. Neue Einstellungsschlüssel `lifify.milestoneMultiplier.easy/medium/hard`, im Backup, sobald gesetzt; ohne sie gilt der Standard. Der alte Abstinenz-Faktor-Schlüssel bleibt lesbar, wird aber nicht mehr genutzt.
- Tests: `builtInsAppearWhenTheirDataExistsAndStayHidden`, `anOwnMilestoneFillsFromItsValueAndDifficultyScalesRewards`, `anImportFillsInABookingEnteredByHandAndKeepsItsTitle`, angepasste Abstinenz-XP- und Menü-Szenarien.

### Rückmeldung des Eigentümers: Neu aufgebaute Auszüge behalten Umbuchungen, Abstinenz-Formular wie Meilensteine

- **Trade-Republic-Neuaufbau:** Ein erneuter Auszug übertrug schon Zuordnungen, Splits, Pools, Rückerstattungen und Symbole auf die neu aufgebauten Buchungen. Eine Buchung, die zur Umbuchung geworden war (etwa eine PayPal-Lastschrift, gepaart mit einer PayPal-Zahlung), kam als Ausgabe zurück und hätte doppelt gezählt; sie bleibt jetzt eine Umbuchung mit ihren Konten (`ImportCarryOver.Kept` behält Art, Konten und Betrag). Keine Speicheränderung. Test: `aRebuiltStatementKeepsADebitThatBecameATransfer`.
- **Abstinenz-Formular:** Wie das Formular jedes anderen Meilensteins: oben Name, Symbol, Start und Coins pro Tag, dann die Schwierigkeit mit demselben Hinweis auf den Meilenstein-Bonus, dann die Stufen von 1 Stunde bis 1 Jahr mit ihren XP und Coins bei der gewählten Schwierigkeit.

### Rückmeldung des Eigentümers: Meilenstein-Bereiche, gleichmäßige Stufen, Schritte je Monat und Jahr, maßvolle Belohnungen

- **Bereiche:** Meilensteine stehen in einklappbaren Boxen Allgemein, Finanzen und Gesundheit (`MilestoneArea`); Abstinenz steht unter Gesundheit.
- **Gleichmäßige Stufen:** Das Depot steigt um 10.000 €, Schritte gesamt um 5 Millionen, ohne Ende (`MilestoneLadder.stepSize`); gespeicherte Leitern wechseln einmalig dorthin. Neue eingebaute „Schritte im Monat“ (150.000–500.000) und „Schritte im Jahr“ (1–5 Millionen) nutzen den besten Kalendermonat und das beste Jahr aus den Monatssummen von Apple Health, zwischengespeichert in `lifify.appleHealthBestMonthSteps` und `…BestYearSteps` (Caches, nicht im Backup).
- **Belohnungen gesenkt:** Der Eigentümer kam vor allem durch Schritt-Meilensteine auf Level 15. Feste Stufen bringen jetzt 50–1.500 XP, gleichmäßige 150 XP, mal Schwierigkeit; eingebaute Leitern zahlen ein Zwanzigstel als Coins. Abstinenz zahlt XP und Coins gleich (je 3–700, mal Schwierigkeit). Weil XP gezählt und nicht gespeichert werden, folgt das Level sofort und kann sinken; schon bezahlte Level werden nicht erneut bezahlt.
- **Gewichtung:** Ein eigener Meilenstein kann zu mehr XP, ausgeglichen oder mehr Coins neigen (`MilestoneFocus`).
- **Umschalter und Level:** Erfolge nutzt denselben Kapsel-Umschalter mit Symbolen wie Gesundheit (`CapsuleSwitch`, gemeinsam), ganz oben, die Level-Karte darunter. Home zeigt „Lvl“.
- **Speicher:** Leitern bekommen optional `stepSize` und `focusRaw`; ältere lesen sich ohne sie. Keine Schemaänderung.
- Tests: angepasste `ProgressionTests`, neu `stepsGroupByMonthAndYearAndKindsSitInAreas`.

### Rückmeldung des Eigentümers: Depot-Leiter in zwei Teilen, Wochenbonus, Erfolgsmitteilungen, Preiswarnung

- **Depot-Leiter:** Der Depot-Meilenstein steigt in 10.000-€-Stufen bis 100.000 €, danach in 50.000-€-Stufen bis 1 Million (feste Stufen statt endloser Schrittweite). Eine gespeicherte Depot-Leiter mit Schrittweite wechselt einmal in `MilestoneStore.ensureBuiltIns`; erreichte Stufen bleiben. Test: `anEndlessDepotLadderMovesToTheTwoPartLadder`.
- **Wochenbonus:** Jede Woche bringt ein Zehntel der Challenges, kaufmännisch gerundet und mindestens eine, doppelte XP. Die Wahl wird je Woche in der neuen Verknüpfungsart `weeklyBonus` gespeichert (Challenge-Backup), vergangene Wochen behalten ihre XP. Eine Karte unter der Level-Karte zeigt die Auswahl. Test: `aTenthOfTheChallengesEarnsDoubleXPEachWeek`.
- **Mitteilungen:** Neue Level, Ränge und Meilensteinstufen senden eine Mitteilung, die Erfolge öffnet (`ProgressionNotices`). Die erste Zählung sendet keine. Test: `aRankLevelAnnouncesTheRank`.
- **Preiswarnung:** Eine Fixkosten-Buchung über dem geplanten Betrag sendet je neuem Preis eine Mitteilung (`FixedCostPriceWatch`, Verknüpfungsart `priceIncreaseNotice` im Finanz-Backup). Läuft nach Bankimporten und Mitteilungen. Test: `aPricierFixedCostChargeWarnsOncePerNewPrice`.
- **Siri:** Die Level- und Depot-Kurzbefehle aus der Vorschlagsliste waren nicht gewünscht und sind nicht Teil der App.
- **Speicher:** Zwei neue Verknüpfungsarten, beim Lesen optional. Keine Schemaänderung, keine Migration.

### Rückmeldung des Eigentümers: Ein Widget in drei Größen

- **Was:** Die sechs Home-Bildschirm-Widgets (Tagesbudget, Heute, Coins, Depot, nächstes Training, Überblick) sind ein Widget „Lifify“ in klein, mittel und groß. Klein zeigt Level, Coins und den Budgetring; mittel dazu den Levelbalken und drei Challenges von heute; groß dazu das nächste Training, Schritte, sechs Challenges und das Depot. Sperrbildschirm-Widgets und Live Activity bleiben.
- **Warum:** Der Eigentümer wollte ein Widget je Größe mit dem Wichtigsten, was hineinpasst, statt eines Widgets je Thema.
- **Auswirkung:** Das Widget behält die Kennung des bisherigen Überblick-Widgets, ein platzierter großer Überblick bleibt also. Andere platzierte Widgets verschwinden und werden aus der Galerie neu hinzugefügt.
- **Speicher:** `WidgetSnapshot` bekommt ein optionales `level` (Level, Rangname und -symbol, Fortschritt). Schnappschüsse ohne es werden weiter gelesen. Keine Datenbankänderung. Test: `theSnapshotCarriesTheLevelAndOldSnapshotsStillRead`.

### Rückmeldung des Eigentümers: Wöchentliche automatische Sicherung in einen gewählten Ordner

- **Was:** Daten › Automatische Sicherung wählt einen Ordner (etwa in iCloud Drive). Öffnet man die App und ist die letzte automatische Sicherung mindestens sieben Tage alt, legt Lifify dort eine volle Sicherung `Lifify-Auto-JJJJ-MM-TT.json` ab (`AutoBackup`), außerdem sofort nach der Ordnerwahl. Die vier neuesten automatischen Dateien bleiben; andere Dateien im Ordner bleiben unberührt. „Jetzt sichern“ und „Ausschalten“ stehen auf derselben Seite; die Daten-Seite zeigt den letzten Lauf oder den letzten Fehler.
- **Warum:** Schutz vor Datenverlust, ohne ans Exportieren denken zu müssen. Ein kostenloses Entwickler-Team hat keine iCloud-Berechtigung, deshalb merkt sich die App ein Lesezeichen eines Ordners aus der Dateien-Auswahl; iOS lädt die Datei wie jede Datei in iCloud Drive hoch.
- **Gemeinsamer Code:** `BackupService.exportAll(context:scope:workoutSnapshot:)` liest alle Modelle für den manuellen und den automatischen Export; der manuelle Export nutzt ihn jetzt statt seiner eigenen Abrufliste.
- **Speicher:** Neue UserDefaults-Schlüssel `lifify.autoBackup.folder`, `.lastRun`, `.lastError`. Sie sind Gerätezustand (ein Lesezeichen gilt nur auf diesem Gerät) und gehören bewusst nicht ins Backup; ohne sie ist die Funktion aus, wie bisher. Keine Änderung an Datenbank oder Backup-Format. Tests: `AutoBackupTests` (fällig nach einer Woche, Aufräumen nur eigener Dateien, ein Lauf schreibt eine lesbare volle Sicherung).

### Rückmeldung des Eigentümers: Rebalancing gegen eine Zielaufteilung

- **Was:** Depot › Rebalancing legt je Position (je ISIN) einen Zielanteil fest. Lifify zeigt den heutigen Anteil, das Ziel und ab fünf Prozentpunkten Abweichung den Betrag, der zum Ausgleich gekauft oder verkauft werden müsste. Der Depot-Link zeigt, wie viele Positionen abweichen.
- **Warum:** Der Eigentümer wollte eine Zielaufteilung festlegen und Abweichungen sehen.
- **Auswirkung:** Reiner Hinweis; nichts wird gebucht oder gehandelt. Werte von heute, ohne Gebühren, Steuern und künftige Sparpläne. Die Logik liegt in `LififyFinance` (`Rebalancing`, `RebalanceRow`).
- **Speicher:** Neue Verknüpfungsart `rebalanceTarget` (Basispunkte je ISIN) im Finanz-Backup, beim Lesen optional. Keine Schemaänderung, keine Migration. Tests: `RebalancingTests` (Abweichungen, Toleranz, gleiche ISINs zusammengezählt, Backup hin und zurück).

### Rückmeldung des Eigentümers: Wochenbonus in der Level-Karte, Meilenstein-Ausschnitt, Trainingsverlauf verschachtelt

- **Wochenbonus:** Die Doppel-XP-Auswahl steht unten in der Level-Karte statt in einer eigenen Karte (`WeeklyBonusList`).
- **Meilenstein-Kacheln:** Eine Kachel zeigt zuerst die zuletzt erreichte Stufe, dann die nächsten fünf; Leitern mit bis zu sechs Stufen zeigen alle, am Ende die letzten sechs (`MilestoneWindow`). Vorher zeigte das Depot seine letzten sechs Stufen. Test: `aTileShowsTheLastReachedStepAndTheNextFive`.
- **Trainingsverlauf:** Der aufklappbare Verlauf ist eine Karte; jedes Training ist eine Kachel darin.
- Keine Speicheränderung.

### Rückmeldung des Eigentümers: Edelstein-Ränge, Schwierigkeit, XP aus Coins, neue Meilensteine, Verlauf

- **Ränge:** Bronze 1, Silber 5, Gold 10, Platin 25, Smaragd 50, Saphir 75, Rubin 100, Diamant 125–199, Legende 200, jeweils mit Stufen IV bis I (`ExperienceRank.tier`, `label`) und eigener Farbe. Warum: Der Eigentümer wollte Ränge wie in Spielen.
- **Schwierigkeit und XP:** Challenges bekommen eine Schwierigkeit (sehr leicht bis sehr schwer), die 5/10/25/50/100 Coins vorschlägt. XP = Basis-Coins × Faktor (0,4–0,9), Coins bleiben also über den XP; jeder weitere Haken einer wiederkehrenden Challenge bringt 2 % weniger XP, mindestens 30 % (`ExperienceRules`). Das ersetzt XP aus Minuten und Kategorie. XP werden aus allen Haken gezählt, das Level wird also neu berechnet; schon gezahlte Level-Coins bleiben. Kacheln zeigen die XP des nächsten Hakens; der Wochenbonus zeigt seine konkreten XP.
- **Meilensteine:** Notgroschen (heutiger Stand gewählter Konten, standardmäßig aller Girokonten; 1.000–25.000 €), eine Haken-Leiter je wiederkehrender Challenge (Schalter im Formular, standardmäßig an; 10–500) und auffrischende Leitern: Schritte im Monat und im Jahr zählen den laufenden Zeitraum, beginnen jeden Zeitraum neu und zahlen ein Fünftel. Vorher zählte der beste Zeitraum aller Zeiten, wodurch Stufen abgehakt waren, die der Eigentümer diesen Monat nicht gelaufen ist; diese alten Haken entfallen einmal (`stepsRefresh.v1`), schon gezahlte Coins bleiben. Eigene Meilensteine können monatlich neu beginnen.
- **Challenges-Tab:** Die Filter Aktiv/Abgeschlossen und Alle/Gruppen/Einzeln entfallen; alle Challenges und Gruppen stehen zusammen. Eine Uhr oben öffnet den Verlauf, dessen Kacheln wie Challenge-Karten aussehen.
- **Speicher:** Neue Verknüpfungsart `challengeDifficulty` (Challenge-Backup); `MilestoneLadder` bekommt optionale `refreshes`, `challengeID`, `accountIDs`, `ownValuePeriod`; erreichte Stufen auffrischender Leitern tragen ihren Zeitraum. Neue UserDefaults-Caches `lifify.appleHealthMonthSteps`, `…YearSteps`, `…PeriodStepsDate` (Caches, nicht im Backup). Keine Schemaänderung. Tests: `xpFollowCoinsAndDifficultyAndFallForRepeats`, `refreshingStepsStartAgainEachMonthAndPayAFifth`, `anEmergencyFundCountsChosenAccountsAndAChallengeLadderCountsItsChecks`, angepasste Rang-Tests.

### Rückmeldung des Eigentümers: Kalender, Home, spätere Coins, Wallet leeren, Profil

- **Vergangene Tage:** Kalender und Home zeigen an einem vergangenen Tag nur erledigte Challenges (`ChallengeService.agenda`). Warum: Ein verpasster GYM-Tag stand weiter da, als wäre er offen. Heute und künftige Tage bleiben wie bisher.
- **Tageskarten:** Challenge-Zeilen nutzen eine gemeinsame Ansicht (`AgendaChallengeRow`) mit festen Spalten für Symbol, Coins und Streak, ohne Abhakkreis. Termine nutzen dieselbe Symbolbreite und dieselben Abstände. Auswirkung: Home und Kalender sind gleich ausgerichtet; abgehakt wird im Kalender weiter per Tipp auf die Zeile.
- **Home-Aktivität:** Schritte und Trainings haben dieselbe Überschrift; die Monatsansicht blendet die Trainingsliste aus.
- **Spätere Coins:** Haken buchen ihre Coins mit dem Datum des Hakens statt mit jetzt, ein nachgetragenes Training zeigt seine Coins also an seinem Tag. Schon gebuchte Coins behalten ihr Datum.
- **Entwicklermodus:** „Wallet leeren“ löscht nach Rückfrage alle Coin-Buchungen (`WalletReset`). Haken, Käufe, Level und Meilensteine bleiben und werden nicht erneut ausgezahlt.
- **Profil:** Die Nutzereinstellungen sind ein Profil mit großem Foto, Name, Rang mit Stufe und Level, Statistik-Raster und den Gruppen Persönlich und Körper (`UserSettingsView.swift`).
- **Speicher:** keine neuen Felder oder Schlüssel. Tests: `pastDaysOnlyShowDoneChallengesWhileTodayShowsAllDue`, `aLateCheckOffBooksItsCoinsOnItsOwnDay`, `clearingTheWalletRemovesBookingsButKeepsCheckOffs`.

### Rückmeldung des Eigentümers: Training an einem freien Tag, Daily Quests, verblasste erledigte Zeilen, Rebalancing-Hilfe, einfacheres Formular

- **Fehler, Training an einem freien Tag:** Ein Training an einem Tag, für den seine Challenge nicht geplant war (Samstag bei einer GYM-Challenge an Wochentagen), wurde abgehakt und für die Woche gezählt, aber die Tagesliste zeigte nur geplante Challenges, es wirkte also fehlend. `ChallengeService.agenda` zeigt jetzt auch an dem Tag erledigte Challenges. Streaks waren nicht betroffen: Wochenquoten zählen jeden Haken der Woche.
- **Home:** Jede Zeile nennt ihre Wiederholung (`RecurrenceText`); tägliche Challenges stehen in einer Kachel „Daily Quests“ unter den übrigen (Tag und Woche); erledigte Zeilen von heute und später sind verblasst; die Schrittzahl steht in der Zeile ihrer Überschrift.
- **Rebalancing:** Die 0 überall waren die leeren Zielfelder, kein Fehler. Zeilen zeigen jetzt heutigen Anteil und Wert, ein Hinweis erklärt die Seite, und „Heutige Aufteilung als Ziel übernehmen“ füllt die Felder mit genau 100 % (`Rebalancing.currentSplit`).
- **Challenges:** Der Verlauf wandert aus der Werkzeugleiste in eine Link-Kachel unter dem Level-Balken (`LinkTileLabel`, gemeinsam mit den Depot-Links). Kacheln zeigen XP, Coins, Streak in dieser Reihenfolge, untereinander oder nebeneinander je nach Höhe des Texts. Das Formular zeigt oben nur das Wichtigste; der Rest liegt unter „Weitere Einstellungen“.
- **Speicher:** keine neuen Felder oder Schlüssel. Tests: `aCheckOffOnAnUnplannedDayStillShowsOnThatDay`, `recurrenceTextsNameTheDaysAndDailyChallengesBecomeQuests`, `todaysSplitAddsUpToExactlyOneHundredPercent`.

### Rückmeldung des Eigentümers: Eingeklappte Tageskachel, vollständige Verlaufskacheln, Belohnungs-Layout repariert

- **Tageskachel:** Aus „Daily Quests“ wird „Täglich“ mit Erledigt-Zähler, standardmäßig eingeklappt (`DailyChallengeTile`).
- **Verlauf:** Kacheln zeigen dieselben Zeilen wie Challenge-Kacheln: Wiederholung, Terminverknüpfung sowie XP, Coins und Streak dieses Hakens. Neu `ExperienceRules.paidXP` liefert die XP eines vergangenen Hakens, mit Abfall bei Wiederholung und Wochen-Doppel.
- **Fehler, abgeschnittene Belohnungen:** Seit der letzten Änderung standen XP, Coins und Streak nebeneinander, sobald der Text weniger Zeilen hatte, und in halbbreiten Kacheln wurden sie gequetscht und abgeschnitten. Jetzt stehen sie nur nebeneinander, wenn die ganze Zeile in natürlicher Breite passt (`ViewThatFits`); sonst untereinander mit fester Breite, und der Text bricht um. Die Zeitplanzeile nennt außerdem die Wiederholung, etwa „Wöchentlich · Mo, Mi“.
- **Speicher:** keine Änderung. Test: `aPastCheckOffShowsTheXPItPaidWithTheFallForRepeats`.

### Rückmeldung des Eigentümers: Laufabzeichen, Trainings haken immer ab, Tageskachel im Kalender

- **Laufabzeichen:** 25 Abzeichen, benannt nach Orten und Wegen, die etwa so lang sind wie ihre Schritte (0,75 m je Schritt, `StepBadges`): 8 im Monat (Manhattan 30.000 bis Schottland 500.000), 8 im Jahr (Grand Canyon 500.000 bis Route 66 5 Millionen), 9 gesamt (USA von Küste zu Küste 5 Millionen bis zum Mond 512 Millionen). Die drei Schritt-Leitern nutzen genau diese Stufen; Schritte gesamt steigen nicht mehr endlos in 5-Millionen-Stufen. Warum: Der Eigentümer wollte Abzeichen statt nackter Zahlen und hat sie aus einer Liste gewählt.
- **Abzeichen bleiben:** Ein Abzeichen wird mit seinem ersten Tag gespeichert (`StepBadgeStore`) und bleibt, wenn Monat oder Jahr neu beginnen. Gesundheit › Schritte und die Profil-Statistik zeigen das höchste; ein Tipp öffnet alle nach Monat, Jahr und Gesamt, erreichte mit ihrem Tag. Meilenstein-Kacheln und ihre Mitteilungen nennen das Abzeichen.
- **Trainings:** Ein beendetes Training hakt seine verknüpfte Challenge immer ab, auch an einem Tag, für den sie nicht geplant ist, und ohne Termin (`WorkoutCalendarSync.apply`). Vorher nur an einem geplanten Tag oder mit verknüpftem Termin. Ein Haken über dem Wochensoll brachte schon volle Coins; das bleibt.
- **Kalender:** Die eingeklappte Kachel „Täglich“ steht jetzt auch auf jeder Tageskarte im Kalender.
- **Speicher:** neue Verknüpfungsart `stepBadges` im Challenge-Backup. Die Migration `stepBadges.v1` stellt gespeicherte Schritt-Leitern einmal auf die Abzeichen-Stufen um; erreichte Stufen und ihre XP bleiben. Tests: `aBadgeStaysWhenTheMonthStartsAgain`, `oldStepLaddersMoveOnceToTheBadgeSteps`, `badgesClimbInOrderAndNameTheStepLadders`, `earnedWalkingBadgesSurviveAChallengeBackup`, `aTrainingOnAnUnplannedDayStillChecksItsChallenge`.

### Rückmeldung des Eigentümers: Depotabzeichen, Medaillen, Lag nach Finanzen, klarere Einstellungstexte

- **Lag nach Finanzen:** `SavingsPlanFixedCosts.sync` hat jede Sparplan-Fixkost mit denselben Werten neu geschrieben und bei jedem Öffnen von Finanzen oder Depot gespeichert. Das Speichern hat zwei Sekunden später Widget-, Budgetwarnungs- und Mitteilungs-Aktualisierung geweckt und jede offene Liste neu gezeichnet; beim Tab-Wechsel wirkte das wie ein Hänger. Jetzt werden nur geänderte Werte geschrieben, gespeichert wird nur bei echter Änderung. Test: `aSavingsPlanSyncWithoutChangesLeavesTheStoreClean` zählt die Speichervorgänge.
- **Depotabzeichen:** 15 Stufen von 10.000 € bis 1 Million, jede etwas, das ungefähr so viel kostet (gebrauchter Kleinwagen, neuer Kleinwagen, ein Jahr Weltreise, Kompaktwagen, ein Jahresgehalt, Wohnmobil, Porsche 911, Segelyacht, Zwei-Zimmer-Wohnung, Lamborghini Huracán, Sportflugzeug, Einfamilienhaus, Ferrari, Privatinsel, Millionär). Warum: Der Eigentümer hat Favoriten gewählt und sinnvollere Abstände statt 28 gleicher Stufen gewünscht. Die Depot-Leiter hat jetzt genau diese Stufen.
- **Medaillen:** Jedes Abzeichen ist eine runde Medaille mit Symbol, nach dem Verdienen in der Stilfarbe gefüllt. Das Profil zeigt das höchste Lauf- und das höchste Depotabzeichen; beide öffnen alle Abzeichen.
- **Namen nur im Detail:** Meilenstein-Kacheln zeigen wieder Stufenwerte, das Detail einer Leiter zeigt Medaille und Namen über dem Wert. Das Sechser-Fenster der Kacheln war nie aus; die langen Namen brachen in mehrere Zeilen um und wirkten wie mehr.
- **Reihenfolge:** Gesundheit listet Trainings, Schritte gesamt, Monat, Jahr.
- **Aussehen:** Der Tab Gesundheit zeigt einen Läufer, Training eine Hantel. Im Verlauf füllt ein einzelner Haken eines Tages die Reihe; eine gemeinsame Ansicht `PairedCards` ersetzt vier Kopien des Zweier-Rasters. Auf Home beginnen die Überschriften von Schritten und Trainings an derselben Kante.
- **Texte:** Der Geburtstag wirbt nicht mehr mit Coins, sondern sagt, dass das Alter ins Kalorienziel einfließt; Körper erklärt, wie das Ziel entsteht. Die Finanz-Einstellungen zeigen kurze Hinweise direkt an ihren Schaltern statt langer Fußtexte.
- **Speicher:** Die Migration `depotBadges.v1` stellt eine gespeicherte Depot-Leiter einmal auf die Abzeichen-Stufen um und behält jede schon erreichte Stufe, damit XP und Level bleiben. Depotabzeichen brauchen keinen neuen Speicher: Sie lesen die erreichten Depotstufen. Test: `theDepotLadderFollowsItsBadgesAndKeepsReachedSteps`, dazu `healthLaddersReadTrainingsThenAllStepsThenMonthAndYear`.

### Rückmeldung des Eigentümers: Finanzen nur wenn offen, Abzeichen-Einblendung

- **Finanzen nur wenn offen:** Die Finanzansicht entsteht jetzt nur, solange ihr Tab gewählt ist. Vorher lebte sie hinter den anderen Tabs weiter und zeichnete ihre Abfragen über alle Buchungen bei jedem Speichern irgendwo in der App neu. Auswirkung: keine Hintergrundarbeit mehr durch Finanzen; offene Seite und Filter bleiben, die Zahlen laden beim Zurückkommen kurz neu. Nebenwirkung: Beim Zurückkehren erscheint wieder kurz der Ladezustand.
- **Abzeichen-Einblendung:** Ein Abzeichen, das bei offener App verdient wird, erscheint jetzt groß als Medaille mit Namen und Vergleich über der App; mehrere kommen nacheinander (`BadgeCelebration`). Es zählen nur erstmals verdiente Laufabzeichen und neu erreichte Depotstufen; eine Monatsleiter, die eine Stufe erneut erreicht, zeigt nichts. Die Systemmitteilung bleibt. Test: `newDepotAndWalkingBadgesQueueOneAfterTheOther`.
- **Speicher:** keiner; die Warteschlange lebt nur im Arbeitsspeicher.

### Rückmeldung des Eigentümers: Trade-Republic-Knock-outs, IPO-Zuteilung, Depotwert im laufenden Zeitraum

- **Knock-outs sind keine Aktienkäufe mehr:** Ein Knock-out, dessen Titel nur Richtung und Basispreis nennt („Short 116,4816 $“, „Long 25.408,5729 Pt.“), trägt die Logo-ISIN seines Basiswerts und wurde als Kauf und Verkauf dieser Aktie gebucht. Bei Anthropic standen so am 19.11. Kauf und Verkauf, die in Wahrheit ein Short-Knock-out waren. Jetzt gelten solche Titel wie Faktor-Optionsscheine als Derivat und bewegen nur Geld. Auswirkung: Die nächste Trade-Republic-Anmeldung baut die Buchungen ohne die falschen Anthropic-Trades neu auf.
- **IPO-Zuteilung ist der Kauf:** `IPO_SUBSCRIPTION_ALLOCATION` ist jetzt ein Handel zum Ausgabepreis mit Stückzahl. Die Anthropic-Aktie hat damit ihren Einstand (76,66 €) und der Verkauf am 4.12. (104,38 €) seinen Gewinn. Vorher war es nur eine Geldbuchung ohne Kaufposten.
- **Knock-outs werden bewertet:** Yahoo Finance hat keine Kurse für Knock-outs, daher standen sie bei 0 €. Die Kenndaten aus der Sitzung (Richtung, Basispreis, Bezugsverhältnis, Basiswert) werden je ISIN gespeichert, und das Produkt wird mit seinem inneren Wert aus dem Kurs des Basiswerts bewertet (Indexsymbole wie ^NDX für den Nasdaq 100). Nebenwirkung: Das kleine Aufgeld des Emittenten fehlt; Faktor-Zertifikate behalten ihren gespeicherten Kurs. Speicher: neue Verknüpfungsart `derivativeTerms`, eine Zeile der Verknüpfungstabelle, keine Schemaänderung, Teil des Finanz-Backups; Test `knockOutTermsSurviveAFinanceBackup`.
- **Laufender Zeitraum ohne künftige Sparplankäufe:** Im laufenden Zeitraum werden Depot, Gesamtvermögen und Anteilsdiagramm zum heutigen Tag bewertet. Geplante Sparplankäufe, die noch kommen, stehen weiter als Prognose in den Details einer Position, zählen aber nicht mehr mit. Künftige Zeiträume zählen weiter alle Prognosen.
- **Doku:** Der Überblick von 0.6.0 nennt die Rückmeldungsrunden; FINANCE, GENERAL und README beschreiben die neuen Regeln und die Tableiste.
- **Tests:** `DerivativeAndIPOTests` (Titelerkennung, Zuteilung, Bewertungsrechnung, Depot-Einlesen, Bewertungstag) und der Backup-Kreislauf; 456 Tests laufen grün.

### Rückmeldung des Eigentümers: Schnellerer Start

Gemessen im Simulator mit einer Kopie der Daten des Eigentümers (Debug-Build, je drei Kaltstarts, 20 Sekunden ab dem ersten Bildschirm). Main-Thread blockiert: vorher 19,4 s, nachher 2,4 s; längster Hänger: vorher 1,6 s, nachher 0,8 s; Kurse aktualisiert nach etwa 12 s statt 19 s.

- **Kursverlauf raus aus den UserDefaults:** Die Tageskurse aller Positionen lagen in einem UserDefaults-Eintrag von 10 MB. Jede Trade-Republic-Anmeldung legt die Positionen mit neuen Kennungen an, daher lagen 497 Verläufe für 33 Positionen vor. iOS liest die ganze Einstellungsdatei beim Start und schreibt sie bei jeder Einstellung neu. Jetzt hat jede Position eine eigene Datei unter `PriceHistory`, die erst bei Bedarf gelesen wird; Verläufe gelöschter Positionen entfernt der Start. Migration: `LegacyDataMigration.tidyPriceHistory` zieht den Eintrag einmal um und löscht ihn. Es ist ein Cache und bleibt außerhalb des Backups, das Backup-Format ändert sich also nicht. Tests: `theOldEntryMovesOnlyForExistingPositionsAndIsDeleted`, `historiesOfDeletedPositionsAreRemoved`.
- **Datumsschlüssel ohne Formatter:** `dayKey` und `monthKey` legten bei jedem Aufruf einen neuen `DateFormatter` an und werden für jede Buchung, jeden Kurs und jeden Haken gelesen. Sie nutzen jetzt Kalenderkomponenten mit demselben Ergebnis; `AppDate` behält seine Formatter. Test: `dayAndMonthKeysMatchTheFormerFormatterAcrossAYear`.
- **Kursumrechnung neben dem Main-Thread:** Die Umrechnung von fünf Jahren Tageskursen in Euro und das Dekodieren der Yahoo-Antworten liefen auf dem Main-Thread; ein Tag ohne eigenen Wechselkurs durchsuchte alle Kurse. Jetzt läuft das im Hintergrund und findet den Kurs per binärer Suche.
- **Home zeichnet weniger:** Die Budgetkarte rechnete das ganze Budget fünfmal pro Zeichnen, die Hinweise zweimal (jedes Mal mit dem Streak jeder Challenge) und die Buchungen des Zeitraums fünfmal, dabei den Zeitraum je Buchung neu. Budget und Hinweise werden jetzt je Datenstand behalten (`HomeBudget.cached`, `RenderMemo`), der Rest einmal pro Zeichnen berechnet. In `variableSpent` und im Challenge-Terminplan kommen die billigeren Prüfungen zuerst.
- **Startzeiten:** `LaunchTrace` schreibt die Marken und Main-Thread-Hänger jedes Starts nach `Library/Caches/launch-trace.log` auf dem Gerät, damit sich spätere Änderungen vergleichen lassen.
- **Nebenwirkungen:** keine im Verhalten. Der erste Start nach dem Update braucht einen Moment, um den Kursverlauf einmal umzuziehen.
- **Kurse in einem Schritt eingetragen:** Der Kursabruf änderte jede Position, sobald ihr Kurs da war. Jede Änderung ließ die offene Home-Ansicht alle Abfragen neu laden (darunter 1.255 Buchungen) und neu zeichnen, einmal pro Position. Jetzt werden erst alle Kurse geladen und dann gemeinsam mit einem Speichern eingetragen. Auf dem iPhone war der Main-Thread in den 15 Sekunden nach dem Start vorher 6,5 s und nachher 1,3 s beschäftigt.
- **Alte Einstellung entfernt:** `workoutAPIKey`, der Schlüssel der früheren Übungs-API, die der lokale Katalog ersetzt hat, lag noch im Klartext in den Einstellungen. Der Start löscht ihn jetzt (`LegacyDataMigration.removeRetiredKeys`, Test `theRetiredExerciseKeyIsDeletedAtLaunch`).

### Rückmeldung des Eigentümers: Trophäe und Herz, Verlauf ohne Streak, keine Prognosen in vergangenen Zeiträumen, „Verbleibend“

- **Symbole:** Erfolge zeigt eine Trophäe statt der Zielscheibe, weil die Zielscheibe für Challenges und die Flagge für Meilensteine steht. Gesundheit zeigt ein Herz mit Pulslinie statt des Läufers; es ist als Vektorvorlage für die App gezeichnet (Asset `heartPulse`), weil das System kein solches Symbol hat, und nimmt wie die anderen die Stilfarbe an. Die Einstellungen nutzen dieselben Symbole für Erfolge (vorher eine Flamme) und Gesundheit (vorher ein gefülltes Herz).
- **Verlauf ohne Streak:** Erledigte Challenges im Verlauf zeigen keine Streak mehr. Neben einem alten Haken las sie sich wie die heutige Streak, die inzwischen abgelaufen oder gewachsen sein kann. XP und Coins dieses Hakens bleiben.
- **Keine Prognosen in vergangenen Zeiträumen:** Ein Finanzzeitraum, der vor heute endete, hat keine Prognosen mehr; sein Prognosebereich entfällt, statt immer „keine Prognosen“ zu zeigen (`ForecastPeriod.isPast`, Test `onlyAPeriodThatEndedBeforeTodayIsPast`).
- **„Verbleibend“ statt „Offen“:** Budgetkarte, Ring und Aufschlüsselung auf Home sagen „Verbleibend“, damit der Betrag als noch verfügbares Budget gelesen wird und nicht als noch anstehende Kosten. Englisch bleibt „Remaining“ und „left“.
