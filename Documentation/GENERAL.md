# Lifify – Overview, settings, and data

[English](#english) · [Deutsch](#deutsch)

## English

Lifify 0.7.2 is a local iPhone app for money, challenges, and health. It needs no account and no server. The areas are explained in [FINANCE.md](FINANCE.md), [CHALLENGES.md](CHALLENGES.md), and [HEALTH.md](HEALTH.md); what changed per version is in the CHANGES files in this folder.

### Home

- The tab bar holds Home, Finance, Achievements (a trophy), Health (a heart
  with a pulse line, drawn for the app), and Settings. Settings uses the same
  two symbols for its Achievements and Health entries. Finance is built only while its tab is open, so it does no work in
  the background.
- Home opens with the large title "Overview" and one tile: "Welcome back,
  <first name>" with the level, and the notices below it. Then two areas, each
  with its own small title and symbol: **Budget** (the budget card, tinted in
  the style's second colour) and **Calendar** (the Day / Week / Month picker,
  the week strip or month grid, the card of the selected day, then the steps,
  trainings, and bookings of that day).
- **Opening mode:** Settings > Appearance > Home view sets the mode Home opens
  in: Day, Week, or Month, default Week. Switching on Home does not change it.
- **Day mode:** swipe the day card for the previous or next day, with the same
  slide (with Reduce Motion it fades). A tap on the weekday and date title
  returns to today. The card shows the events and challenges of the day.
- **Week and month:** swipe the strip or the grid for the previous or next
  week or month. A tap selects a day; in month mode the card below opens the
  full calendar. The week strip is Monday-to-Sunday day pills with a dot under
  days that have entries; the month grid is a set of day tiles, a filled dot
  marking events and a hollow dot marking challenges.
- **Figures of the selected day:** the steps, workouts, and bookings below
  belong to the selected day in every mode. In month mode the steps also show
  the month total and the daily average (days with data; today is left out, as
  in the step statistics). Workouts come from calendar events with a linked
  plan and get a check once that plan was trained that day.
- Linked events can be checked off in the morning. Challenge rows show no
  calendar-link text, because the event rows already show the link.
- The budget card: a budget ring with the remaining budget of the period, the
  next payday, and the daily budget. A negative remaining budget is shown as
  negative. Tapping it opens the breakdown.
- **Import reminder after bank notices:** when Shortcuts books a Sparkasse or
  Trade Republic notice, the notices at the top of Home show one tile per
  account with the number of notices since the last import. For Trade Republic
  ("Trade Republic recognized") the tile opens the Trade Republic sign-in, for
  Sparkasse ("Import the statement") the statement import with the account
  already chosen. The x hides the tile until that account's next notice; a
  successful Trade Republic sync or statement import removes it by itself and
  starts the count again. PayPal asks nothing, as it has no import yet. The
  tile is an in-app notice, not a system notification, and can be turned off
  in Settings › Finance › Shortcuts and notices.

### Insights

- The profile shows links between areas from the last 90 finished days as
  short sentences (`Insights`, data from `InsightSources`): spending on
  training days against other days, fast food on the day after a day under
  5,000 steps against the day after a more active one, and energy and mood on
  training days.
- **Rule for enough data:** each side of a comparison needs at least 7 days,
  and the two values must differ by at least 10 % (for fast food: 10
  percentage points). Days before the first booking count as unknown, not as
  zero spending; days without steps or a rating are left out of those
  comparisons.
- The sentences describe the person's own data. They make no medical claim
  and say nothing about cause; the footer says so.

### Evening wrap-up

- From 8 pm until 3 am of the next morning Home shows the tile "Evening
  wrap-up ready · Start here" until the day is rated. After midnight the
  wrap-up is about the day before.
- A short flow in four steps, each one skippable: check off today's open
  challenges (the ones Siri may check too), check waiting assignments of
  imports and notices, see today's meals with a way to the nutrition board,
  and rate the day.
- The rating is mood and energy, each 1 (very low) to 5 (very high), one tap;
  tapping the chosen number again clears it (`DayRatingStore`, model
  `StoredDayRating`, schema version 9, in the full and Health backup as
  `dayRatings`). Only the insights use the values; there is no history screen.
- It starts from a card on Home from 20:00 until 03:00 of the next morning
  while the day has no rating, or from a daily notice at a chosen time
  (Settings › General › Notifications, off by default, 20:30; `EveningWrapUp`,
  keys `lifify.wrapUp.*` in the full backup). A notice time earlier than 20:00
  counts as 20:00, and the notice does not widen the window.

### Widgets, Siri, and notifications

- **Control Center (iOS 18 and newer):** three controls. *Start training*
  opens the next planned training from the widget snapshot, or the training
  board without one. *Log a meal* opens the nutrition board. *Remaining
  budget* shows the amount left in the period and opens Home; behind the
  Finance lock it says "Locked". On iOS 17 the controls do not appear. The
  controls only open the app; nothing is booked from the extension.
- **Widgets:** one Home Screen widget "Lifify" in three sizes, each showing
  what fits, most important first. Small: level with rank symbol, coins, and
  the day's budget ring with the amount per day. Medium: the budget ring beside
  the level with its progress bar, up to three of today's challenges (check off
  right in the widget; the check-off counts at once, with coins and streak),
  coins, and streak. Large: adds the next workout (a tap
  opens it), today's steps, up to six challenges, and the portfolio value with
  its change. Three Lock Screen widgets stay. Finance amounts stay hidden while
  the Finance lock is on, unless you allow them. The widgets carry a soft wash
  of the chosen style.
