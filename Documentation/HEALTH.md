# Lifify – Health

[English](#english) · [Deutsch](#deutsch)

## English

Health has two parts: training with steps and Apple Health, and nutrition.

### What you can do

- **Training:** plans from a local exercise database, plus your own exercises.
  A session runs a timer with sets and rest. The end of a rest plays the
  chosen tone, with no notification (see Rest sound). A
  weight suggestion follows one rule per exercise (see Start weights).
  History, records, and volume per exercise.
- **Suggested exercises:** The exercise search shows "Suggested" on top: the exercises of the other plans (also custom ones), most used first, then alphabetical, without those already in the plan or training. It is hidden while a search is typed. It applies when a plan is made and in a running training (`ExerciseSuggestions`).
- **Change a running training:** in a running training the order of the
  exercises can be changed by dragging, one exercise can be removed, and
  another can be added from the exercise search. This holds for this one
  training only: the session is a copy of the plan, so the plan keeps its
  exercises and order (`WorkoutSessionEditing`). An added exercise starts with
  3 sets of 8 reps and a 90 s rest. The finished session keeps the new order
  in the history. *Storage and backup:* no change.
- **Rest sound:** while a training is open, Lifify plays a silent sound in
  the background (audio mode "Audio", category playback that mixes with other
  audio: music keeps playing). That keeps the app running with the screen
  locked or another app open, so the chosen tone sounds exactly at the end of
  the rest (`RestAudio`, started by the audio hardware at that moment). It
  plays over the mute switch, over Bluetooth, and over music, which is ducked
  only for the moment of the tone. There is no notification and no pop-up.
  *Caveats:* the silent sound costs some battery while a training is open;
  after a call, Siri, or another app that takes over the audio, Lifify
  restarts it, but if iOS stops it, the tone sounds only while the app is
  open (the old in-app chime), and a tone more than 3 s late is skipped.
- **Reps in reserve:** removed. The field is no longer asked for, written, or
  used; older training files that carry it still open.
- **Deload:** when an exercise's last three sessions kept the same top weight
  and none reached every target, the suggestion is a lighter week: 90 % of the
  weight, rounded down to the step (at least one step).
- **Start weights and weight suggestion:** sets start at the usual weight of
  the exercise, its most frequent weight (the highest over the sets). The
  suggestion follows one rule per exercise: (1) after three sessions without
  progress, a lighter week (Deload, above) still wins; (2) an increase of one
  step is only suggested if the last three sessions all had the same top
  weight W and every target rep was reached on every set at W; (3) otherwise
  the weight stays at the last top weight. After going down in weight, the
  count starts again at the new weight: 70, 70, 70 with all 3×8 suggests 70 +
  step; after that, at 68, it suggests an increase only after three sessions
  at 68. One session that beats its targets no longer raises the weight, and
  there is no suggestion to go back to the old higher weight. The suggestion
  row shows only for an increase or a lighter week. In a running workout, and in
  the plan detail, each exercise shows its primary muscle group as a coloured
  tile left of its rest line. The X asks "Are you sure you want to cancel the
  current workout?", and confirming leaves without saving.
- **Muscle groups:** a card on the training board lists this week's completed
  sets and volume per muscle group (`MuscleVolume`, target muscles from the
  exercise catalog; each set counts for every target muscle, cardio and own
  exercises outside the catalog are left out) and names muscles trained before
  but not in the last 14 days.
- **Add a past workout:** a plan's detail has "Add past workout" below
  "Start workout": start, length (the plan's usual length by default), and
  "Use the usual values", on by default, which takes the weights and
  repetitions the plan shows now; turned off, each set is entered by hand.
  Saving books it like a finished training: the calendar event of that day
  moves to the real time or a series copy is made, the linked challenge is
  checked for that day, the streak follows, and Apple Health gets the workout.
- **Plan list:** plans are sorted by name. A plan can be copied from its
  context menu; the copy gets new IDs, so links and history stay with the
  original. A tile shows when the plan was last trained and every exercise
  icon that fits side by side, the rest as "+n".
- **Calendar after a training:** a training on a day without its slot gets a
  copy of the plan's linked recurring event at the real time: same calendar,
  place, color, symbol, and challenge, titled "Series: Plan" such as
  "GYM: Unterkörper". The series is the linked event nearest to the training,
  past or coming. The challenge is checked as on its normal day. A training
  always checks its linked challenge, also on a day the challenge is not
  planned for and without any event; the check counts toward the week's quota,
  and one beyond the quota pays its coins like any other.
  Without a linked event it is a plain event named after the plan. Trainings of
  the last seven days that ended without an event get theirs once after the
  update.
- **No loading screen in a training:** coming back from the Lock Screen or
  another app never shows the loading overlay while a session is open;
  elsewhere it only appears when catching up takes longer than half a second.
- **Weekly rotation:** when several plans are linked to the same recurring
  events, each plan is due once per week. Home and the widget show one plan per
  event: finished plans on their day, then the open ones in this order
  (`TrainingRotation`): first the plan whose target muscles have rested
  longest on average (a muscle never trained counts as fully rested; ties by
  name). A plan that shares more than half of its muscles with the training
  before it, measured against the smaller of the two muscle sets, never comes
  right after it unless it is the only plan left. Each planned event counts
  as training on its date for the next pick. Plans without known muscles come
  last, by name; cardio is not a muscle. Example: Upper A (chest, triceps,
  upper back) and Upper B (chest, triceps, lats) share 2 of 3 muscles, so
  after Upper A comes Legs, then Upper B.
- **Live Activity:** the running workout on the Lock Screen and in the Dynamic
  Island, with exercise, set, time, and rest, and on the Lock Screen the
  picture of the current exercise on the right.
- **Steps:** a chart of one day by hour, or of 7 or 30 days, that pages back
  by swipe, with today, averages, and the best day. The day view reads the
  hours from Apple Health only while it is shown. Below the chart, the highest
  walking badge opens all badges (CHALLENGES.md). A daily step goal becomes a challenge with coins, streak,
  freezes, and an evening note.
- **Nutrition:** a day board of meals with calories and nutrients, favorites,
  and "recently eaten". Meals come from Yummai, by hand, or from a barcode. The
  calorie challenge follows the body goal and sends an evening note with the
  day's calories.
- **Apple Health** (after you allow it): reads weight and steps, writes each
  finished workout, and updates steps in the background about once an hour.

### Nutrition

This is what the nutrition board is for. The board itself is in the app.
Meals come from Yummai (see below), by hand, or from a scanned barcode. Taking or
reading a photo of a meal was removed in 0.7.2; meals made that way earlier stay.

Photo › Barcode reads a food barcode with the camera (VisionKit, on the
device; the code can also be typed). Only the code goes to Open Food Facts
(`BarcodeLookup`); its nutrients per 100 g are converted to the app's units
(micronutrients from grams to mg or µg) and scaled to the eaten grams, the
product's serving size by default. The meal opens in the editor to check and
save. Products without calories are not taken.

The meal plan below the day's meals plans a week (`MealPlanStore`, model
`StoredPlannedMeal`, schema version 8): per day meals with one ingredient per
line. "Add ingredients to the shopping list" merges equal ingredients
(ignoring case, "Milk (2×)" when several meals use one), skips names already
open on the list, and adds the rest in a group "Meal plan from <Monday>"
(`MealPlanShopping`). The plan is part of the full and the Health backup
(`mealPlan`); planned meals are not logged as eaten.

### What is in the app

Health has Training and Nutrition; the switch at the top or a sideways swipe
changes between them. Nutrition is one day at a time. Today is
the start, and earlier days can be filled in. A later day cannot.

A day shows the calorie target, what was eaten, and what is left. Every
nutrient is listed with the suggested amount for the day in a quieter line.
Protein, carbohydrate, and fat are large. The others are smaller. The goal
is lose fat, maintain, or build muscle. A finished workout on that day adds
250 kcal.

A meal can be added by hand. Tapping a meal opens it to change or delete.
Confirming stores the meal on that day. Deleting removes the meal and, for an
older meal that was made from a photo, its photo file.

Tapping the date in the middle of the day bar opens a calendar. The arrows
still move one day. A future day cannot be selected.

Each meal has a kind: whole food, balanced, hearty, sweet, fast food, or
alcohol. The model picks one. The person can change it. Fast food buys the
Fast Food reward in the shop for 25 coins, even if the balance goes negative
or the shop is locked.
Changing the kind, or deleting the meal, refunds that purchase.

The nutrition challenge follows the goal. Lose fat is named Calorie deficit
and pays when the day stays at or under the target. Maintain is named Hold
calories and pays inside 90 to 110 percent of the target. Build muscle is
named Build muscle and pays once the day reaches the target. It lives under
More, is daily, uses streaks, and is pinned the first time it is created.
It cannot be checked off by hand, and its card has no check circle. The day
pays 20 coins, or 30 when every confirmed meal is whole food or balanced.
A day that misses the goal, or a day with no confirmed meal, pays nothing.
Logging a meal on an earlier day can take those coins back, and the balance
can go below zero. The board shows the amount, including the streak
multiplier, and the fast-food debit in red. Archiving or unpinning the
challenge does not create a second one. Deleting it does. A custom title is
left as it is.

Each meal can hold calories, protein, carbohydrates, fat, saturated fat,
omega-3, omega-6, fiber, vitamin D, vitamin B12, vitamin C, calcium, iron,
and magnesium. The first group is open. The rest sits under More settings.

### Who it is for

Settings starts with the name and profile photo, above General. The line
under the name is User settings. That page holds the name, the date of
birth, height in centimeters, weight in kilograms, sex, and the goal. Setup
asks for the same things after the name. The birthday still pays 500 coins
once that year.

Sex is female, male, or unspecified. The estimate needs it. Unspecified uses
the midpoint of the two formulas. Without height or weight there is no
calorie target, and the board says so.

### How the target is calculated

The resting energy is Mifflin–St Jeor, in kilocalories:

- male: `10 × kg + 6.25 × cm − 5 × age + 5`
- female: `10 × kg + 6.25 × cm − 5 × age − 161`
- unspecified: `10 × kg + 6.25 × cm − 5 × age − 78`

Age is the completed years on that day. If no birthday is stored, the
estimate uses 30.

Maintenance is 120 percent of that resting energy. Lifify does not ask for a
job, so the baseline is sedentary. The goal then takes a percent of
maintenance:

- lose fat: 85 percent
- maintain: 100 percent
- build muscle: 110 percent

The result does not go under a floor: 1200 for female, 1500 for male, and
1350 when sex is unspecified. A finished workout adds 250 kcal after that
floor. Example: a woman of 30 years, 165 cm, and 70 kg who wants to lose fat
lands on 1448 kcal, or 1698 kcal if she trained that day.

### Evening note

- At 20:00 the calorie challenge sends how the day stands, not a plain reminder.
- Lose fat: under the target it praises and says how many kcal are left; over
  it says by how much.
- Build muscle: it says how many kcal are still missing until the target.
- Maintain: it compares with the range of 90 to 110 percent.
- Without a meal it names the day's target. The note follows each change of the
  meals.

### Meals from Yummai

With a Yummai key saved (Settings → Health; Keychain, outside backups), the app loads the Yummai
nutrition diary when it opens and keeps its meals in line with it. Yummai
meals are read-only in Lifify; a meal deleted in Yummai disappears at the next
sync, and meals entered by hand or by photo are never touched. The first start
day is the day after the last older meal (at most 93 days back, at most today)
and is stored; each opening loads from six days before the last sync, in blocks
of at most 93 days. Only status 200 with `truncated` false replaces meals.
The rules are in `YummaiSync` (LififyHealth).

## Deutsch

Gesundheit hat zwei Teile: Training mit Schritten und Apple Health, und Ernährung.

### Was möglich ist

- **Training:** Pläne aus einer lokalen Übungsdatenbank, dazu eigene Übungen.
  Eine Session läuft mit Timer, Sätzen und Pausen. Das Ende einer Pause spielt
  den gewählten Ton, ohne Mitteilung (siehe Pausenton). Ein Gewichtsvorschlag
  folgt je Übung einer Regel (siehe Startgewichte).
  Verlauf, Bestleistungen und Volumen je Übung.
- **Empfohlene Übungen:** Die Übungssuche zeigt oben „Empfohlen“: die Übungen der anderen Pläne (auch eigene), die meistgenutzten zuerst, dann alphabetisch, ohne die, die schon im Plan oder Training sind. Beim Suchen ist der Abschnitt aus. Gilt beim Anlegen eines Plans und im laufenden Training (`ExerciseSuggestions`).
- **Laufendes Training ändern:** Im laufenden Training lässt sich die
  Reihenfolge der Übungen per Ziehen ändern, eine Übung entfernen und eine
  andere über die Übungssuche hinzufügen. Das gilt nur für dieses eine
  Training: Die Session ist eine Kopie des Plans, der Plan behält Übungen und
  Reihenfolge (`WorkoutSessionEditing`). Eine hinzugefügte Übung startet mit
  3 Sätzen à 8 Wiederholungen und 90 s Pause. Die beendete Session behält die
  neue Reihenfolge im Verlauf. *Speicher und Sicherung:* keine Änderung.
- **Pausenton:** Solange ein Training offen ist, spielt Lifify im Hintergrund
  einen stillen Ton (Hintergrundmodus „Audio“, Kategorie Wiedergabe, die mit
  anderem Audio mischt: Musik läuft weiter). So bleibt die App bei gesperrtem
  Bildschirm oder anderer App aktiv, und der gewählte Ton erklingt genau zum
  Ende der Pause (`RestAudio`, von der Audio-Hardware zu diesem Zeitpunkt
  gestartet). Er läuft trotz Stummschalter, über Bluetooth und über Musik, die
  nur für den Moment des Tons leiser wird. Es gibt keine Mitteilung und kein
  Pop-up. *Einschränkungen:* Der stille Ton kostet etwas Akku, solange ein
  Training offen ist; nach einem Anruf, Siri oder einer App, die das Audio
  übernimmt, startet Lifify ihn neu. Stoppt iOS ihn dennoch, erklingt der Ton
  nur bei offener App (der bisherige In-App-Ton), und ein Ton, der mehr als 3 s
  zu spät käme, entfällt.
- **Wiederholungen in Reserve:** entfernt. Das Feld wird nicht mehr abgefragt,
  geschrieben oder genutzt; ältere Trainingsdateien mit dem Feld öffnen weiter.
- **Deload:** Hielten die letzten drei Sessions einer Übung dasselbe
  Höchstgewicht und erreichte keine alle Ziele, schlägt Lifify eine leichtere
  Woche vor: 90 % des Gewichts, auf die Stufe abgerundet (mindestens eine
  Stufe).
- **Startgewichte und Gewichtsvorschlag:** Die Sätze starten beim üblichen
  Gewicht der Übung, dem häufigsten, bei mehreren das höchste über die Sätze.
  Der Vorschlag folgt je Übung einer Regel: (1) nach drei Sessions ohne
  Fortschritt gewinnt weiterhin die leichtere Woche (Deload, oben); (2) eine
  Steigerung um eine Stufe gibt es nur, wenn die letzten drei Sessions
  dasselbe Höchstgewicht W hatten und bei jedem Satz mit W alle
  Ziel-Wiederholungen geschafft wurden; (3) sonst bleibt das Gewicht beim
  letzten Höchstgewicht. Nach einem Schritt nach unten beginnt das Zählen beim
  neuen Gewicht neu: 70, 70, 70 mit allen 3×8 schlägt 70 + Stufe vor; danach
  gibt es bei 68 erst nach drei Sessions mit 68 wieder eine Steigerung. Eine
  einzelne Session über dem Ziel hebt das Gewicht nicht mehr, und es gibt
  keinen Vorschlag, zum alten höheren Gewicht zurückzugehen. Die Vorschlagszeile erscheint nur bei
  Steigerung oder leichterer Woche. Im laufenden Training (und in der
  Plan-Detailansicht) zeigt jede Übung ihre Hauptmuskelgruppe als farbige
  Kachel links von der Pausenzeile. Das X fragt „Bist du sicher, dass du das
  aktuelle Training abbrechen willst?“, und Bestätigen verlässt ohne
  Speichern.
- **Muskelgruppen:** Eine Karte im Trainingsbereich listet die abgehakten
  Sätze und das Volumen dieser Woche je Muskelgruppe (`MuscleVolume`,
  Zielmuskeln aus dem Übungskatalog; jeder Satz zählt für jeden Zielmuskel,
  Cardio und eigene Übungen außerhalb des Katalogs fehlen) und nennt Muskeln,
  die schon trainiert wurden, aber nicht in den letzten 14 Tagen.
- **Training nachtragen:** Die Detailansicht eines Plans hat unter „Training
  starten“ den Knopf „Training nachtragen“: Beginn, Dauer (standardmäßig die
  übliche Dauer des Plans) und „Standardwerte übernehmen“, standardmäßig an,
  das Gewichte und Wiederholungen übernimmt, wie der Plan sie gerade zeigt;
  ausgeschaltet trägst du jeden Satz selbst ein. Speichern bucht es wie ein
  beendetes Training: Der Termin des Tages rückt auf die echte Zeit oder es
  entsteht eine Serienkopie, die verknüpfte Challenge wird für den Tag
  abgehakt, die Streak folgt, und Apple Health bekommt das Training.
- **Planliste:** Pläne sind nach Namen sortiert. Ein Plan lässt sich über das
  Kontextmenü kopieren; die Kopie bekommt neue IDs, Verknüpfungen und Verlauf
  bleiben am Original. Eine Kachel zeigt, wann der Plan zuletzt trainiert
  wurde, und alle Übungssymbole nebeneinander, die passen, den Rest als „+n“.
- **Kalender nach dem Training:** Ein Training an einem Tag ohne seinen Termin
  bekommt eine Kopie des verknüpften Serientermins zur echten Zeit: gleicher
  Kalender, Ort, Farbe, Symbol und Challenge, mit dem Titel „Serie: Plan“, etwa
  „GYM: Unterkörper“. Die Serie ist der verknüpfte Termin, der dem Training am
  nächsten liegt, vergangen oder kommend. Die Challenge wird wie am normalen
  Tag abgehakt. Ein Training hakt seine verknüpfte Challenge immer ab, auch an
  einem Tag, für den sie nicht geplant ist, und ohne Termin; der Haken zählt
  fürs Wochensoll, und einer über dem Soll bringt seine Coins wie jeder andere. Ohne verknüpften Termin ist es ein einfacher Termin mit dem
  Plannamen. Trainings der letzten sieben Tage ohne Termin bekommen ihren nach
  dem Update einmalig nachträglich.
- **Kein Ladebildschirm im Training:** Die Rückkehr vom Sperrbildschirm oder
  aus einer anderen App zeigt bei offenem Training nie die Ladeansicht; sonst
  erscheint sie nur, wenn das Nachladen länger als eine halbe Sekunde dauert.
- **Wochenrotation:** Hängen mehrere Pläne an denselben wiederkehrenden
  Terminen, ist jeder Plan einmal pro Woche fällig. Home und das Widget zeigen
  je Termin einen Plan: erledigte an ihrem Tag, danach die offenen in dieser
  Reihenfolge (`TrainingRotation`): zuerst der Plan, dessen Zielmuskeln im
  Schnitt am längsten nicht trainiert wurden (ein nie trainierter Muskel gilt
  als voll erholt; bei Gleichstand der Name). Ein Plan, der mehr als die
  Hälfte seiner Muskeln mit dem vorigen Training teilt, gemessen an der
  kleineren der beiden Muskelmengen, kommt nie direkt danach, außer er ist der
  einzige übrige. Jeder geplante Termin zählt an seinem Datum als Training für
  die nächste Wahl. Pläne ohne bekannte Muskeln kommen zuletzt, nach Namen;
  Ausdauer zählt nicht als Muskel. Beispiel: Oberkörper A (Brust, Trizeps,
  oberer Rücken) und Oberkörper B (Brust, Trizeps, Latissimus) teilen 2 von 3
  Muskeln, also folgt auf Oberkörper A erst Beine, dann Oberkörper B.
- **Live Activity:** das laufende Training auf Sperrbildschirm und Dynamic
  Island, mit Übung, Satz, Zeit und Pause, auf dem Sperrbildschirm rechts mit
  dem Bild der aktuellen Übung.
- **Schritte:** ein Diagramm eines Tages nach Stunden oder über 7 oder 30
  Tage, per Wisch zurückblätterbar, mit heute, Durchschnitten und bestem Tag.
  Die Tagesansicht liest die Stunden nur aus Apple Health, solange sie offen
  ist. Unter dem Diagramm öffnet das höchste Laufabzeichen alle Abzeichen
  (CHALLENGES.md). Ein tägliches Schrittziel wird zur
  Challenge mit Coins, Streak, Freezes und Abendmitteilung.
- **Ernährung:** eine Tagesansicht der Mahlzeiten mit Kalorien und Nährwerten,
  Favoriten und „zuletzt gegessen“. Mahlzeiten kommen aus Yummai, von Hand oder
  aus einem Barcode. Die Kalorien-Challenge folgt dem Körperziel und schickt
  abends eine Mitteilung mit dem Tagesstand.
- **Apple Health** (nach Freigabe): liest Gewicht und Schritte, schreibt jedes
  beendete Training und aktualisiert die Schritte im Hintergrund etwa einmal pro
  Stunde.

### Ernährung

Dafür ist die Ernährungsansicht da. Mahlzeiten kommen aus Yummai (siehe unten), von Hand oder aus einem gescannten Barcode. Eine Mahlzeit per Foto aufnehmen oder lesen lassen entfiel in 0.7.2; früher so angelegte Mahlzeiten bleiben.

Foto › Barcode liest den Barcode eines Lebensmittels mit der Kamera
(VisionKit, auf dem Gerät; der Code lässt sich auch eintippen). Nur der Code
geht an Open Food Facts (`BarcodeLookup`); die Nährwerte je 100 g werden in die
Einheiten der App umgerechnet (Mikronährstoffe von Gramm in mg oder µg) und
auf die gegessenen Gramm skaliert, standardmäßig die Portion des Produkts. Die
Mahlzeit öffnet sich im Editor zum Prüfen und Sichern. Produkte ohne Kalorien
werden nicht übernommen.

Der Wochenplan unter den Mahlzeiten des Tages plant eine Woche
(`MealPlanStore`, Modell `StoredPlannedMeal`, Schema-Version 8): je Tag
Mahlzeiten mit einer Zutat pro Zeile. „Zutaten auf den Einkaufszettel“ fasst
gleiche Zutaten zusammen (ohne Groß- und Kleinschreibung, „Milch (2×)“, wenn
mehrere Mahlzeiten sie nutzen), lässt aus, was schon offen auf dem Zettel
steht, und legt den Rest in eine Gruppe „Wochenplan ab <Montag>“
(`MealPlanShopping`). Der Plan gehört zum vollen und zum Gesundheits-Backup
(`mealPlan`); geplante Mahlzeiten zählen nicht als gegessen.

### Was in der App ist

Gesundheit hat Training und Ernährung; der Umschalter oben oder ein Wischen
zur Seite wechselt zwischen ihnen. Ernährung gilt immer für einen Tag.
Heute ist der Anfang, frühere Tage lassen sich nachtragen. Ein späterer Tag
geht nicht.

Ein Tag zeigt das Kalorienziel, das Gegessene und das Übrige. Jeder
Nährstoff steht mit der Empfehlung für den Tag in einer ruhigeren Zeile.
Eiweiß, Kohlenhydrate und Fett sind groß. Die übrigen sind kleiner. Das Ziel
ist Fett verlieren, Halten oder Muskeln aufbauen. Ein abgeschlossenes
Training an dem Tag gibt 250 kcal dazu.

Eine Mahlzeit lässt sich von Hand anlegen. Ein Tipp auf eine Mahlzeit öffnet
sie zum Ändern oder Löschen. Bestätigen speichert die Mahlzeit an dem Tag.
Löschen entfernt die Mahlzeit und, bei einer früher per Foto angelegten
Mahlzeit, auch ihre Fotodatei.

Ein Tipp auf das Datum in der Mitte der Tagesleiste öffnet einen Kalender.
Die Pfeile wechseln weiter einen Tag. Ein späterer Tag geht nicht.

Jede Mahlzeit hat eine Art: unverarbeitet, ausgewogen, deftig, süß, Fast Food
oder Alkohol. Das Modell wählt eine. Die Person kann sie ändern. Fast Food
kauft die Belohnung Fast Food im Shop für 25 Coins, auch wenn das Guthaben
dabei negativ wird oder der Shop gesperrt ist. Ändert man die Art oder löscht die Mahlzeit, wird der
Kauf erstattet.

Die Ernährungs-Challenge folgt dem Ziel. Fett verlieren heißt
Kaloriendefizit und zahlt, wenn der Tag am oder unter dem Ziel bleibt.
Halten heißt Kalorien halten und zahlt zwischen 90 und 110 Prozent des
Ziels. Muskeln aufbauen heißt Muskelaufbau und zahlt, sobald der Tag das
Ziel erreicht. Sie steht unter Weitere, ist täglich, nutzt Streaks und wird
beim ersten Anlegen angepinnt. Sie lässt sich nicht von Hand abhaken, und
ihre Karte hat keinen Haken-Kreis. Der Tag zahlt 20 Coins, oder 30, wenn
jede bestätigte Mahlzeit unverarbeitet oder ausgewogen ist. Ein Tag, der
das Ziel verfehlt, oder ein Tag ohne bestätigte Mahlzeit, zahlt nichts.
Eine Mahlzeit an einem früheren Tag kann diese Coins wieder abziehen, und
das Guthaben kann unter null fallen. Die Ansicht zeigt den Betrag inklusive
Streak-Faktor und den Fast-Food-Abzug in Rot. Archivieren oder Lösen legt
keine zweite Challenge an. Löschen schon. Ein selbst gesetzter Titel bleibt.

Jede Mahlzeit kann Kalorien, Eiweiß, Kohlenhydrate, Fett, gesättigte
Fettsäuren, Omega-3, Omega-6, Ballaststoffe, Vitamin D, Vitamin B12,
Vitamin C, Kalzium, Eisen und Magnesium halten. Die erste Gruppe ist offen.
Der Rest liegt unter Weitere Einstellungen.

### Für wen

Die Einstellungen beginnen mit dem Namen und dem Profilbild, über Allgemein.
Darunter steht Nutzereinstellungen. Diese Seite hält den Namen,
das Geburtsdatum, die Größe in Zentimetern, das Gewicht in Kilogramm, das
Geschlecht und das Ziel. Die Einrichtung fragt dasselbe nach dem Namen. Der
Geburtstag zahlt weiterhin einmal im Jahr 500 Coins.

Das Geschlecht ist weiblich, männlich oder keine Angabe. Die Schätzung
braucht es. Keine Angabe nimmt die Mitte der beiden Formeln. Ohne Größe oder
Gewicht gibt es kein Kalorienziel, und die Ansicht sagt das.

### Wie das Ziel gerechnet wird

Der Ruheumsatz ist Mifflin–St Jeor, in Kilokalorien:

- männlich: `10 × kg + 6,25 × cm − 5 × Alter + 5`
- weiblich: `10 × kg + 6,25 × cm − 5 × Alter − 161`
- keine Angabe: `10 × kg + 6,25 × cm − 5 × Alter − 78`

Das Alter sind die vollendeten Jahre an dem Tag. Ohne Geburtsdatum rechnet
die Schätzung mit 30.

Der Erhalt ist 120 Prozent dieses Ruheumsatzes. Lifify fragt nicht nach dem
Beruf, deshalb ist die Grundlage sitzend. Das Ziel nimmt dann einen Prozent
vom Erhalt:

- Fett verlieren: 85 Prozent
- Halten: 100 Prozent
- Muskeln aufbauen: 110 Prozent

Das Ergebnis fällt nicht unter eine Grenze: 1200 bei weiblich, 1500 bei
männlich und 1350 ohne Angabe. Ein abgeschlossenes Training gibt danach
250 kcal dazu. Beispiel: eine Frau, 30 Jahre, 165 cm und 70 kg, die Fett
verlieren will, landet bei 1448 kcal, oder bei 1698 kcal, wenn sie an dem
Tag trainiert hat.

### Abendmitteilung

- Um 20:00 Uhr meldet die Kalorien-Challenge den Stand des Tages statt einer
  einfachen Erinnerung.
- Fett verlieren: Unter dem Ziel lobt sie und nennt die verbleibenden kcal,
  darüber nennt sie den Überschuss.
- Muskeln aufbauen: Sie nennt die kcal, die bis zum Ziel noch fehlen.
- Halten: Sie vergleicht mit dem Bereich von 90 bis 110 Prozent.
- Ohne Mahlzeit nennt sie das Tagesziel. Die Mitteilung folgt jeder Änderung
  der Mahlzeiten.

### Mahlzeiten aus Yummai

Ist ein Yummai-Schlüssel gespeichert (Einstellungen → Gesundheit; Schlüsselbund, nicht in Sicherungen),
lädt die App beim Öffnen das Yummai-Ernährungs-Tagebuch und gleicht ihre
Mahlzeiten damit ab. Yummai-Mahlzeiten sind in Lifify nur lesbar; eine in
Yummai gelöschte Mahlzeit verschwindet beim nächsten Abgleich, und Mahlzeiten
von Hand oder per Foto bleiben unberührt. Das erste Startdatum ist der Tag nach
der letzten alten Mahlzeit (höchstens 93 Tage zurück, höchstens heute) und wird
gespeichert; jedes Öffnen lädt ab sechs Tage vor dem letzten Abgleich, in
Blöcken von höchstens 93 Tagen. Nur Status 200 mit `truncated` false ersetzt
Mahlzeiten. Die Regeln stehen in `YummaiSync` (LififyHealth).
