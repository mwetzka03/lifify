import Foundation
import LififyChallenges
import LififyCore
import LififyHealth
import SwiftData

/// The areas about challenges, training, food, and the person.
extension UltronStateBuilder {
    /// Challenges that are not archived. An abstinence challenge is not listed here; it lives in `abstinence`.
    func challengesArea() -> UltronArea {
        let events = (try? context.fetch(FetchDescriptor<ChallengeCalendarEvent>())) ?? []
        let rows = challenges.filter { !$0.isArchived && $0.category != .abstinence }
            .sorted { $0.createdAt < $1.createdAt }
            .map { challenge in
                Self.row([
                    "id": .string(challenge.id.uuidString),
                    "title": .string(clean(challenge.title)),
                    "category": .string(challenge.categoryRaw),
                    "recurrence": .string(challenge.recurrenceRaw),
                    "done_today": .bool(ChallengeService.isCompleted(challenge, on: input.now, completions: completions)),
                    "streak": .number(Double(ChallengeService.status(for: challenge, endingOn: input.now, completions: completions, events: events).count)),
                    "coins": .number(Double(challenge.rewardCoins)),
                    "can_check": .bool(SiriActions.canCheckOff(challenge))
                ])
            }
        return UltronArea(about: Strings.General.ultronAboutChallenges, protect: "open", rows: rows)
    }