- **Loading:** a short start screen with the app name, and one loading
  animation without a box on every screen that loads: three rings in the style
  color turning at slightly different speeds.
- **Animations:** figures roll when they change, check-offs bounce with a
  light haptic, purchases pulse, a new level shows a short overlay, and the
  workout rest timer is a ring. All animations are short and respect Reduce
  Motion (fade or no movement).
- **Siri and Shortcuts:** check off a challenge, log a meal, ask for the
  remaining budget, and book a bank notice in the background. Triggers such as
  Wallet transactions, messages, or emails can run these. A booked Sparkasse or
  Trade Republic notice also brings the import reminder on Home (see Home).
- **Notifications:** a daily briefing per weekday, challenge reminders, streak
  warnings, abstinence milestones, new levels, ranks, and milestone steps,
  price rises of fixed costs, the last day to cancel a contract, budget alerts at 80 % and 100 % and for the
  daily budget, the calorie and step notes, and an optional note for the
  period review. They speak in one playful voice: short, warm, a little
  cheeky, one emoji, and always the fact that matters. The briefing title and
  the evening note of an open challenge rotate between several wordings by
  day (`NoticeVoice`), so the same notice stays the same when it is scheduled
  again.

- **When notices arrive:** all pending notices are planned together, one by
  one and evenly spaced, at most N per hour (default 2), mostly between 14:00
  and 22:00. Quiet hours (default 00:00 to 06:00, may cross midnight) and the
  hourly limit (1 to 4) are set in Settings > General > Notifications > "Quiet
  hours and pace". The morning briefing and the evening wrap-up are delivered
  exactly at the time you set, also inside the quiet hours. Open-challenge
  reminders still aim for 20:00 but spread around it. A sport challenge linked
  to an event reminds 15 minutes before the event. Reaction notices (level,
  milestone, price rise, budget alert, bonus) wait until the quiet hours end
  and do not count toward the hourly limit. The rest timer is not a
  notification: its tone is played by the app itself while a training is open
  (HEALTH.md, Rest sound).

### Settings and data

- Settings keep each area short and put the details on pages of their own:
  General (Appearance; App with Notifications, holding the daily briefing and
  the evening wrap-up, and the version; Development with developer mode), Finance (accounts, then Bank import and
  Trade Republic, Shortcuts and notices, Portfolio with fee, ETF data, rebalancing
  tolerance, returns, dividends and interest, Budget and alerts with the
  budget alert, emergency fund and period review, then the lock),
  Achievements (categories, calendar sync, Rewards with streak freeze, streak
  multiplier and milestone bonus), Health, and Data. Every link to a page
  has its symbol in a tinted circle, and the links of one level sit together
  in one table, like the first settings page. Every section has a title, and
  its explanation sits behind an "i" next to the title or at the end of the
  row it explains, never in a row of its own. The bubble splits its text
  into lines (what it does, its rule, an example) and sets a few key words
  bold.
- The look is playful rather than cool: rounded type throughout, cards with a
  faint wash and glow of the style color, and a third soft glow on the
  background. Tiles that start something (create a workout, the evening
  wrap-up, the meal plan, the depot and level links, badges) are action tiles:
  a gradient and outline in the style color, the symbol in a filled circle,
  and a springy press.
- Home notices (check off today, reward reminders, streak at risk, reached
  abstinence steps, the evening wrap-up) sit inside the welcome box, below
  the greeting and a line, under the heading "Notices" with their count, even
  when there is only one. Each is a tile tinted in the style color, stronger
  when it asks for something. "Streak at risk" names the challenges and is
  one button to the shop as a whole. Each notice has an x in the style color
  in its top right corner. A closed
  notice stays closed after a restart; one that returns each day (check-off,
  reward reminder, streak warning) is back the next day, reached steps stay
  closed (`NoticeDismissals`, link kind `dismissedNotice`, in the challenge
  backup; closings older than 60 days are dropped).
- Every text comes from the language files in LififyCore
  (`Resources/de.lproj` and `Resources/en.lproj`, one file per area: General,
  Finance, Challenges, Health) through `Strings` and `Localizer`; the language
  setting picks the folder, and the widgets get it from their snapshot.
  Another language is a new folder with the same keys.
- Language (German, English), appearance (system, light, dark), and style
  (Jade, Ocean, Amethyst, Bordeaux, Brass, Polar light, Sunset, Aurora, or random: one of them picked at each
  launch and kept until the app quits; widgets get the same pick).
