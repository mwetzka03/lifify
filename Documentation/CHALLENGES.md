# Lifify – Challenges

[English](#english) · [Deutsch](#deutsch)

## English

### What you can do

- Challenges and groups with repeats, check-offs, streaks, freezes, and a
  growing coin multiplier. Categories: sport, abstinence, other, and your own.
- A calendar event is a time slot: challenges with minutes fill it, several
  one-time challenges can share it, and it moves to the real duration once all
  are checked.
- Abstinence runs a timer, pays coins each day, and pays bonuses at milestones.
- Automatic challenges: the calorie challenge follows the meals, and the step
  challenge follows Apple Health. Neither can be checked by hand.
- A reward shop and a wallet. The wallet may go below zero; the shop is then
  locked. Rewards can be one-time or repeatable.
- iPhone reminders appear as suggestions and become challenges only when you
  take them; their done state is written back.
- Up to four challenges can be pinned. Symbols can be chosen freely.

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
- Past days can be checked afterward.
- The direct event link and the event's member list stay separate; only the
  direct link sets the streak target.

### Training and sport challenges

- A training plan, a challenge, and an event can be linked many-to-many.
  Several plans can hang on one recurring event; finishing one of them checks
  the challenge.
- After training, the event moves to the real training time, rounded to five
  minutes. Past training events without a matching training are deleted, also
  in the iOS calendar.
- A sport challenge with a linked training finishes only when the training
  ends, not by hand.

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

### Coins, streaks, and shop

- Each check pays the challenge's coins. A running streak raises a coin
  multiplier. A challenge starts with two freezes; a freeze covers a missed
  day so the streak survives. At streak 0 with nothing done in the period, a
  missed day spends no freeze, because there is nothing to protect.
- A suggestion can be dismissed with "Dismiss"; it then stays hidden. The
  dismissal is part of the challenge backup.
- Adopting a calendar series as a challenge opens the full challenge form, so
  coins, symbol, and duration can be set right away.
- Coins are pure gamification. The wallet may go below zero; the shop is then
  locked until the balance is back at zero or above. The automatic fast-food
  purchase books even while the shop is locked.
- The birthday pays 500 coins once a year.

### Levels, ranks, and milestones

- **XP:** every check-off earns experience from the effort the challenge
  already describes: its planned minutes (10 to 120 XP), or else its category
  (sport 40, health 25, to-do 20, habit and other 15). The streak bonus of the
  coins applies on top (up to three times). Steps and calorie days earn 15 XP,
  each clean abstinence day 10 XP, and each abstinence bonus step of any run
  between 10 XP (1 hour) and 2,000 XP (1 year). XP never go down; they are
  counted from all check-offs, so the start includes the past.
- **Levels:** level n needs 20 × (n − 1)^1.6 XP in all: level 2 after 20 XP,
  level 5 after about 180, level 10 after about 680, level 50 after about
  10,100, level 100 after about 31,500. Each new level pays 5 coins per level.
- **Ranks** (each with its own symbol, from leaf to sparkles; Home shows the
  level and symbol next to the name): Neuling (level 1), Einsteiger (5), Fortgeschritten (10), Profi
  (25), Experte (50), Meister (100), and Legende (200); a new rank pays a bonus
  of 100 to 5,000 coins. Levels reached before this feature pay no coins.
- **Creating:** the plus at the top right offers Challenge (Sport challenge or
  Other challenge), Milestone (Abstinence or Other milestone), and Group.
  Reminder suggestions appear as a folded card at the top of a new challenge's
  form; "Accept" fills the form, "Dismiss" hides one for good. The buttons stay
  on one line below the title.
- **Milestones:** a capsule switch at the top, like in Health, changes between
  "Challenges" and "Milestones"; the level card sits below it. Milestones fill
  themselves and are never checked off by hand. They sit in folding boxes by
  area: General (checked challenges, longest streak, own milestones), Finance
  (depot value), and Health (trainings, total steps, steps in a month, steps in
  a year, abstinence). A tile shows up to six steps: the last reached step
  first, then the next ones; near the end of a ladder the last six
  (`MilestoneWindow`). Built-in ladders exist when their data does (depot only
  with a depot, steps only with Apple Health) and can be edited or hidden. The
  depot climbs in steps of 10,000 € up to 100,000 €, then in steps of 50,000 €
  up to 1 million; total steps climb in steps of 5 million without an end; the best month of steps has steps from 150,000 to 500,000,
  the best year from 1 to 5 million. Own milestones are "Abstinence" and "Other
  milestone" (name, unit, steps, a value changed by hand, and a weighting: more
  XP, balanced, or more coins).