    /// Checked challenges, the abstinence titles hidden.
    func challengeHistoryArea() -> UltronArea {
        let byID = Dictionary(challenges.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        let rows = completions.sorted { $0.date < $1.date }.map { completion in
            Self.row([
                "date": .string(Self.day(completion.date, calendar: calendar)),
                "title": .string(byID[completion.challengeID].map { challengeTitle($0) } ?? ""),
                "coins": .number(Double(completion.earnedCoins))
            ])
        }
        return UltronArea(about: Strings.General.ultronAboutChallengeHistory, protect: "open", rows: rows)
    }

    /// Coin bookings and shop purchases. A booking that belongs to an abstinence challenge is named "Abstinence".
    func coinsArea() -> UltronArea {
        let abstinenceIDs = Set(challenges.filter { $0.category == .abstinence }.map(\.id))
        let transactions = (try? context.fetch(FetchDescriptor<CoinTransaction>())) ?? []
        let purchases = (try? context.fetch(FetchDescriptor<RewardPurchase>())) ?? []
        var rows = transactions.map { transaction -> (Date, [String: JSONValue]) in
            let hidden = transaction.referenceID.map(abstinenceIDs.contains) ?? false
            return (transaction.date, Self.row([
                "date": .string(Self.day(transaction.date, calendar: calendar)),
                "title": .string(hidden ? Strings.General.ultronAbstinenceTitle : clean(transaction.title)),
                "amount": .number(Double(transaction.amount))
            ]))
        }
        rows += purchases.map { purchase in
            (purchase.date, Self.row([
                "date": .string(Self.day(purchase.date, calendar: calendar)),
                "title": .string(clean(purchase.title)),
                "amount": .number(Double(-abs(purchase.price)))
            ]))
        }
        return UltronArea(about: Strings.General.ultronAboutCoins, protect: "open", rows: rows.sorted { $0.0 < $1.0 }.map(\.1))
    }

    /// Training sessions with volume and a line per exercise such as "Bankdrücken 3x8 60 kg".
    func workoutsArea() -> UltronArea {
        let rows = input.workouts.sorted { $0.finishedAt < $1.finishedAt }.map { session in
            let done = session.exercises.map { ($0, $0.sets.filter(\.completed)) }.filter { !$0.1.isEmpty }
            let volume = done.reduce(0.0) { sum, item in sum + item.1.reduce(0) { $0 + $1.weightKg * Double($1.reps) } }
            return Self.row([
                "date": .string(Self.day(session.finishedAt, calendar: calendar)),
                "plan": .string(clean(session.planName)),
                "minutes": .number(Double(max(0, Int((session.finishedAt.timeIntervalSince(session.startedAt) / 60).rounded())))),
                "volume_kg": .number((volume * 10).rounded() / 10),
                "exercises": .array(done.map { .string(exerciseLine($0.0, sets: $0.1)) })
            ])
        }
        return UltronArea(about: Strings.General.ultronAboutWorkouts, protect: "open", rows: rows)
    }

    /// "Bankdrücken 3x8 60 kg" from the completed sets.
    private func exerciseLine(_ exercise: WorkoutSessionExercise, sets: [WorkoutSessionSet]) -> String {
        let first = sets[0]
        let weight = first.weightKg.rounded() == first.weightKg ? String(Int(first.weightKg)) : String(first.weightKg)
        return "\(exercise.name) \(sets.count)x\(first.reps) \(weight) kg"
    }

    /// Confirmed meals of the last 24 months, the Yummai ones included. Drafts stay out.
    func mealsArea() -> UltronArea {
        let cutoff = NutritionPlan.dayKey(calendar.date(byAdding: .month, value: -24, to: input.now) ?? .distantPast, calendar: calendar)
        let rows = MealLog.all().filter { $0.dayKey >= cutoff && $0.status == .confirmed }.map { meal in
            Self.row([
                "date": .string(meal.dayKey),
                "title": .string(clean(meal.title)),
                "calories": .number(Double(NutritionPlan.rounded(.calories, meals: [meal]))),
                "protein": .number(Double(NutritionPlan.rounded(.protein, meals: [meal]))),
                "carbohydrate": .number(Double(NutritionPlan.rounded(.carbohydrate, meals: [meal]))),
                "fat": .number(Double(NutritionPlan.rounded(.fat, meals: [meal])))
            ])
        }
        return UltronArea(about: Strings.General.ultronAboutMeals, protect: "open", rows: rows)
    }

    /// Steps per day.
    func stepsArea() -> UltronArea {
        let rows = input.steps.sorted { $0.date < $1.date }.map {
            Self.row(["date": .string(Self.day($0.date, calendar: calendar)), "steps": .number($0.value.rounded())])
        }
        return UltronArea(about: Strings.General.ultronAboutSteps, protect: "open", rows: rows)
    }

    /// Abstinence runs. Only the local model reads this; Ultron asks first.
    func abstinenceArea() -> UltronArea {
        let rows = challenges.filter { $0.category == .abstinence && !$0.isArchived }.map { challenge -> [String: JSONValue] in
            let start = challenge.startDate ?? challenge.createdAt
            let seconds = AbstinenceRules.elapsed(from: start, to: input.now)
            return Self.row([
                "title": .string(clean(challenge.title)),
                "since": .string(Self.day(start, calendar: calendar)),
                "days": .number(Double(Int(seconds / 86_400))),
                "relapses": .number(Double(AbstinenceSettings.relapses(for: challenge.id).count))
            ])
        }
        return UltronArea(about: Strings.General.ultronAboutAbstinence, ask: true, protect: "local", rows: rows)
    }

    /// Mood and energy per day. Only the local model reads this; Ultron asks first.
    func moodArea() -> UltronArea {
        let rows = DayRatingStore.all().sorted { $0.key < $1.key }.map { key, rating in
            Self.row([
                "date": .string(key),
                "mood": rating.mood.map { .number(Double($0)) },
                "energy": rating.energy.map { .number(Double($0)) }
            ])
        }
        return UltronArea(about: Strings.General.ultronAboutMood, ask: true, protect: "local", rows: rows)
    }

    /// Body data. Only the local model reads this; Ultron asks first.
    func bodyArea() -> UltronArea {
        let body = UserBody.current(defaults: input.defaults)
        let age = UserProfile.birth(defaults: input.defaults).map { NutritionPlan.age(birth: $0, on: input.now, calendar: calendar) }
        let row = Self.row([
            "weight": body.weightKg > 0 ? .number(body.weightKg) : nil,
            "height": body.heightCm > 0 ? .number(body.heightCm) : nil,
            "age": age.map { .number(Double($0)) },
            "goal": .string(body.goal.rawValue)
        ])
        return UltronArea(about: Strings.General.ultronAboutBody, ask: true, protect: "local", rows: [row])
    }
}