- Profile (Settings › User settings): a large photo (tap for camera, library,
  or remove), the name edited in place, rank with tier and level, and a level
  bar. Below it a statistics grid (XP, coins, longest streak, trainings,
  check-offs, member since the first account) with the highest walking badge
  and the highest depot badge, each opening all its badges, then Personal
  (birthday; age goes into the calorie target, the birthday still pays 500
  coins) and Body (height, weight, sex, goal, with a short note on how they
  make the calorie target).
- Developer mode: a chosen current day, the Trade Republic sample, and "Clear
  wallet", which after a confirmation deletes all coin bookings so the balance
  is 0. Check-offs, purchases, levels, and milestones stay.
- Home and calendar: past days show only the challenges that were done, so a
  missed training does not stay in the history; today and later days show all
  due ones. A check-off on a day the challenge was not planned for, such as a
  training on a free Saturday, shows on that day too. Abstinence never shows
  there; it runs on its own timer. Done challenges of today
  and later days are faded. Each row names how it repeats, such as "Weekly ·
  Mon, Wed". In the day and week views and on every day of the calendar,
  challenges that repeat every day sit below the others in their own "Daily" tile with a done count, folded by
  default; open, it shows one small tile each. The
  step count stands on the line of its heading. Challenge rows have no check circle and share one layout of icon,
  title, coins, and streak. Steps and trainings share one heading style; the
  month view leaves out the training list. Coins of a check-off made later,
  such as an entered training, are booked on the check-off's day.
- Finance settings, top to bottom: accounts (tap to edit, swipe to delete,
  "Add account"), bank import, Trade Republic, shortcuts and notices, the
  portfolio, budget alerts, the emergency fund's traffic light, the period
  review notice, and the finance lock.
- Shortcuts and notices has the switch "Ask to import after notices" (on by
  default) for the import reminder on Home; its "i" explains the rule with an
  example. The switch goes into the finance backup once it is set.
- Backup as JSON for the whole app or one area (finance, challenges, health).
  Photos, exercise pictures, price caches, and keychain items are not included.
- Automatic backup (Data › Automatic backup): pick a folder once, such as one
  in iCloud Drive. When the app opens and the last automatic backup is a week
  old or older, Lifify writes a full backup "Lifify-Auto-YYYY-MM-DD.json"
  there. The four newest automatic files stay, older ones are removed; other
  files in the folder are never touched. The app has no iCloud entitlement, so
  it remembers the folder as a bookmark from the Files picker; iOS uploads the
  file like any file in iCloud Drive. Folder and last run stay on the device
  and are not part of a backup.
- Ultron (settings, logic in `Services/Ultron`; the page:
  the gear in the tab bar (no label) → "Settings" → "Data" → "Ultron", directly below
  "Automatic backup"):
  with a code (Keychain) and the folder `iCloud Drive/Lifify` (bookmark, like the
  automatic backup), Lifify writes the encrypted file `Lifify.box` when the app
  goes to the background and after a booking made without the app on screen (at
  most every 30 seconds). One switch per area decides what Ultron sees (18 areas,
  all off at first, in three groups with "All off" and no "All on"); "Ultron may enter" (off at first) decides whether Ultron may
  leave entries. Lifify reads `Eingang` when it opens: add, change, and delete a
  booking, add and check off a challenge, add and mark a shopping item, add and
  settle a debt. Each entry is opened with the code, checked (allowed, complete,
  record exists, not older than 30 days), carried out through the same code as
  the screens, and answered in `done`; the id is remembered for 60 days, so
  nothing is booked twice. A file that cannot be opened stays and is counted.
  Every entry leaves a notice "Entered by Ultron" (the last 20) at the top of the
  Ultron page; a new record can be taken back, and amounts stay hidden while the finance area is locked.
  Before code and folder are set the page shows only these two steps; afterwards
  status, notices, switches, and a page "Connection" (replace code, change folder,
  disconnect).
  Names become "Person n", IBANs and notes are left out, and abstinence titles
  are hidden. Folder, switches, dates, results, and the code are device state and
  not part of a backup.
- "Delete all data" keeps accounts and settings; "Reset app" removes them too
  and starts setup again.
- Side data of a deleted record goes with it: at launch and after every saved
  deletion, Lifify removes links whose record no longer exists, such as the
  difficulty or durations of a deleted challenge, the refund link of a deleted
  booking, or the reached steps of a removed milestone (`LinkCleanup`). Only
  links whose key names one kind of record are cleaned; icons, for example,
  stay. When the records cannot be read, nothing is removed.
- Setup asks for language, new or restore, name and birthday, period, main
  account, an optional bank file, an optional Trade Republic statement and
  sign-in. Closing the app during setup starts it again.
- A store that cannot be read is never moved away silently after setup; the
  app offers to restore a full backup.

### Privacy

- No account, telemetry, or ads. Data stays on the device.
- Each launch appends its timings (milestones since start and how long the
  main thread was blocked) to `Library/Caches/launch-trace.log`, so the start
  can be compared before and after a change. The file stays on the device,
  starts over from 100 KB, and is not part of a backup.