- **Milestone rewards:** modest and mostly XP. A fixed step pays 50, 100, 200,
  400, 800, then 1,500 XP, an even step 150 XP, each times the difficulty
  multiplier (Settings › Achievements › Milestone bonus, ×1, ×1.5, ×2 by
  default); built-in ladders pay a twentieth of that in coins. Abstinence pays
  XP and coins evenly: 3 to 700 each, times the multiplier. A step stays reached
  when the value falls. Steps reached before this feature count for XP but pay
  no coins. Home shows "Lvl" with the rank symbol next to the name.
- **Weekly bonus:** each week a tenth of the challenges earns double XP,
  rounded half up and at least one (3 challenges: 1, 15: 2, 20: 2, 25: 3).
  Archived, abstinence, and automatic challenges are not picked. The pick is
  stored when the week is first seen (`WeeklyBonus`), so past weeks keep their
  XP. The bottom of the level card shows this week's picks.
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
- Abstinenz läuft mit Timer, zahlt täglich Coins und Boni an Meilensteinen.
- Automatische Challenges: Die Kalorien-Challenge folgt den Mahlzeiten, die
  Schritt-Challenge Apple Health. Beide lassen sich nicht von Hand abhaken.
- Belohnungsshop und Wallet. Das Wallet darf ins Minus; dann ist der Shop
  gesperrt. Belohnungen sind einmalig oder mehrfach einlösbar.
- iPhone-Erinnerungen erscheinen als Empfehlungen und werden erst durch
  Übernahme zu Challenges; ihr Erledigt-Status wird zurückgeschrieben.
- Bis zu vier Challenges lassen sich anheften. Symbole sind frei wählbar.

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
- Vergangene Tage sind nachträglich abhakbar.
- Direkte Terminverknüpfung und Mitgliederliste des Termins bleiben getrennt;
  nur die direkte Verknüpfung bestimmt das Streak-Soll.

### Training und Sport-Challenges

- Trainingsplan, Challenge und Termin lassen sich n:m verknüpfen. An einem
  wiederkehrenden Termin können mehrere Pläne hängen; wird einer absolviert,
  ist die Challenge abgehakt.
- Nach dem Training rückt der Termin auf die echte Trainingszeit, auf fünf
  Minuten gerundet. Vergangene Trainingstermine ohne passendes Training werden
  gelöscht, auch im iOS-Kalender.
- Eine Sport-Challenge mit verknüpftem Training ist nur durch das Beenden des
  Trainings erledigt, nicht von Hand.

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

### Coins, Streaks und Shop

- Jeder Haken zahlt die Coins der Challenge. Ein laufender Streak erhöht einen
  Coin-Multiplikator. Eine Challenge startet mit zwei Freezes; ein Freeze deckt
  einen verpassten Tag, damit der Streak hält. Bei Streak 0 ohne Fortschritt
  im Zeitraum verbraucht ein verpasster Tag keinen Freeze, weil nichts zu
  schützen ist.
- Ein Vorschlag lässt sich mit „Ablehnen“ ausblenden und bleibt ausgeblendet.
  Die Ablehnung gehört zum Challenge-Backup.
- Wird eine Kalenderserie als Challenge übernommen, öffnet sich das volle
  Challenge-Formular, damit Coins, Symbol und Dauer gleich gesetzt werden.
- Coins sind reine Gamification. Das Wallet darf ins Minus; dann ist der Shop
  gesperrt, bis es wieder bei null oder darüber liegt. Der automatische
  Fast-Food-Kauf bucht auch bei gesperrtem Shop.
- Der Geburtstag zahlt einmal im Jahr 500 Coins.

### Level, Ränge und Meilensteine

- **XP:** Jeder Haken bringt Erfahrung aus dem Aufwand, den die Challenge
  schon beschreibt: ihre geplanten Minuten (10 bis 120 XP), sonst ihre
  Kategorie (Sport 40, Gesundheit 25, To-do 20, Gewohnheit und Sonstiges 15).
  Der Streak-Bonus der Coins kommt dazu (bis dreifach). Schritt- und
  Kalorientage bringen 15 XP, jeder abstinente Tag 10 XP und jede
  Abstinenz-Bonusstufe jedes Laufs zwischen 10 XP (1 Stunde) und 2.000 XP
  (1 Jahr). XP sinken nie; sie werden aus allen Haken gezählt, der Start
  enthält also die Vergangenheit.
