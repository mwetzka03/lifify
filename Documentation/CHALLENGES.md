# Lifify – Challenges

[English](#english) · [Deutsch](#deutsch)

## English

### What you can do

- Challenges and groups with repeats, check-offs, streaks, freezes, and a
  growing coin multiplier. Categories: sport, abstinence, other, and your own.
- A calendar event is a time slot: challenges with minutes fill it, several
  one-time challenges can share it, and it moves to the real duration once all
  are checked.
- A one-time challenge has a day only when "On a day" is on or an event is
  linked (the event's day counts; with a day chosen, that day's events are
  offered first). Without a day it waits on the challenge board and shows on
  no day of Home or the calendar, not even today; its Apple reminder has no
  due date. One-time challenges made before had the moment of their creation
  as day; on the first launch of 0.7.0 that stamp is cleared once when it lies
  within an hour of the creation and no event is linked (`OneTimeDay`).
- A tap on a challenge asks first: a small card names the coins and XP the
  check-off brings and the streak step (such as 3 → 4), or what taking it back
  removes. "Check off" (filled in the style color) books it, "Cancel" (grey)
  leaves everything as it was; "Take back" is red (`ChallengeFinish.preview`).
- Abstinence runs a timer, pays a third of its base coins and 10 XP each
  clean day, and pays large bonuses at its time steps (4 to 840 coins and
  half as many XP, times the difficulty). The bonuses of the running run
  always follow today's step table and difficulty: on every settle-up Lifify
  sets each reached step's bonus booking to its current amount, so a new
  difficulty or a new table changes the booked coins in place, as their XP
  change too. Earlier runs stay as booked, since their relapse already took
  their coins back. A relapse starts the timer again, resets the
  steps, and takes back everything the run paid: its day and bonus coins,
  booked as one "Relapse" entry but at most down to a balance of zero, and its
  XP, which then no longer count (clean days before the new run's first day
  and steps of ended runs pay no XP).
- Automatic challenges: the calorie challenge follows the meals, and the step
  challenge follows Apple Health. Neither can be checked by hand.
- An abstinence can show what it saves: turned on in its form with the price
  of one unit (such as a pack), its name, and how long a unit lasted (hours,
  days, or weeks). The detail view shows the money saved in the running run
  and in total (earlier runs count up to their relapse), rounded down to the
  cent: a pack of 8 € for 2 days saves 40 € over 10 days. Nothing is booked;
  the setting is stored per challenge and goes into the backup.
- A reward shop and a wallet. Each wallet line names its kind and symbol
  before a colon: Milestone, Abstinence, Challenge, Level up, Shop, Birthday,
  or Other, such as "Abstinence: cigarettes · 24 hours (bonus)". The wallet lists bookings newest first; ones of
  the same moment go from the highest level or step down. The wallet may go
  below zero; the shop is then locked. Rewards can be one-time or repeatable.
  A reward can be bought by time: its price counts per hour, and redeeming it
  asks for 5 minutes to 8 hours in 15-minute steps with a slider. The curve is
  linear (default), discount (from 2 h 90 %, from 4 h 80 %), or surcharge
  (from 2 h 125 %, from 4 h 150 %); `TimedRewardPricing` rounds up, at least
  1 coin.
- Buying a reward asks first, with a sheet that shows the price. A shop
  purchase can be given back by swiping it in Wallet > Transactions: the coins
  return, the purchase disappears, single-use rewards return to the shop, and
  an abstinence exception is removed. Earned coins and streak freezes cannot be
  given back.
- iPhone reminders appear as suggestions and become challenges only when you
  take them; their done state is written back.
- Up to four challenges can be pinned. Symbols can be chosen freely.
- Every challenge has a priority: low, medium, or high. It is set in the form
  directly below the difficulty, with an "i" that explains it. A challenge row
  starts its caption with the priority, then the repetition, then the days or
  time, and the minutes last, every part separated by " · ", for example "High
  · Weekly · Thu · 30 minutes"; a one-time challenge shows only its priority
  and, if set, its minutes. The XP a check-off pays is in "More settings".
  Within each section of the list (abstinence, sport, each separate own
  category, More) high stands first, then medium, then low; within one
  priority the titles go from A to Z. Pinned challenges stay on top above all
  sections. New challenges, and all challenges from before 0.7.1, are medium.
  The priority is stored on the challenge and goes into the challenge backup;
  a backup without it restores medium.

### Reminders list

- Challenges made in Lifify are also created as reminders in the Reminders app.
  New ones go into the list chosen under Settings, Calendar sync. Automatic
  means a list named To-Do, else the default list. Existing reminders stay in
  their list.

### Time slots and groups

- A challenge can have an estimated duration in minutes.
- A calendar event is a time slot. Challenges are assigned to it until its
  minutes are used up.
- Two or more challenges on one event form a group named "Event – Day".
  Groups can also be made and filled by hand.
- Sport and abstinence have no minutes and always take an event alone.
- Only one-time challenges can share an event. A recurring challenge may only
  take an empty event alone.
- When all challenges of an event are checked, the event moves to the real
  duration: the end is the last check, the start is the end minus the actual
  minutes. In the iOS calendar the old event is deleted and created anew.
- Past days can be checked afterward, also from the check-off card itself: its
  day line offers today, yesterday, or any earlier day (no limit back, never
  the future). A day that is already checked cannot be picked.
- The direct event link and the event's member list stay separate; only the
  direct link sets the streak target.

### Training and sport challenges

- A weekly challenge has a goal per week (form › "Goal per week"; link kind
  `weeklyTarget`, in the challenge backup). "Automatic" takes, with a linked
  calendar, the most linked events in one week (the direct link sets the
  goal), else the chosen weekdays.
  Check-offs on any day of the week count. A week below the goal spends a
  freeze, or without one sets the streak to 0 when the week ends; the open
  week already adds its check-offs. A first week that starts late, or a week
  with paused days, needs only the days left (`WeeklyTarget.quota`). The goal
  no longer comes from a past week's events, because past training events
  without a training are deleted, which left a missed week without a goal.
- A training plan, a challenge, and an event can be linked many-to-many.
  Several plans can hang on one recurring event; finishing one of them checks
  the challenge.
- After training, the event moves to the real training time, rounded to five
  minutes. Past training events without a matching training are deleted, also
  in the iOS calendar.
- A sport challenge with a linked training finishes only when the training
  ends, not by hand.
- A challenge linked to a calendar event reminds at the event start ("It's
  time"). A sport challenge reminds 15 minutes before the start instead, to
  the minute; if that minute falls into the quiet hours (by default 00:00 to
  06:00), the reminder comes the evening before at 20:00.

### Automatic challenges

- The calorie challenge counts a day when the confirmed meals fit the body
  goal. A day without meals does not spend a freeze. Details are in
  [HEALTH.md](HEALTH.md).
- The step challenge counts a day when Apple Health reports the step goal.
  Lifify reads the steps in the background and when it opens, and books
  reached days late if needed.
- Automatic challenges cannot be checked by hand, by Siri, or in a widget, and
  cannot be placed in a time slot.
- They cannot be deleted by hand either. Their switch in the settings turns
  them off and hides them; the delete entry points there instead. Deleting a
  group with its challenges keeps them and only takes them out of the group.

### Holiday and sick pauses

- Health › Training › Pause (at the bottom) stores pauses (reason holiday or
  sick, first and last day; `ChallengePauseStore`, model
  `StoredChallengePause`, schema version 7, in the challenge backup as
  `challengePause`).
- In a pause no streak breaks and no freeze is used: a paused day requires no
  check-off, calendar events on paused days do not count, and a period that
  asks for one check-off in a week, month, or year requires nothing once a
  pause touches it. Check-offs in a pause still count and pay coins as usual;
  missed days cost nothing, so no streak warning comes.
- The calorie challenge pauses too. Abstinence and the step challenge keep
  running as usual.

### Coins, streaks, and shop

- Each check pays the challenge's coins. A running streak raises a coin
  multiplier. A challenge starts with two freezes; a freeze covers one missing
  check-off so the streak survives. A period needs one freeze per missing
  check-off (three a week with one done needs two); with too few, none is
  spent and the streak falls to 0. Freezes can be bought without limit while
  the coins reach. At streak 0 with nothing done in the period, a
  missed day spends no freeze, because there is nothing to protect.
- A suggestion can be dismissed with "Dismiss"; it then stays hidden. The
  dismissal is part of the challenge backup.
- Automatic challenges (steps, calories) never become Apple reminders: the
  form hides the switch for them. Saving one with the switch on used to
  replace its mark, so a second challenge appeared; on launch Lifify gives
  the mark back to the original, moves the copy's check-offs to it, and
  deletes the copy (`AutomaticChallengeRepair`).
- Adopting a calendar series as a challenge opens the full challenge form, so
  coins, symbol, and duration can be set right away.
- Coins are pure gamification. The wallet may go below zero; the shop is then
  locked until the balance is back at zero or above. The automatic fast-food
  purchase books even while the shop is locked.
- The birthday pays 500 coins once a year.
- An abstinence can offer an exception in the shop (form › More › "Exception
  in the shop"). Lifify then keeps a reward "Exception: <title>" linked to it
  (link kind `abstinenceExceptionOffer`, in the challenge backup); buying it
  is stored on the abstinence as an exception and keeps the timer running.
  Price = the average step bonus of all steps reached in the running run at
  today's difficulty × (5 − 4 × (n − 1) / 9) for n reached steps, rounded to
  whole coins, but at least the bonuses of the first three steps, which is
  also the price before any step (`AbstinenceExceptionOffer.price`). The
  factor falls from 5 at one step to exactly 1 with all ten steps, so the
  price grows with the run without shooting up at the long steps. Example at
  medium: after 24 hours (6, 9, 18, 27, 45 coins) the average 21 × 3.22 = 68
  coins; with all ten steps the plain average, 218. It is updated as the run
  grows.
  Turning the switch off, or deleting the abstinence, removes the reward; a
  reward deleted in the shop turns the switch off.
- With the switch on, "At most" limits the exceptions per week or per month
  (link kind `abstinenceExceptionLimit`, in the challenge backup). A weekly
  limit starts again each Monday, a monthly one on the first of the month;
  10 per month does not reset after a week. When the span's exceptions are
  used, the shop shows the reward as used up and buying it does nothing.
  "Unlimited" (0) allows any number. The shop tile names the abstinence under
  an "Exception" tag and shows what is left, such as "2 of 3 left this week".
- Exceptions come only from this switch: the reward form has no abstinence
  picker any more. Rewards that were linked through that picker became the
  abstinence's kept offer once at launch (`AbstinenceExceptionOffer.adoptLegacyLinks`,
  marker `exceptionOffers.v7a`; first by title when several, and an
  abstinence that already keeps an offer leaves the extra reward linked as it
  was). Saving a reward never changes its link; deleting it clears the link.
- The shop has three parts. Streak freezes and exceptions (active rewards with
  an abstinence link) each have their own section, closed until a tap on the
  header with its chevron. All other rewards stay in the grid. A shop with
  only exceptions is not empty.
- A reward's colour is a two-colour gradient. The form lists title, symbol,
  colour, then description, buy by time, price, curve, redemption, and URL.
  The colour is stored in `colorHex` as `#RRGGBB,#RRGGBB` (`RewardColor`); the
  eight former single colours map to the gradient of the same place, another
  single colour becomes a gradient to a darker shade, and the old default
  `#C78335` still picks by the reward's id.

### Levels, ranks, and milestones

- **Difficulty and coins:** every challenge has a difficulty: very easy, easy,
  medium, hard, or very hard. It suggests 5, 10, 25, 50, or 100 coins; the
  coins stay editable. Challenges without a difficulty count as medium.
- **XP:** a check-off pays its base coins times the difficulty's factor (0.4,
  0.5, 0.6, 0.75, 0.9), so a challenge always pays more coins than XP. Each
  further check-off of a recurring challenge pays 2 % less XP, down to 30 %,
  while the coins keep rising with the streak. Each clean abstinence day pays
  10 XP; abstinence steps pay half as many XP as coins. XP are counted from all
  check-offs, so a change of coins or difficulty applies to the past and the
  level may change. The form shows the XP before saving; each tile shows the
  XP of its next check-off under the coins.
- **Levels:** up to level 50, level n needs 20 × (n − 1)^1.6 XP in all: level
  2 after 20 XP, level 5 after about 180, level 10 after 673, level 50 after
  10,124. From level 50 the exponent is 1.7, from 100 1.8, and from 150 1.9;
  each stretch continues from the threshold where it starts, so the curve has
  no jump and every level costs more than the one before
  (`LevelRules.segments`). Level 75 needs 25,294 XP, level 100 44,570,
  level 150 129,593, level 200 326,887. Each new level pays 2 coins per level. The level
  coins in the wallet always match the levels reached: amounts follow today's
  table, and if the level drops (XP are derived), the bookings of the lost
  levels go and pay again when reached again.
- **Ranks**, ordered by worth, each with its own symbol and color: Bronze
  (level 1), Silver (5), Gold (10), Platinum (25), Emerald (50), Sapphire (75),
  Ruby (100), Diamond (125–199), and Legend (200). Every rank but Legend has
  the tiers IV (lowest) to I over four even parts of its levels, such as
  Platinum IV 25–31 and Platinum I 44–49. A new rank pays 40 to 2,000 coins more.
  Home shows "Lvl" with the rank symbol in the rank's color.
- **Creating:** the plus at the top right offers Challenge (Sport challenge or
  Other challenge), Milestone (Abstinence or Other milestone), and Group.
  Reminder suggestions appear as a folded card at the top of a new challenge's
  form; "Accept" fills the form, "Dismiss" hides one for good. The buttons stay
  on one line below the title.
- **Challenges tab:** all challenges show at once, groups as one card with
  their members; there is no filter any more. A tap on the level card opens
  the **level page**: every rank from Bronze to Legend with its levels, each
  with its XP threshold, its coin reward, and the day it was reached. A
  reached level is a folded tile; opened, it lists what earned XP while it was
  the current level: challenges with how often they were checked, abstinence
  days and steps, and milestone steps, the most XP first
  (`ExperienceTimeline`; the XP total is the sum of the same events, so card
  and page always agree). An "i" next to each rank explains it. "History by
  day" at the top of the level page opens the finished challenges by day, as tiles like the
  challenge cards with the same lines: repetition, calendar link, and the XP
  and coins of that check-off (`ExperienceRules.paidXP`). The history shows
  no streak: next to an old check-off it would read like today's streak,
  which may have run out or grown since. A tile
  shows XP, then coins, then the streak; they sit side by side only when the
  whole line fits at its natural width, otherwise they stack on the right and
  the text wraps, so nothing is cut off in a half-width tile.
- **Form:** the top holds title, icon, recurrence (with weekdays), difficulty,
  priority, coins, and for a repeating challenge the streak switch. "More
  settings" holds the XP a check-off pays, description, start and end, "Add as
  milestone", category, duration and event, Reminders, group, and "Suggest for
  events".
- **Milestones:** a capsule switch at the top, like in Health, or a sideways
  swipe changes between "Challenges" and "Milestones"; the level card sits
  below it. Milestones fill
  themselves and are never checked off by hand. They sit in folding boxes by
  area: General (checked challenges, longest streak, own milestones, recurring
  challenges), Abstinence (each abstinence challenge's steps), Finance (depot
  value, emergency fund), and Health (trainings, total steps, steps in a
  month, steps in a year). A tile shows up
  to six steps: the last reached step first, then the next ones; near the end
  of a ladder the last six (`MilestoneWindow`). Built-in ladders exist when
  their data does and can be edited or hidden.
- **Steps of the ladders:** the depot and the three step ladders follow
  their badges below. The emergency fund counts today's balance of the
  chosen accounts (all checking accounts by default) with steps of 1,000,
  2,000, 5,000, 10,000, 15,000, 20,000, and 25,000 €. It also shows how many
  months of fixed and variable costs it covers, with a traffic light (rule in
  FINANCE.md, marks under Settings › Finance). A recurring challenge
  can keep its own ladder of check-offs (10, 25, 50, 100, 200, 365, 500); the
  switch "Add as milestone" in its form is on by default.
- **Walking badges:** every step of the step ladders is a badge named after a
  place or route about as long (0.75 m per step, `StepBadges`). In a month:
  Manhattan 30,000, Marathon 60,000, Mallorca 150,000, Berlin Wall Trail
  200,000, Tour du Mont Blanc 250,000, Crete 300,000, Sicily 400,000, Scotland
  500,000. In a year: Grand Canyon 500,000, Camino de Santiago 1 million,
  Alpine arc 1.5, Iceland's Ring Road 2, Norway 2.5, Great Barrier Reef 3,
  Danube 4, Route 66 5 million. In total: USA coast to coast 5, Mekong 7.5,
  Amazon 10, Great Wall 12.5, Andes 15, Australia's Highway 1 20, pole to pole
  25, around the Earth 53.4, and to the Moon 512 million. A badge is stored
  with its day once reached (model `StoredBadge`, in the challenge backup as link kind `stepBadges`) and
  stays when the month or year starts again. Ladders stored before move once
  to these steps (`stepBadges.v1`); reached steps stay. Health › Steps and
  the profile show the highest one and open all. A badge earned while the app
  is open also appears over the app as a large medal with its name; several
  come one after the other.
- **Depot badges:** each depot step is something that costs about as much
  (rough guide prices, `DepotBadges`): used small car 10,000 €, new small car
  20,000, a year around the world 30,000, compact car 40,000, a year's salary
  50,000, motorhome 75,000, Porsche 911 100,000, sailing yacht 150,000,
  two-room flat 200,000, Lamborghini Huracán 250,000, light aircraft 300,000,
  family house 400,000, Ferrari 500,000, private island 750,000, millionaire
  1,000,000. The depot ladder has exactly these 15 steps. A depot badge counts
  as earned with its reached step, which stays when the value falls; no extra
  storage. Ladders stored before move once (`depotBadges.v1`) and keep every
  step already reached, so no XP is lost. The profile shows the highest one.
- **Names only in detail:** the tiles on the board show the step values; the
  detail of a ladder shows each badge as a medal with its name over the
  value. Health lists trainings, then all steps, the month, and the year.
- **Refreshing ladders:** steps in a month count the running
  month, steps in a year the running year. They start again each
  period and pay a fifth of the normal reward each time. An own milestone can
  start again each month too; its value then counts from zero each month.
  Each step pays once per period: on every check a second booking of the
  same step and period goes, and a step with a reached mark carries today's
  reward (`MilestoneLedger`).
- **Milestone rewards:** modest and mostly XP. A fixed step pays 50, 100, 200,
  400, 800, then 1,500 XP, an even step 150 XP, each times the difficulty
  multiplier (Settings › Achievements › Rewards › Milestone bonus, ×1, ×1.5, ×2.5 by
  default); built-in ladders pay a twentieth of that in coins. Abstinence pays
  coins from 4 to 840 and half as many XP, times the multiplier. A step stays reached
  when the value falls. Steps reached before this feature count for XP but pay
  no coins.
- **Weekly bonus:** each week a tenth of the challenges earns double XP,
  rounded half up and at least one (3 challenges: 1, 15: 2, 20: 2, 25: 3).
  Archived, abstinence, and automatic challenges are not picked. The pick is
  stored when the week is first seen (`WeeklyBonus`), so past weeks keep their
  XP. The bottom of the level card shows this week's picks with their XP,
  such as "+30 instead of 15 XP".
- **Notices:** a new level, a new rank, and a new milestone step each send a
  notification; a tap opens Achievements. The first count after the feature
  sends none.

## Deutsch

### Was möglich ist

- Challenges und Gruppen mit Wiederholungen, Haken, Streaks, Freezes und einem
  wachsenden Coin-Multiplikator. Kategorien: Sport, Abstinenz, Sonstiges und
  eigene.
- Ein Kalendertermin ist ein Zeit-Slot: Challenges mit Minuten füllen ihn,
  mehrere einmalige Challenges können ihn teilen, und er rückt auf die echte
  Dauer, sobald alle abgehakt sind.
- Eine einmalige Challenge hat nur dann einen Tag, wenn „An einem Tag“ an ist
  oder ein Termin verknüpft ist (dann gilt dessen Tag; mit gewähltem Tag
  stehen die Termine dieses Tags oben in der Auswahl). Ohne Tag wartet sie in
  der Challenge-Liste und steht an keinem Tag auf Home oder im Kalender, auch
  nicht heute; ihre Apple-Erinnerung hat kein Fälligkeitsdatum. Früher
  angelegte einmalige Challenges hatten den Moment ihres Anlegens als Tag;
  beim ersten Start von 0.7.0 wird dieser Stempel einmal gelöscht, wenn er
  innerhalb einer Stunde nach dem Anlegen liegt und kein Termin verknüpft ist
  (`OneTimeDay`).
- Ein Tipp auf eine Challenge fragt erst nach: Eine kleine Karte nennt die
  Coins und XP des Hakens und den Streak-Schritt (etwa 3 → 4) oder, was das
  Zurücknehmen abzieht. „Abhaken“ (in der Stilfarbe gefüllt) bucht,
  „Abbrechen“ (grau) lässt alles, wie es war; „Zurücknehmen“ ist rot
  (`ChallengeFinish.preview`).
- Abstinenz läuft mit Timer, zahlt je abstinentem Tag ein Drittel ihrer
  Basis-Coins und 10 XP und an ihren Zeitstufen große Boni (4 bis 840
  Coins und halb so viele XP, mal Schwierigkeit). Die Boni des laufenden
  Laufs folgen immer der aktuellen Stufentabelle und Schwierigkeit: Bei jedem
  Abgleich setzt Lifify die Bonus-Buchung jeder erreichten Stufe auf ihren
  aktuellen Betrag, so dass eine neue Schwierigkeit oder eine neue Tabelle die
  gebuchten Coins an Ort und Stelle ändert, wie sich auch ihre XP ändern.
  Frühere Läufe bleiben, wie gebucht, weil ihr Rückfall ihre Coins schon
  zurückgenommen hat. Ein Rückfall startet den Timer neu, setzt
  die Stufen zurück und nimmt alles zurück, was der Lauf gezahlt hat: seine
  Tages- und Bonus-Coins, gebucht als ein Eintrag „Rückfall“, aber höchstens
  bis zu einem Guthaben von null, und seine XP, die danach nicht mehr zählen
  (abstinente Tage vor dem ersten Tag des neuen Laufs und Stufen beendeter
  Läufe bringen keine XP).
- Automatische Challenges: Die Kalorien-Challenge folgt den Mahlzeiten, die
  Schritt-Challenge Apple Health. Beide lassen sich nicht von Hand abhaken.
- Eine Abstinenz kann zeigen, was sie spart: eingeschaltet in ihrem Formular
  mit dem Preis einer Einheit (etwa einer Schachtel), ihrem Namen und wie
  lange eine Einheit gereicht hat (Stunden, Tage oder Wochen). Die
  Detailansicht zeigt das gesparte Geld im laufenden Lauf und insgesamt
  (frühere Läufe zählen bis zu ihrem Rückfall), auf den Cent abgerundet: Eine
  Schachtel für 8 € für 2 Tage spart in 10 Tagen 40 €. Gebucht wird nichts;
  die Einstellung liegt je Challenge und kommt ins Backup.
- Belohnungsshop und Wallet. Jede Wallet-Zeile nennt vor einem Doppelpunkt
  ihre Art mit Symbol: Meilenstein, Abstinenz, Challenge, Levelaufstieg,
  Shop, Geburtstag oder Sonstiges, etwa „Abstinenz: Zigaretten · 24 Stunden
  (Bonus)“. Das Wallet listet die neuesten Buchungen zuerst;
  gleichzeitige stehen vom höchsten Level oder der höchsten Stufe abwärts.
  Das Wallet darf ins Minus; dann ist der Shop gesperrt. Belohnungen sind einmalig oder mehrfach einlösbar.
  Eine Belohnung lässt sich nach Zeit kaufen: Ihr Preis gilt pro Stunde, und
  Einlösen fragt per Regler 5 Minuten bis 8 Stunden in 15-Minuten-Schritten
  ab. Der Verlauf ist linear (Standard), Rabatt (ab 2 h 90 %, ab 4 h 80 %)
  oder Aufschlag (ab 2 h 125 %, ab 4 h 150 %); `TimedRewardPricing` rundet
  auf, mindestens 1 Coin.
- Der Kauf einer Belohnung fragt zuerst, mit einem Fenster, das den Preis
  zeigt. Ein Shop-Kauf lässt sich in Wallet > Transaktionen per Wischen
  zurückgeben: Die Coins kommen zurück, der Kauf verschwindet, einmalige
  Belohnungen kehren in den Shop zurück, und eine Abstinenz-Ausnahme wird
  entfernt. Verdiente Coins und Streak-Freezes lassen sich nicht zurückgeben.
- iPhone-Erinnerungen erscheinen als Empfehlungen und werden erst durch
  Übernahme zu Challenges; ihr Erledigt-Status wird zurückgeschrieben.
- Bis zu vier Challenges lassen sich anheften. Symbole sind frei wählbar.
- Jede Challenge hat eine Priorität: Niedrig, Mittel oder Hoch. Gesetzt wird
  sie im Formular direkt unter der Schwierigkeit, mit einem „i“, das sie
  erklärt. Eine Zeile in der Challenge-Liste beginnt mit der Priorität, dann
  der Wiederholung, dann Tagen oder Uhrzeit, und die Minuten stehen zuletzt,
  alle Teile getrennt durch „ · “, z. B. „Hoch · Wöchentlich · Do · 30
  Minuten“; eine einmalige Challenge zeigt nur ihre Priorität und, falls
  gesetzt, ihre Minuten. Die XP, die ein Abhaken bringt, stehen unter „Weitere
  Einstellungen“. In jedem Abschnitt der Liste (Abstinenz, Sport, jede eigene
  separate Kategorie, Weitere) steht Hoch zuerst, dann Mittel, dann Niedrig;
  bei gleicher Priorität gehen die Titel von A bis Z. Angeheftete Challenges
  bleiben über allen Abschnitten oben. Neue Challenges und alle Challenges von
  vor 0.7.1 sind Mittel. Die Priorität ist an der Challenge gespeichert und
  kommt ins Challenge-Backup; ein Backup ohne sie stellt Mittel her.

### Erinnerungsliste

- In Lifify angelegte Challenges entstehen auch als Erinnerung in der
  Erinnerungen-App. Neue landen in der Liste, die unter Einstellungen,
  Kalender-Sync gewählt ist. Automatisch heißt: eine Liste namens To-Do, sonst
  die Standardliste. Bestehende Erinnerungen bleiben in ihrer Liste.

### Zeit-Slots und Gruppen

- Eine Challenge kann eine geschätzte Dauer in Minuten haben.
- Ein Kalendertermin ist ein Zeit-Slot. Ihm werden Challenges zugewiesen, bis
  seine Minuten aufgebraucht sind.
- Ab zwei Challenges an einem Termin entsteht eine Gruppe „Termin – Tag“.
  Gruppen lassen sich auch von Hand anlegen und füllen.
- Sport und Abstinenz haben keine Minuten und belegen einen Termin immer
  allein.
- Einen Termin teilen können sich nur einmalige Challenges. Eine
  wiederkehrende Challenge darf nur einen leeren Termin allein belegen.
- Sind alle Challenges eines Termins abgehakt, rückt der Termin auf die echte
  Dauer: Ende ist der letzte Haken, Start ist Ende minus Ist-Minuten. Im
  iOS-Kalender wird der alte Termin gelöscht und neu angelegt.
- Vergangene Tage sind nachträglich abhakbar, auch direkt in der Abhak-Karte:
  Die Tageszeile bietet heute, gestern oder jeden früheren Tag (ohne Grenze
  zurück, nie die Zukunft). Ein schon abgehakter Tag ist nicht wählbar.
- Direkte Terminverknüpfung und Mitgliederliste des Termins bleiben getrennt;
  nur die direkte Verknüpfung bestimmt das Streak-Soll.

### Training und Sport-Challenges

- Eine wöchentliche Challenge hat ein Ziel pro Woche (Formular › „Ziel pro
  Woche“; Verknüpfungsart `weeklyTarget`, im Challenge-Backup). „Automatisch“
  nimmt mit verknüpftem Kalender die meisten verknüpften Termine einer Woche
  (die direkte Verknüpfung bestimmt das Ziel), sonst die gewählten Wochentage. Haken an jedem Tag der Woche zählen. Eine
  Woche unter dem Ziel verbraucht einen Freeze oder setzt ohne Freeze die
  Streak am Wochenende auf 0; die laufende Woche zählt ihre Haken schon mit.
  Eine erste Woche, die spät beginnt, oder eine Woche mit Pausentagen braucht
  nur die verbleibenden Tage (`WeeklyTarget.quota`). Das Ziel kommt nicht mehr
  aus den Terminen einer vergangenen Woche, denn vergangene Trainingstermine
  ohne Training werden gelöscht, und eine verpasste Woche hatte dann kein Ziel.
- Trainingsplan, Challenge und Termin lassen sich n:m verknüpfen. An einem
  wiederkehrenden Termin können mehrere Pläne hängen; wird einer absolviert,
  ist die Challenge abgehakt.
- Nach dem Training rückt der Termin auf die echte Trainingszeit, auf fünf
  Minuten gerundet. Vergangene Trainingstermine ohne passendes Training werden
  gelöscht, auch im iOS-Kalender.
- Eine Sport-Challenge mit verknüpftem Training ist nur durch das Beenden des
  Trainings erledigt, nicht von Hand.
- Eine Challenge mit Kalendereintrag erinnert zum Beginn des Termins („Es
  ist soweit“). Eine Sport-Challenge erinnert stattdessen 15 Minuten vor dem
  Beginn, auf die Minute genau; fällt diese Minute in die Ruhezeit
  (standardmäßig 00:00 bis 06:00), kommt die Erinnerung am Vorabend um 20:00.

### Automatische Challenges

- Die Kalorien-Challenge zählt einen Tag, wenn die bestätigten Mahlzeiten zum
  Körperziel passen. Ein Tag ohne Mahlzeiten verbraucht keinen Freeze. Details
  stehen in [HEALTH.md](HEALTH.md).
- Die Schritt-Challenge zählt einen Tag, wenn Apple Health das Schrittziel
  meldet. Lifify liest die Schritte im Hintergrund und beim Öffnen und bucht
  erreichte Tage bei Bedarf nach.
- Automatische Challenges lassen sich weder von Hand, per Siri noch im Widget
  abhaken und nicht in einen Termin legen.
- Von Hand löschen lassen sie sich auch nicht. Ihr Schalter in den
  Einstellungen schaltet sie aus und blendet sie aus; der Löschen-Eintrag
  verweist dorthin. Wird eine Gruppe mitsamt Challenges gelöscht, bleiben sie
  und verlassen nur die Gruppe.

### Urlaubs- und Krankheitspausen

- Gesundheit › Training › Pause (ganz unten) speichert Pausen (Grund Urlaub
  oder krank, erster und letzter Tag; `ChallengePauseStore`, Modell
  `StoredChallengePause`, Schema-Version 7, im Challenge-Backup als
  `challengePause`).
- In einer Pause reißt kein Streak und kein Freeze wird verbraucht: Ein
  pausierter Tag verlangt keinen Haken, Kalendertermine an pausierten Tagen
  zählen nicht, und ein Zeitraum mit einem Pflicht-Haken pro Woche, Monat oder
  Jahr verlangt nichts, sobald eine Pause ihn berührt. Haken in einer Pause
  zählen und bringen Coins wie sonst; verpasste Tage kosten nichts, eine
  Streak-Warnung kommt also nicht.
- Die Kalorien-Challenge pausiert ebenfalls. Abstinenz und Schritt-Challenge
  laufen normal weiter.

### Coins, Streaks und Shop

- Jeder Haken zahlt die Coins der Challenge. Ein laufender Streak erhöht einen
  Coin-Multiplikator. Eine Challenge startet mit zwei Freezes; ein Freeze deckt
  einen fehlenden Haken, damit der Streak hält. Ein Zeitraum braucht je
  fehlendem Haken einen Freeze (drei pro Woche, einer erledigt: zwei); reichen
  sie nicht, wird keiner verbraucht und der Streak fällt auf 0. Freezes lassen
  sich ohne Grenze kaufen, solange die Coins reichen. Bei Streak 0 ohne Fortschritt
  im Zeitraum verbraucht ein verpasster Tag keinen Freeze, weil nichts zu
  schützen ist.
- Ein Vorschlag lässt sich mit „Ablehnen“ ausblenden und bleibt ausgeblendet.
  Die Ablehnung gehört zum Challenge-Backup.
- Automatische Challenges (Schritte, Kalorien) werden nie zu Apple-Erinnerungen:
  Das Formular blendet den Schalter für sie aus. Speichern mit eingeschaltetem
  Schalter ersetzte früher ihre Kennung, und eine zweite Challenge entstand;
  beim Start gibt Lifify die Kennung dem Original zurück, verschiebt die Haken
  der Kopie dorthin und löscht die Kopie (`AutomaticChallengeRepair`).
- Wird eine Kalenderserie als Challenge übernommen, öffnet sich das volle
  Challenge-Formular, damit Coins, Symbol und Dauer gleich gesetzt werden.
- Coins sind reine Gamification. Das Wallet darf ins Minus; dann ist der Shop
  gesperrt, bis es wieder bei null oder darüber liegt. Der automatische
  Fast-Food-Kauf bucht auch bei gesperrtem Shop.
- Der Geburtstag zahlt einmal im Jahr 500 Coins.
- Eine Abstinenz kann eine Ausnahme im Shop anbieten (Formular › Weitere ›
  „Ausnahme im Shop“). Lifify führt dann eine verknüpfte Belohnung „Ausnahme:
  <Titel>“ (Verknüpfungsart `abstinenceExceptionOffer`, im Challenge-Backup);
  ihr Kauf wird unter der Abstinenz als Ausnahme gespeichert, der Timer läuft
  weiter. Preis = der durchschnittliche Stufenbonus aller im laufenden Lauf
  geschafften Stufen bei heutiger Schwierigkeit × (5 − 4 × (n − 1) / 9) bei
  n geschafften Stufen, gerundet auf ganze Coins, mindestens aber die Boni der
  ersten drei Stufen; das ist auch der Preis vor der ersten Stufe
  (`AbstinenceExceptionOffer.price`). Der Faktor fällt von 5 bei einer Stufe
  auf genau 1 bei allen zehn Stufen, so wächst der Preis mit dem Lauf, ohne
  bei den langen Stufen hochzuschießen. Beispiel bei mittel: nach 24 Stunden
  (6, 9, 18, 27, 45 Coins) im Schnitt 21 × 3,22 = 68 Coins; mit allen zehn
  Stufen genau der Durchschnitt, 218. Er wächst mit dem Lauf mit. Ausschalten
  oder Löschen der Abstinenz entfernt die Belohnung; eine im Shop gelöschte
  Belohnung schaltet den Schalter aus.
- Mit eingeschaltetem Schalter begrenzt „Höchstens“ die Ausnahmen pro Woche
  oder pro Monat (Verknüpfungsart `abstinenceExceptionLimit`, im
  Challenge-Backup). Eine Wochengrenze beginnt jeden Montag neu, eine
  Monatsgrenze am Monatsersten; 10 pro Monat setzt sich nicht nach einer
  Woche zurück. Sind die Ausnahmen des Zeitraums verbraucht, zeigt der Shop
  die Belohnung als aufgebraucht, und ein Kauf bewirkt nichts. „Unbegrenzt“
  (0) erlaubt beliebig viele. Die Shop-Kachel nennt die Abstinenz unter einem
  Etikett „Ausnahme“ und zeigt, was übrig ist, etwa „Noch 2 von 3 diese
  Woche“.
- Ausnahmen entstehen nur über diesen Schalter: Das Belohnungsformular hat
  keine Abstinenz-Auswahl mehr. Belohnungen, die darüber verknüpft waren,
  wurden beim Start einmalig zum geführten Angebot der Abstinenz
  (`AbstinenceExceptionOffer.adoptLegacyLinks`, Marker `exceptionOffers.v7a`;
  bei mehreren die erste nach Titel; führt eine Abstinenz schon ein Angebot,
  bleibt die weitere Belohnung wie bisher verknüpft). Speichern ändert die
  Verknüpfung einer Belohnung nie; Löschen entfernt sie.
- Der Shop hat drei Teile. Streak-Freezes und Ausnahmen (aktive Belohnungen mit
  Abstinenz-Verknüpfung) haben je einen eigenen Abschnitt, geschlossen bis zum Tippen
  auf die Überschrift mit ihrem Pfeil. Alle anderen Belohnungen bleiben im
  Raster. Ein Shop nur mit Ausnahmen ist nicht leer.
- Die Farbe einer Belohnung ist ein Verlauf aus zwei Farben. Das Formular
  nennt Titel, Symbol, Farbe, dann Beschreibung, Kauf nach Zeit, Preis,
  Verlauf, Einlösung und URL. Die Farbe steht in `colorHex` als
  `#RRGGBB,#RRGGBB` (`RewardColor`); die acht früheren Einzelfarben ergeben
  den Verlauf an gleicher Stelle, eine andere Einzelfarbe einen Verlauf zu
  einem dunkleren Ton, und der alte Standard `#C78335` wählt weiter nach der ID
  der Belohnung.

### Level, Ränge und Meilensteine

- **Schwierigkeit und Coins:** Jede Challenge hat eine Schwierigkeit: sehr
  leicht, leicht, mittel, schwer oder sehr schwer. Sie schlägt 5, 10, 25, 50
  oder 100 Coins vor; die Coins bleiben änderbar. Challenges ohne
  Schwierigkeit zählen als mittel.
- **XP:** Ein Haken bringt seine Basis-Coins mal dem Faktor der Schwierigkeit
  (0,4, 0,5, 0,6, 0,75, 0,9), eine Challenge bringt also immer mehr Coins als
  XP. Jeder weitere Haken einer wiederkehrenden Challenge bringt 2 % weniger
  XP, bis 30 %, während die Coins mit der Streak weiter steigen. Jeder
  abstinente Tag bringt 10 XP; Abstinenzstufen zahlen halb so viele XP wie Coins. XP
  werden aus allen Haken gezählt, eine Änderung von Coins oder Schwierigkeit
  gilt also auch rückwirkend und das Level kann sich ändern. Das Formular zeigt
  die XP vor dem Speichern; jede Kachel zeigt unter den Coins die XP des
  nächsten Hakens.
- **Level:** Bis Level 50 braucht Level n insgesamt 20 × (n − 1)^1,6 XP:
  Level 2 nach 20 XP, Level 5 nach etwa 180, Level 10 nach 673, Level 50 nach
  10.124. Ab Level 50 ist der Exponent 1,7, ab 100 1,8 und ab 150 1,9; jeder
  Abschnitt setzt an der Schwelle an, wo er beginnt, die Kurve springt also
  nicht, und jedes Level kostet mehr als das vorige (`LevelRules.segments`).
  Level 75 braucht 25.294 XP, Level 100 44.570, Level 150 129.593, Level 200
  326.887. Jedes neue Level bringt 2 Coins je Level. Die
  Level-Coins im Wallet passen immer zu den erreichten Leveln: Die Beträge
  folgen der aktuellen Tabelle, und sinkt das Level (XP werden abgeleitet),
  entfallen die Buchungen der verlorenen Level und zahlen erneut, wenn sie
  wieder erreicht werden.
- **Ränge**, nach Wert geordnet, jeder mit eigenem Symbol und eigener Farbe:
  Bronze (Level 1), Silber (5), Gold (10), Platin (25), Smaragd (50), Saphir
  (75), Rubin (100), Diamant (125–199) und Legende (200). Jeder Rang außer
  Legende hat die Stufen IV (niedrigste) bis I über vier gleiche Teile seiner
  Level, etwa Platin IV 25–31 und Platin I 44–49. Ein neuer Rang bringt
  zusätzlich 40 bis 2.000 Coins. Home zeigt „Lvl“ mit dem Rangsymbol in der Rangfarbe.
- **Erstellen:** Das Plus oben rechts bietet Challenge (Sport-Challenge oder
  Sonstige Challenge), Meilenstein (Abstinenz oder Sonstiger Meilenstein) und
  Gruppe. Vorschläge aus Erinnerungen erscheinen als einklappbare Karte oben im
  Formular einer neuen Challenge; „Übernehmen“ füllt das Formular, „Ablehnen“
  blendet einen für immer aus. Die Knöpfe stehen einzeilig unter dem Titel.
- **Challenges-Tab:** Alle Challenges stehen zusammen, Gruppen als eine Karte
  mit ihren Mitgliedern; einen Filter gibt es nicht mehr. Ein Tipp auf die
  Level-Karte öffnet die **Level-Seite**: jeder Rang von Bronze bis Legende mit
  seinen Leveln, je mit XP-Schwelle, Coin-Belohnung und dem Tag, an dem es
  erreicht wurde. Ein erreichtes Level ist eine eingeklappte Kachel; geöffnet
  listet sie, was XP brachte, solange es das aktuelle Level war: Challenges
  mit Anzahl der Haken, Abstinenz-Tage und -Stufen sowie Meilenstein-Stufen,
  die meisten XP zuerst (`ExperienceTimeline`; die XP-Summe ist die Summe
  derselben Ereignisse, Karte und Seite stimmen also immer überein). Ein „i“
  neben jedem Rang erklärt ihn. „Verlauf nach Tagen“ oben auf der Level-Seite
  öffnet die erledigten Challenges nach Tag,
  als Kacheln wie die Challenge-Karten mit denselben Zeilen: Wiederholung,
  Terminverknüpfung sowie XP und Coins dieses Hakens
  (`ExperienceRules.paidXP`). Der Verlauf zeigt keine Streak: Neben einem
  alten Haken läse sie sich wie die heutige Streak, die inzwischen abgelaufen
  oder gewachsen sein kann. Eine Kachel zeigt XP, dann Coins, dann die
  Streak; nebeneinander nur, wenn die ganze Zeile in natürlicher Breite passt,
  sonst untereinander rechts, und der Text bricht um, damit in einer
  halbbreiten Kachel nichts abgeschnitten wird.
- **Formular:** Oben stehen Titel, Symbol, Wiederholung (mit Wochentagen),
  Schwierigkeit, Priorität, Coins und bei einer wiederkehrenden Challenge der
  Streak-Schalter. „Weitere Einstellungen“ enthält die XP, die ein Abhaken
  bringt, Beschreibung, Start und
  Ende, „Als Meilenstein anlegen“, Kategorie, Dauer und Termin, Erinnerungen,
  Gruppe und „Für Termine vorschlagen“.
- **Meilensteine:** Ein Kapsel-Umschalter oben, wie bei Gesundheit, oder ein
  Wischen zur Seite wechselt zwischen „Challenges“ und „Meilensteine“; die
  Level-Karte steht darunter.
  Meilensteine erfüllen sich selbst und werden nie von Hand abgehakt. Sie
  stehen in einklappbaren Boxen nach Bereich: Allgemein (erledigte Challenges,
  längste Streak, eigene Meilensteine, wiederkehrende Challenges), Abstinenz
  (die Stufen jeder Abstinenz-Challenge), Finanzen (Depotwert, Notgroschen) und
  Gesundheit (Trainings, Schritte gesamt, Schritte im Monat, Schritte im
  Jahr). Eine Kachel zeigt bis zu sechs
  Stufen: zuerst die zuletzt erreichte, dann die nächsten; am Ende einer Leiter
  die letzten sechs (`MilestoneWindow`). Eingebaute Leitern gibt es, sobald
  ihre Daten da sind, und sie lassen sich bearbeiten oder ausblenden.
- **Stufen der Leitern:** Das Depot und die drei Schritt-Leitern folgen ihren
  Abzeichen unten. Der Notgroschen zählt den heutigen Stand der gewählten
  Konten (standardmäßig alle Girokonten) mit Stufen von 1.000, 2.000, 5.000,
  10.000, 15.000, 20.000 und 25.000 €. Er zeigt auch, wie viele Monate fixer
  und variabler Kosten er deckt, mit Ampel (Regel in FINANCE.md, Schwellen
  unter Einstellungen › Finanzen). Eine wiederkehrende Challenge kann eine
  eigene Leiter ihrer Haken haben (10, 25, 50, 100, 200, 365, 500); der
  Schalter „Als Meilenstein anlegen“ im Formular ist standardmäßig an.
- **Laufabzeichen:** Jede Stufe der Schritt-Leitern ist ein Abzeichen, benannt
  nach einem etwa gleich langen Ort oder Weg (0,75 m je Schritt,
  `StepBadges`). Im Monat: Manhattan 30.000, Marathon 60.000, Mallorca
  150.000, Berliner Mauerweg 200.000, Tour du Mont Blanc 250.000, Kreta
  300.000, Sizilien 400.000, Schottland 500.000. Im Jahr: Grand Canyon
  500.000, Jakobsweg 1 Million, Alpenbogen 1,5, Island-Ringstraße 2, Norwegen
  2,5, Great Barrier Reef 3, Donau 4, Route 66 5 Millionen. Gesamt: USA von
  Küste zu Küste 5, Mekong 7,5, Amazonas 10, Chinesische Mauer 12,5, Anden 15,
  Australiens Highway 1 20, Nordpol – Südpol 25, einmal um die Erde 53,4 und
  bis zum Mond 512 Millionen. Ein Abzeichen wird mit seinem Tag gespeichert
  (Modell `StoredBadge`, im Challenge-Backup als Verknüpfungsart `stepBadges`) und bleibt, wenn Monat oder
  Jahr neu beginnen. Gespeicherte Leitern wechseln einmal auf diese Stufen
  (`stepBadges.v1`); erreichte Stufen bleiben. Gesundheit › Schritte und das
  Profil zeigen das höchste und öffnen alle. Ein Abzeichen, das bei offener
  App verdient wird, erscheint zusätzlich groß als Medaille mit Namen über der
  App; mehrere kommen nacheinander.
- **Depotabzeichen:** Jede Depotstufe ist etwas, das ungefähr so viel kostet
  (grobe Richtpreise, `DepotBadges`): gebrauchter Kleinwagen 10.000 €, neuer
  Kleinwagen 20.000, ein Jahr Weltreise 30.000, Kompaktwagen 40.000, ein
  Jahresgehalt 50.000, Wohnmobil 75.000, Porsche 911 100.000, Segelyacht
  150.000, Zwei-Zimmer-Wohnung 200.000, Lamborghini Huracán 250.000,
  Sportflugzeug 300.000, Einfamilienhaus 400.000, Ferrari 500.000, Privatinsel
  750.000, Millionär 1.000.000. Die Depot-Leiter hat genau diese 15 Stufen.
  Ein Depotabzeichen gilt mit seiner erreichten Stufe als verdient, die auch bei
  fallendem Wert bleibt; kein eigener Speicher. Gespeicherte Leitern wechseln
  einmal (`depotBadges.v1`) und behalten jede schon erreichte Stufe, damit
  keine XP verloren gehen. Das Profil zeigt das höchste.
- **Namen nur im Detail:** Die Kacheln der Übersicht zeigen die Stufenwerte;
  das Detail einer Leiter zeigt jedes Abzeichen als Medaille mit Namen über dem
  Wert. Gesundheit listet Trainings, dann Schritte gesamt, Monat und Jahr.
- **Auffrischende Leitern:** Schritte im Monat zählen den
  laufenden Monat, Schritte im Jahr das laufende Jahr. Sie
  beginnen jeden Zeitraum neu und zahlen jedes Mal ein Fünftel der normalen
  Belohnung. Auch ein eigener Meilenstein kann jeden Monat neu beginnen; sein
  Wert zählt dann jeden Monat ab null. Jede Stufe zahlt einmal je Zeitraum:
  Bei jeder Prüfung entfällt eine zweite Buchung derselben Stufe im selben
  Zeitraum, und eine Stufe mit Erreicht-Marke trägt die aktuelle Belohnung
  (`MilestoneLedger`).
- **Meilenstein-Belohnungen:** maßvoll und vor allem XP. Eine feste Stufe bringt
  50, 100, 200, 400, 800, dann 1.500 XP, eine gleichmäßige Stufe 150 XP, jeweils
  mal Schwierigkeitsfaktor (Einstellungen › Erfolge › Belohnungen › Meilenstein-Bonus,
  standard ×1, ×1,5, ×2,5); eingebaute Leitern zahlen ein Zwanzigstel davon als
  Coins. Abstinenz zahlt 4 bis 840 Coins und halb so viele XP, mal Faktor. Eine
  Stufe bleibt erreicht, wenn der Wert sinkt. Stufen von vor dieser Funktion
  zählen für XP, bringen aber keine Coins.
- **Wochenbonus:** Jede Woche bringt ein Zehntel der Challenges doppelte XP,
  kaufmännisch gerundet und mindestens eine (3 Challenges: 1, 15: 2, 20: 2,
  25: 3). Archivierte, Abstinenz- und automatische Challenges werden nicht
  gewählt. Die Wahl wird gespeichert, sobald die Woche zum ersten Mal gesehen
  wird (`WeeklyBonus`), vergangene Wochen behalten also ihre XP. Unten in der
  Level-Karte steht die Auswahl der Woche mit ihren XP, etwa „+30 statt 15 XP“.
- **Mitteilungen:** Ein neues Level, ein neuer Rang und eine neue
  Meilensteinstufe senden je eine Mitteilung; ein Tipp öffnet Erfolge. Die
  erste Zählung nach Einführung sendet keine.