- External requests: Yahoo Finance (ISIN or symbol), Yummai (your nutrition diary, only with
  your key), Trade Republic (your sign-in), and the public ETF holdings files
  of Xtrackers, VanEck, and iShares (fund identifiers only), and Open Food
  Facts (only the scanned barcode). Ultron is no network call: the files go through
  the iCloud Drive folder you pick.
- Calendar, reminders, and Apple Health are used only after you allow them.
- The automatic backup writes only into the folder you pick. If it is in
  iCloud Drive, iOS uploads it to your iCloud; Lifify itself sends nothing.

## Deutsch

Lifify 0.7.2 ist eine lokale iPhone-App für Geld, Challenges und Gesundheit. Sie braucht kein Konto und keinen Server. Die Bereiche erklären [FINANCE.md](FINANCE.md), [CHALLENGES.md](CHALLENGES.md) und [HEALTH.md](HEALTH.md); was sich je Version geändert hat, steht in den CHANGES-Dateien in diesem Ordner.

### Home

- Die Tableiste enthält Home, Finanzen, Erfolge (eine Trophäe), Gesundheit
  (ein Herz mit Pulslinie, für die App gezeichnet) und Einstellungen. Die
  Einstellungen nutzen dieselben beiden Symbole für Erfolge und Gesundheit. Finanzen entsteht nur, solange sein Tab offen ist, und
  arbeitet daher nicht im Hintergrund.
- Home beginnt mit dem Titel „Übersicht“ und einer Kachel: „Willkommen zurück,
  <Vorname>“ mit dem Level, darunter die Mitteilungen. Danach zwei Bereiche
  mit eigener kleiner Überschrift und Symbol: **Budget** (die Budgetkarte, in
  der zweiten Farbe des Stils getönt) und **Kalender** (Auswahl Tag / Woche /
  Monat, Wochenleiste oder Monatsraster, die Karte des gewählten Tags, dann
  Schritte, Trainings und Buchungen dieses Tages).
- **Startansicht:** Einstellungen › Erscheinungsbild › Ansicht auf Home legt
  fest, in welchem Modus Home öffnet: Tag, Woche oder Monat, Standard Woche.
  Wechseln auf Home ändert ihn nicht.
- **Tagesansicht:** Die Karte wischen für den vorigen oder nächsten Tag, mit
  derselben Schiebe-Animation; mit „Bewegung reduzieren“ blendet sie nur ein.
  Ein Tipp auf den Wochentag und das Datum führt zu heute. Die Karte zeigt die
  Termine und Challenges des Tages.
- **Woche und Monat:** Streifen oder Raster wischen für die vorige oder
  nächste Woche bzw. den nächsten Monat. Ein Tipp wählt einen Tag; im
  Monatsmodus öffnet die Karte darunter den vollen Kalender. Die Wochenleiste
  zeigt Tages-Pillen von Montag bis Sonntag, unter Tagen mit Einträgen einen
  Punkt; das Monatsraster Tageskacheln, ein voller Punkt markiert Termine, ein
  hohler Challenges.
- **Werte des gewählten Tags:** Schritte, Trainings und Buchungen darunter
  gehören in jedem Modus zum gewählten Tag. Im Monatsmodus zeigen die Schritte
  zusätzlich Monatssumme und Tagesdurchschnitt (über Tage mit Daten; der
  heutige Tag bleibt außen vor, wie in der Schrittstatistik). Trainings kommen
  aus Kalenderterminen mit verknüpftem Plan und bekommen einen Haken, sobald
  dieser Plan an dem Tag trainiert wurde.
- Verknüpfte Termine lassen sich morgens abhaken. Die Challenge-Zeilen zeigen
  keinen Text zur Kalenderverknüpfung, weil die Termin-Zeilen sie schon
  zeigen.
- Die Budgetkarte: ein Budgetring mit dem Restbudget des Zeitraums, dem nächsten
  Gehalt und dem Tagesbudget. Ein negatives Restbudget wird negativ gezeigt. Ein
  Tipp öffnet die Aufschlüsselung.
- **Import-Hinweis nach Bankmitteilungen:** Bucht ein Kurzbefehl eine
  Mitteilung der Sparkasse oder von Trade Republic, zeigen die Hinweise oben
  auf Home je Konto eine Kachel mit der Zahl der Mitteilungen seit dem letzten
  Import. Bei Trade Republic („Trade Republic erkannt“) öffnet die Kachel die
  Anmeldung bei Trade Republic, bei der Sparkasse („Kontoauszug importieren“)
  den Kontoauszug-Import mit bereits gewähltem Konto. Das x blendet die Kachel
  bis zur nächsten Mitteilung dieses Kontos aus; ein erfolgreicher Abgleich mit
  Trade Republic oder Import des Auszugs entfernt sie von selbst und beginnt
  die Zählung neu. PayPal fragt nicht, weil es noch keinen Import gibt. Die
  Kachel ist ein Hinweis in der App, keine Systemmitteilung, und lässt sich
  unter Einstellungen › Finanzen › Kurzbefehle und Mitteilungen abschalten.

### Erkenntnisse