- **Level:** Level n braucht insgesamt 20 × (n − 1)^1,6 XP: Level 2 nach
  20 XP, Level 5 nach etwa 180, Level 10 nach etwa 680, Level 50 nach etwa
  10.100, Level 100 nach etwa 31.500. Jedes neue Level bringt 5 Coins je Level.
- **Ränge** (jeder mit eigenem Symbol, vom Blatt bis zu Funken; Home zeigt Level
  und Symbol neben dem Namen): Neuling (Level 1), Einsteiger (5), Fortgeschritten (10), Profi
  (25), Experte (50), Meister (100) und Legende (200); ein neuer Rang bringt
  einen Bonus von 100 bis 5.000 Coins. Level von vor dieser Funktion bringen
  keine Coins.
- **Erstellen:** Das Plus oben rechts bietet Challenge (Sport-Challenge oder
  Sonstige Challenge), Meilenstein (Abstinenz oder Sonstiger Meilenstein) und
  Gruppe. Vorschläge aus Erinnerungen erscheinen als einklappbare Karte oben im
  Formular einer neuen Challenge; „Übernehmen“ füllt das Formular, „Ablehnen“
  blendet einen für immer aus. Die Knöpfe stehen einzeilig unter dem Titel.
- **Meilensteine:** Ein Kapsel-Umschalter oben, wie bei Gesundheit, wechselt
  zwischen „Challenges“ und „Meilensteine“; die Level-Karte steht darunter.
  Meilensteine erfüllen sich selbst und werden nie von Hand abgehakt. Sie
  stehen in einklappbaren Boxen nach Bereich: Allgemein (erledigte Challenges,
  längste Streak, eigene Meilensteine), Finanzen (Depotwert) und Gesundheit
  (Trainings, Schritte gesamt, Schritte im Monat, Schritte im Jahr, Abstinenz).
  Eine Kachel zeigt bis zu sechs Stufen: zuerst die zuletzt erreichte, dann die
  nächsten; am Ende einer Leiter die letzten sechs (`MilestoneWindow`).
  Eingebaute Leitern gibt es, sobald ihre Daten da sind (Depot nur mit Depot,
  Schritte nur mit Apple Health), und sie lassen sich bearbeiten oder
  ausblenden. Das Depot steigt in 10.000-€-Stufen bis 100.000 €, danach in
  50.000-€-Stufen bis 1 Million; Schritte gesamt ohne Ende in
  5-Millionen-Stufen; der beste Monat hat Stufen von 150.000 bis 500.000
  Schritten, das beste Jahr von 1 bis 5 Millionen. Eigene Meilensteine sind
  „Abstinenz“ und „Sonstiger Meilenstein“ (Name, Einheit, Stufen, ein von Hand
  geänderter Wert und eine Gewichtung: mehr XP, ausgeglichen oder mehr Coins).
- **Meilenstein-Belohnungen:** maßvoll und vor allem XP. Eine feste Stufe bringt
  50, 100, 200, 400, 800, dann 1.500 XP, eine gleichmäßige Stufe 150 XP, jeweils
  mal Schwierigkeitsfaktor (Einstellungen › Erfolge › Meilenstein-Bonus,
  standard ×1, ×1,5, ×2); eingebaute Leitern zahlen ein Zwanzigstel davon als
  Coins. Abstinenz zahlt XP und Coins gleich: je 3 bis 700, mal Faktor. Eine
  Stufe bleibt erreicht, wenn der Wert sinkt. Stufen von vor dieser Funktion
  zählen für XP, bringen aber keine Coins. Home zeigt „Lvl“ mit dem
  Rangsymbol neben dem Namen.
- **Wochenbonus:** Jede Woche bringt ein Zehntel der Challenges doppelte XP,
  kaufmännisch gerundet und mindestens eine (3 Challenges: 1, 15: 2, 20: 2,
  25: 3). Archivierte, Abstinenz- und automatische Challenges werden nicht
  gewählt. Die Wahl wird gespeichert, sobald die Woche zum ersten Mal gesehen
  wird (`WeeklyBonus`), vergangene Wochen behalten also ihre XP. Unten in der
  Level-Karte steht die Auswahl der Woche.
- **Mitteilungen:** Ein neues Level, ein neuer Rang und eine neue
  Meilensteinstufe senden je eine Mitteilung; ein Tipp öffnet Erfolge. Die
  erste Zählung nach Einführung sendet keine.