- Das Profil zeigt Zusammenhänge zwischen den Bereichen aus den letzten 90
  abgeschlossenen Tagen als kurze Sätze (`Insights`, Daten aus
  `InsightSources`): Ausgaben an Trainingstagen gegenüber anderen Tagen, Fast
  Food am Tag nach einem Tag unter 5.000 Schritten gegenüber dem Tag nach
  einem aktiveren, sowie Energie und Stimmung an Trainingstagen.
- **Regel für genug Daten:** Jede Seite eines Vergleichs braucht mindestens 7
  Tage, und die beiden Werte müssen sich um mindestens 10 % unterscheiden
  (bei Fast Food: 10 Prozentpunkte). Tage vor der ersten Buchung gelten als
  unbekannt, nicht als null Ausgaben; Tage ohne Schritte oder Bewertung
  fallen aus diesen Vergleichen heraus.
- Die Sätze beschreiben die eigenen Daten. Sie machen keine medizinische
  Aussage und nichts über Ursachen; die Fußzeile sagt das.

### Tagesabschluss

- Von 20 Uhr bis 3 Uhr des Folgetags zeigt Home die Kachel „Tagesabschluss
  verfügbar · Hier starten“, bis der Tag bewertet ist. Nach Mitternacht gilt der
  Tagesabschluss für den Vortag.
- Ein kurzer Ablauf in vier Schritten, jeder überspringbar: offene Challenges
  von heute abhaken (die, die auch Siri abhaken darf), wartende Zuordnungen
  aus Importen und Mitteilungen prüfen, die Mahlzeiten von heute sehen, mit
  einem Weg zur Ernährung, und den Tag bewerten.
- Die Bewertung ist Stimmung und Energie, je 1 (sehr niedrig) bis 5 (sehr
  hoch), ein Tipp; ein zweiter Tipp auf dieselbe Zahl löscht sie
  (`DayRatingStore`, Modell `StoredDayRating`, Schema-Version 9, im vollen und
  im Gesundheits-Backup als `dayRatings`). Nur die Erkenntnisse nutzen die
  Werte; eine Verlaufsansicht gibt es nicht.
- Er startet über eine Karte auf Home von 20 Uhr bis 3 Uhr des Folgetags,
  solange der Tag keine Bewertung hat, oder über eine tägliche Mitteilung zur
  gewählten Zeit (Einstellungen › Allgemein › Mitteilungen, standardmäßig aus,
  20:30; `EveningWrapUp`, Schlüssel `lifify.wrapUp.*` im vollen Backup). Eine
  Mitteilungszeit vor 20:00 zählt als 20:00; die Mitteilung erweitert das
  Fenster nicht.

### Widgets, Siri und Mitteilungen

- **Kontrollzentrum (ab iOS 18):** drei Steuerelemente. *Training starten*
  öffnet das nächste geplante Training aus dem Widget-Schnappschuss, ohne
  eines das Trainingsboard. *Mahlzeit eintragen* öffnet die Ernährung.
  *Restbudget* zeigt den Restbetrag des Zeitraums und öffnet Home; hinter der
  Finanzsperre steht „Gesperrt“. Unter iOS 17 erscheinen die Steuerelemente
  nicht. Sie öffnen nur die App; aus der Erweiterung wird nichts gebucht.
- **Widgets:** ein Home-Bildschirm-Widget „Lifify“ in drei Größen, jede zeigt,
  was hineinpasst, das Wichtigste zuerst. Klein: Level mit Rangsymbol, Coins
  und der Budgetring des Tages mit dem Betrag pro Tag. Mittel: der Budgetring
  neben dem Level mit Fortschrittsbalken, bis zu drei Challenges von heute
  (direkt im Widget abhakbar; der Haken zählt sofort, mit Coins und Streak),
  Coins und Streak. Groß: dazu das nächste
  Training (ein Tipp öffnet es), die Schritte von heute, bis zu sechs
  Challenges und der Depotwert mit Veränderung. Die drei Widgets für den
  Sperrbildschirm bleiben. Finanzbeträge bleiben bei aktiver Finanzsperre
  verborgen, außer du erlaubst sie. Die Widgets tragen einen leichten Verlauf
  im gewählten Stil.
- **Laden:** ein kurzer Startbildschirm mit dem App-Namen und eine
  Ladeanimation ohne Box auf jedem Bildschirm, der lädt: drei Ringe in der
  Stilfarbe, die sich unterschiedlich schnell drehen.
- **Animationen:** Zahlen rollen bei Änderung, Abhaken hüpft mit leichtem
  Haptik-Signal, Käufe pulsieren, ein neues Level zeigt kurz ein Overlay, und
  der Pausentimer im Training ist ein Ring. Alle Animationen sind kurz und
  beachten „Bewegung reduzieren“ (Überblendung oder keine Bewegung).
- **Siri und Kurzbefehle:** Challenge abhaken, Mahlzeit eintragen, Restbudget
  abfragen und eine Bankmitteilung im Hintergrund buchen. Auslöser wie
  Wallet-Zahlungen, Nachrichten oder E-Mails können das starten. Eine gebuchte
  Mitteilung der Sparkasse oder von Trade Republic bringt außerdem den
  Import-Hinweis auf Home (siehe Home).
- **Mitteilungen:** ein Tagesbriefing je Wochentag, Challenge-Erinnerungen,
  Streak-Warnungen, Abstinenz-Meilensteine, neue Level, Ränge und
  Meilensteinstufen, Preiserhöhungen von Fixkosten, der letzte Kündigungstag
  eines Vertrags, Budget-Warnungen bei 80 % und 100 %
  und fürs Tagesbudget, die Kalorien- und Schritt-Mitteilungen und optional
  eine Mitteilung zum Zeitraumsrückblick. Sie sprechen in einem verspielten
  Ton: kurz, warm, ein wenig frech, ein Emoji und immer das, was zählt. Der
  Titel des Briefings und der Abendstups einer offenen Challenge wechseln je
  Tag zwischen mehreren Fassungen (`NoticeVoice`); dieselbe Mitteilung bleibt
  gleich, wenn sie neu geplant wird.

- **Wann Mitteilungen kommen:** Alle offenen Mitteilungen werden gemeinsam
  geplant, einzeln und gleichmäßig verteilt, höchstens N pro Stunde (Standard
  2), meist zwischen 14:00 und 22:00. Ruhezeit (Standard 00:00 bis 06:00,
  auch über Mitternacht) und Stundengrenze (1 bis 4) stellst du unter
  Einstellungen > Allgemein > Mitteilungen > „Ruhezeit und Takt“ ein.
  Morgenbriefing und Abend-Rückblick kommen exakt zur eingestellten Zeit, auch
  in der Ruhezeit. Erinnerungen an offene Challenges zielen weiter auf 20:00,
  verteilen sich aber darum herum. Eine Sport-Challenge mit Kalendereintrag
  erinnert 15 Minuten vor dem Termin. Reaktions-Mitteilungen (Stufe,
  Meilenstein, Kursanstieg, Budget-Warnung, Bonus) warten bis zum Ende der
  Ruhezeit und zählen nicht zur Stundengrenze. Der Pausen-Timer ist keine
  Mitteilung: Seinen Ton spielt die App selbst, solange ein Training offen ist
  (HEALTH.md, Pausenton).

### Einstellungen und Daten

- Die Einstellungen halten jeden Bereich kurz und legen die Details auf eigene
  Seiten: Allgemein (Darstellung; App mit Mitteilungen, darin tägliches
  Briefing und Tagesabschluss, und der Version; Entwicklung mit dem
  Entwicklermodus), Finanzen (Konten, dann Bank-Import
  und Trade Republic, Kurzbefehle und Mitteilungen, Depot mit Gebühr, ETF-Daten,
  Rebalancing-Toleranz, Rendite, Dividenden und Zinsen, Budget und Hinweise mit
  Budgetwarnung, Notgroschen und Zeitraumsrückblick, dann die Sperre), Erfolge
  (Kategorien, Kalenderabgleich, Belohnungen mit Streak-Freeze,
  Streak-Multiplikator und Meilenstein-Bonus), Gesundheit und Daten. Jeder
  Link auf eine Seite hat sein Symbol in einem getönten Kreis, und die Links
  einer Ebene stehen zusammen in einer Tabelle wie auf der ersten
  Einstellungsseite. Jeder Abschnitt hat eine Überschrift, und seine Erklärung
  liegt hinter einem „i“ neben der Überschrift oder am Ende der Zeile, die es
  erklärt, nie in einer eigenen Zeile. Die Blase teilt ihren Text in Zeilen
  (was es tut, die Regel, ein Beispiel) und setzt einige Stichworte fett.
- Der Look ist verspielt statt kühl: runde Schrift überall, Karten mit einem
  leichten Schimmer und Schein in der Stilfarbe und ein dritter weicher
  Schein im Hintergrund. Kacheln, die etwas starten (Training anlegen,
  Tagesabschluss, Wochenplan, die Links im Depot und zur Level-Seite,
  Abzeichen), sind Aktionskacheln: Verlauf und Rand in der Stilfarbe, das
  Symbol in einem gefüllten Kreis und ein federnder Druck.
- Mitteilungen auf Home (heute abhaken, Belohnungs-Erinnerungen, Streak in
  Gefahr, erreichte Abstinenz-Stufen, der Tagesabschluss) stehen in der
  Willkommens-Box, unter der Begrüßung und einer Linie, unter der Überschrift
  „Mitteilungen“ mit ihrer Zahl, auch wenn es nur eine ist. Jede ist eine
  Kachel in der Stilfarbe, kräftiger, wenn sie etwas verlangt. „Streak in
  Gefahr“ nennt die Challenges und ist als Ganzes ein Knopf in den Shop.
  Jede Mitteilung hat oben rechts ein x in der Stilfarbe. Eine
  geschlossene Mitteilung bleibt auch nach einem Neustart zu; eine, die jeden
  Tag kommt (Abhaken, Belohnungs-Erinnerung, Streak-Warnung), ist am nächsten
  Tag wieder da, erreichte Stufen bleiben zu (`NoticeDismissals`,
  Verknüpfungsart `dismissedNotice`, im Challenge-Backup; Schließungen älter
  als 60 Tage entfallen).
- Jeder Text kommt aus den Sprachdateien in LififyCore (`Resources/de.lproj`
  und `Resources/en.lproj`, je Bereich eine Datei: General, Finance,
  Challenges, Health) über `Strings` und `Localizer`; die Spracheinstellung
  wählt den Ordner, die Widgets bekommen sie aus ihrem Schnappschuss. Eine
  weitere Sprache ist ein neuer Ordner mit denselben Schlüsseln.
- Sprache (Deutsch, Englisch), Erscheinungsbild (System, Hell, Dunkel) und Stil
  (Jade, Ozean, Amethyst, Bordeaux, Messing, Polarlicht, Sunset, Aurora oder Zufällig: einer davon, bei jedem
  Start gewählt und bis zum Beenden der App beibehalten; die Widgets bekommen
  dieselbe Wahl).
- Profil (Einstellungen › Nutzereinstellungen): ein großes Foto (Tippen für
  Kamera, Galerie oder Entfernen), der Name direkt änderbar, Rang mit Stufe und
  Level sowie ein Level-Balken. Darunter ein Statistik-Raster (XP, Coins,
  längste Streak, Trainings, Haken, dabei seit dem ersten Konto) mit dem
  höchsten Laufabzeichen und dem höchsten Depotabzeichen, die jeweils alle
  Abzeichen öffnen, dann Persönlich (Geburtstag; das Alter fließt ins
  Kalorienziel, der Geburtstag bringt weiter 500 Coins) und Körper (Größe,
  Gewicht, Geschlecht, Ziel, mit einem kurzen Hinweis, wie sie das
  Kalorienziel ergeben).
- Entwicklermodus: ein gewählter aktueller Tag, das Trade-Republic-Beispiel
  und „Wallet leeren“, das nach einer Rückfrage alle Coin-Buchungen löscht,
  sodass der Stand 0 ist. Haken, Käufe, Level und Meilensteine bleiben.
- Home und Kalender: Vergangene Tage zeigen nur erledigte Challenges, ein
  verpasstes Training bleibt also nicht im Verlauf stehen; heute und künftige
  Tage zeigen alle fälligen. Ein Haken an einem Tag, für den die Challenge
  nicht geplant war, etwa ein Training an einem freien Samstag, steht auch an
  diesem Tag. Abstinenz steht dort nie; sie läuft mit eigenem Timer.
  Erledigte Challenges von heute und künftigen Tagen sind
  verblasst. Jede Zeile nennt ihre Wiederholung, etwa „Wöchentlich · Mo, Mi“.
  In Tag und Woche und an jedem Tag im Kalender stehen täglich wiederkehrende Challenges unter den übrigen
  in einer eigenen Kachel „Täglich“ mit Erledigt-Zähler, standardmäßig
  eingeklappt; aufgeklappt zeigt sie jede als kleine Kachel. Die
  Schrittzahl steht in der Zeile ihrer Überschrift. Challenge-Zeilen haben keinen Abhakkreis und
  teilen ein Layout aus Symbol, Titel, Coins und Streak. Schritte und Trainings
  haben dieselbe Überschrift; die Monatsansicht lässt die Trainingsliste weg.
  Coins eines später gesetzten Hakens, etwa eines nachgetragenen Trainings,
  werden auf den Tag des Hakens gebucht.
- Finanz-Einstellungen von oben nach unten: Konten (Tippen bearbeitet,
  Wischen löscht, „Konto anlegen“), Bankimport, Trade Republic, Kurzbefehle und
  Mitteilungen, Depot, Budget-Warnungen, Ampel des Notgroschens, Mitteilung zum
  Zeitraumsrückblick, Finanzsperre.
- Kurzbefehle und Mitteilungen hat den Schalter „Nach Mitteilungen zum Import
  auffordern“ (standardmäßig an) für den Import-Hinweis auf Home; sein „i“
  erklärt die Regel mit einem Beispiel. Der Schalter kommt ins Finanz-Backup,
  sobald er gesetzt ist.
- Sicherung als JSON für die ganze App oder einen Bereich (Finanzen,
  Challenges, Gesundheit). Fotos, Übungsbilder, Kurs-Caches und Einträge im
  Schlüsselbund sind nicht enthalten.
- Automatische Sicherung (Daten › Automatische Sicherung): einmal einen Ordner
  wählen, etwa in iCloud Drive. Öffnet man die App und ist die letzte
  automatische Sicherung eine Woche oder älter, legt Lifify dort eine volle
  Sicherung „Lifify-Auto-JJJJ-MM-TT.json“ ab. Die vier neuesten automatischen
  Dateien bleiben, ältere werden entfernt; andere Dateien im Ordner bleiben
  unberührt. Die App hat keine iCloud-Berechtigung, sie merkt sich den Ordner
  deshalb als Lesezeichen aus der Dateien-Auswahl; iOS lädt die Datei wie jede
  Datei in iCloud Drive hoch. Ordner und letzter Lauf bleiben auf dem Gerät und
  gehören nicht zur Sicherung.
- Ultron (Einstellungen, Logik in `Services/Ultron`; die Seite:
  Zahnrad in der Tableiste (ohne Text) → „Einstellungen“ → „Daten“ → „Ultron“, direkt unter
  „Automatische Sicherung“): Mit einem Code (Schlüsselbund) und dem Ordner
  `iCloud Drive/Lifify`
  (Lesezeichen wie bei der automatischen Sicherung) schreibt Lifify die
  verschlüsselte Datei `Lifify.box`, wenn die App in den Hintergrund geht, und nach
  einer Buchung ohne sichtbare App (höchstens alle 30 Sekunden). Ein Schalter je
  Bereich bestimmt, was Ultron sieht (18 Bereiche in drei Gruppen mit „Alle aus“, ohne „Alle an“, zuerst alle aus); „Ultron darf
  eintragen“ (zuerst aus) bestimmt, ob Ultron Einträge hinterlassen darf. Lifify
  liest `Eingang`, wenn es sich öffnet: Buchung eintragen, ändern und löschen,
  Challenge anlegen und abhaken, Einkauf eintragen und markieren, Schuld eintragen
  und begleichen. Jeder Eintrag wird mit dem Code geöffnet, geprüft (erlaubt,
  vollständig, Datensatz vorhanden, nicht älter als 30 Tage), über denselben Code
  wie die Oberfläche ausgeführt und in `done` beantwortet; die id wird 60 Tage
  gemerkt, damit nichts doppelt gebucht wird. Eine Datei, die sich nicht öffnen
  lässt, bleibt liegen und wird gezählt. Jeder Eintrag hinterlässt einen Hinweis
  „Von Ultron eingetragen“ (die letzten 20), oben auf der Ultron-Seite; ein neuer Datensatz lässt sich
  zurücknehmen, und Beträge bleiben bei gesperrtem Finanzbereich verborgen. Namen
  werden zu „Person n“, IBANs und Notizen bleiben weg, Abstinenz-Titel sind
  verborgen. Ordner, Schalter, Daten, Ergebnisse und der Code sind Gerätezustand
  und gehören nicht zur Sicherung.
  Vor Code und Ordner zeigt die Seite nur diese zwei Schritte; danach Status,
  Hinweise, Schalter und eine Seite „Verbindung“ (Code ersetzen, Ordner ändern,
  Trennen).
- „Alle Daten löschen“ behält Konten und Einstellungen; „App zurücksetzen“
  entfernt auch diese und startet die Einrichtung neu.
- Nebendaten eines gelöschten Datensatzes gehen mit: Beim Start und nach jedem
  gespeicherten Löschen entfernt Lifify Verknüpfungen, deren Datensatz nicht
  mehr existiert, etwa Schwierigkeit oder Dauer einer gelöschten Challenge,
  die Erstattungs-Verknüpfung einer gelöschten Buchung oder die erreichten
  Stufen eines entfernten Meilensteins (`LinkCleanup`). Aufgeräumt werden nur
  Verknüpfungen, deren Schlüssel genau eine Art von Datensatz meint; Symbole
  zum Beispiel bleiben. Lassen sich die Datensätze nicht lesen, wird nichts
  entfernt.
- Die Einrichtung fragt Sprache, neu oder wiederherstellen, Name und Geburtstag,
  Zeitraum, Hauptkonto, eine optionale Bankdatei sowie optional
  Trade-Republic-Abrechnung und -Anmeldung ab. Wird die App dabei geschlossen,
  beginnt sie von vorn.
- Ein nicht lesbarer Datenspeicher wird nach der Einrichtung nie still
  verschoben; die App bietet an, eine Gesamtsicherung wiederherzustellen.

### Datenschutz

- Kein Konto, keine Telemetrie, keine Werbung. Die Daten bleiben auf dem Gerät.
- Jeder Start hängt seine Zeiten (Marken seit dem Start und wie lange der
  Main-Thread blockiert war) an `Library/Caches/launch-trace.log` an, damit sich
  der Start vor und nach einer Änderung vergleichen lässt. Die Datei bleibt auf
  dem Gerät, beginnt ab 100 KB neu und gehört nicht zum Backup.
- Externe Abrufe: Yahoo Finance (ISIN oder Symbol), Yummai (dein Ernährungs-Tagebuch, nur mit
  deinem Schlüssel), Trade Republic (deine Anmeldung) und die öffentlichen
  Bestandslisten von Xtrackers, VanEck und iShares (nur Fonds-Kennungen) sowie
  Open Food Facts (nur der gescannte Barcode). Ultron ist kein Netzabruf: Die Dateien
  laufen über den gewählten iCloud-Drive-Ordner.
- Kalender, Erinnerungen und Apple Health werden nur nach deiner Freigabe
  genutzt.
- Die automatische Sicherung schreibt nur in den gewählten Ordner. Liegt er in
  iCloud Drive, lädt iOS ihn in deine iCloud; Lifify selbst sendet nichts.
