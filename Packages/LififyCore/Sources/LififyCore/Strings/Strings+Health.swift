import Foundation

// Generated from the language files; the texts live in Resources/de.lproj/Health.strings and
// Resources/en.lproj/Health.strings. Each name is the key of one text there.

public extension Strings {
    /// The health texts. A constant is a plain text; a function fills the text's values in order.
    enum Health {
        public static func nextBonus(_ v1: Any) -> String { Localizer.format("Health", "nextBonus", v1) }
        public static var everyBonusReached: String { Localizer.text("Health", "everyBonusReached") }
        public static var thisRun: String { Localizer.text("Health", "thisRun") }
        public static var inTotal: String { Localizer.text("Health", "inTotal") }
        public static var saved: String { Localizer.text("Health", "saved") }
        public static var oneUnit: String { Localizer.text("Health", "oneUnit") }
        public static func hours(_ v1: Any) -> String { Localizer.format("Health", "hours", v1) }
        public static func countedWithAtThatLastsSo(_ v1: Any, _ v2: Any, _ v3: Any, _ v4: Any) -> String { Localizer.format("Health", "countedWithAtThatLastsSo", v1, v2, v3, v4) }
        public static var day: String { Localizer.text("Health", "day") }
        public static var resetTheTimer: String { Localizer.text("Health", "resetTheTimer") }
        public static var theTimeStartsAgainAllCoins: String { Localizer.text("Health", "theTimeStartsAgainAllCoins") }
        public static var abstinenceNotFound: String { Localizer.text("Health", "abstinenceNotFound") }
        public static var bonuses: String { Localizer.text("Health", "bonuses") }
        public static var everyReachedStepPaysItsBonus: String { Localizer.text("Health", "everyReachedStepPaysItsBonus") }
        public static var exceptions: String { Localizer.text("Health", "exceptions") }
        public static var aRedeemedRewardDoesNotStop: String { Localizer.text("Health", "aRedeemedRewardDoesNotStop") }
        public static func thatRunLasted(_ v1: Any) -> String { Localizer.format("Health", "thatRunLasted", v1) }
        public static var relapses: String { Localizer.text("Health", "relapses") }
        public static var walkingBadges: String { Localizer.text("Health", "walkingBadges") }
        public static var aBadgeStaysWhenThePeriod: String { Localizer.text("Health", "aBadgeStaysWhenThePeriod") }
        public static func stepsKm(_ v1: Any, _ v2: Any) -> String { Localizer.format("Health", "stepsKm", v1, v2) }
        public static var depotBadges: String { Localizer.text("Health", "depotBadges") }
        public static var pricesAreRoughGuideValuesA: String { Localizer.text("Health", "pricesAreRoughGuideValuesA") }
        public static func since(_ v1: Any) -> String { Localizer.format("Health", "since", v1) }
        public static var noneYet: String { Localizer.text("Health", "noneYet") }
        public static var newDepotBadge: String { Localizer.text("Health", "newDepotBadge") }
        public static var newWalkingBadge: String { Localizer.text("Health", "newWalkingBadge") }
        public static var enterBarcode: String { Localizer.text("Health", "enterBarcode") }
        public static var lookUp: String { Localizer.text("Health", "lookUp") }
        public static var onlyTheBarcodeIsSentTo: String { Localizer.text("Health", "onlyTheBarcodeIsSentTo") }
        public static var barcode: String { Localizer.text("Health", "barcode") }
        public static var use: String { Localizer.text("Health", "use") }
        public static var per100G: String { Localizer.text("Health", "per100G") }
        public static var loading: String { Localizer.text("Health", "loading") }
        public static var openFoodFactsDoesNotKnow: String { Localizer.text("Health", "openFoodFactsDoesNotKnow") }
        public static var openFoodFactsCannotBeReached: String { Localizer.text("Health", "openFoodFactsCannotBeReached") }
        public static func openFoodFactsG(_ v1: Any) -> String { Localizer.format("Health", "openFoodFactsG", v1) }
        public static var openVideo: String { Localizer.text("Health", "openVideo") }
        public static var noVideo: String { Localizer.text("Health", "noVideo") }
        public static var thisExerciseHasNoVideo: String { Localizer.text("Health", "thisExerciseHasNoVideo") }
        public static var exercise: String { Localizer.text("Health", "exercise") }
        public static var customExercise: String { Localizer.text("Health", "customExercise") }
        public static var noMatches: String { Localizer.text("Health", "noMatches") }
        public static var database: String { Localizer.text("Health", "database") }
        public static var searchExercise: String { Localizer.text("Health", "searchExercise") }
        public static var nameForExampleBenchPress: String { Localizer.text("Health", "nameForExampleBenchPress") }
        public static var createExercise: String { Localizer.text("Health", "createExercise") }
        public static var exerciseName: String { Localizer.text("Health", "exerciseName") }
        public static var addIngredientsToTheShoppingList: String { Localizer.text("Health", "addIngredientsToTheShoppingList") }
        public static var equalIngredientsAreMergedWhatIs: String { Localizer.text("Health", "equalIngredientsAreMergedWhatIs") }
        public static var mealPlan: String { Localizer.text("Health", "mealPlan") }
        public static var planAMeal: String { Localizer.text("Health", "planAMeal") }
        public static func mealPlanFrom(_ v1: Any) -> String { Localizer.format("Health", "mealPlanFrom", v1) }
        public static var everythingIsAlreadyOnTheShopping: String { Localizer.text("Health", "everythingIsAlreadyOnTheShopping") }
        public static func ingredientsAddedToTheShoppingList(_ v1: Any, _ v2: Any) -> String { Localizer.format("Health", "ingredientsAddedToTheShoppingList", v1, v2) }
        public static var meal: String { Localizer.text("Health", "meal") }
        public static var ingredients: String { Localizer.text("Health", "ingredients") }
        public static var oneIngredientPerLineSuchAs: String { Localizer.text("Health", "oneIngredientPerLineSuchAs") }
        public static var muscleGroupsThisWeek: String { Localizer.text("Health", "muscleGroupsThisWeek") }
        public static var noSetThisWeekYet: String { Localizer.text("Health", "noSetThisWeekYet") }
        public static func sets(_ v1: Any, _ v2: Any) -> String { Localizer.format("Health", "sets", v1, v2) }
        public static func days(_ v1: Any, _ v2: Any) -> String { Localizer.format("Health", "days", v1, v2) }
        public static func notTrainedForAWhile(_ v1: Any) -> String { Localizer.format("Health", "notTrainedForAWhile", v1) }
        public static var eaten: String { Localizer.text("Health", "eaten") }
        public static var left: String { Localizer.text("Health", "left") }
        public static func workoutOnThisDayKcal(_ v1: Any) -> String { Localizer.format("Health", "workoutOnThisDayKcal", v1) }
        public static var addHeightAndWeightUnderUser: String { Localizer.text("Health", "addHeightAndWeightUnderUser") }
        public static func suggested(_ v1: Any, _ v2: Any) -> String { Localizer.format("Health", "suggested", v1, v2) }
        public static var photo: String { Localizer.text("Health", "photo") }
        public static var favoritesAndRecentMeals: String { Localizer.text("Health", "favoritesAndRecentMeals") }
        public static var removeFromFavorites: String { Localizer.text("Health", "removeFromFavorites") }
        public static var addToFavorites: String { Localizer.text("Health", "addToFavorites") }
        public static var favorite: String { Localizer.text("Health", "favorite") }
        public static var streak: String { Localizer.text("Health", "streak") }
        public static var n0Coins: String { Localizer.text("Health", "n0Coins") }
        public static var fastFoodInTheShop: String { Localizer.text("Health", "fastFoodInTheShop") }
        public static var kind: String { Localizer.text("Health", "kind") }
        public static var feedbackForRecognition: String { Localizer.text("Health", "feedbackForRecognition") }
        public static var keepTheFeedbackOnly: String { Localizer.text("Health", "keepTheFeedbackOnly") }
        public static var feedback: String { Localizer.text("Health", "feedback") }
        public static var theFeedbackGoesBackToRecognition: String { Localizer.text("Health", "theFeedbackGoesBackToRecognition") }
        public static var theFeedbackStaysOnTheDevice: String { Localizer.text("Health", "theFeedbackStaysOnTheDevice") }
        public static var reviewPhoto: String { Localizer.text("Health", "reviewPhoto") }
        public static var correct: String { Localizer.text("Health", "correct") }
        public static var steps: String { Localizer.text("Health", "steps") }
        public static var range: String { Localizer.text("Health", "range") }
        public static var avg7Days: String { Localizer.text("Health", "avg7Days") }
        public static var avg30Days: String { Localizer.text("Health", "avg30Days") }
        public static var best: String { Localizer.text("Health", "best") }
        public static var bestDay: String { Localizer.text("Health", "bestDay") }
        public static var swipeTheChartOrUseThe: String { Localizer.text("Health", "swipeTheChartOrUseThe") }
        public static var steps2: String { Localizer.text("Health", "steps2") }
        public static var hour: String { Localizer.text("Health", "hour") }
        public static var appleHealthIsNotAvailableOn: String { Localizer.text("Health", "appleHealthIsNotAvailableOn") }
        public static var appleHealthAndSteps: String { Localizer.text("Health", "appleHealthAndSteps") }
        public static func withAppleHealthLififyReadsYour(_ v1: Any) -> String { Localizer.format("Health", "withAppleHealthLififyReadsYour", v1) }
        public static var stepGoal: String { Localizer.text("Health", "stepGoal") }
        public static var aDay: String { Localizer.text("Health", "aDay") }
        public static var length: String { Localizer.text("Health", "length") }
        public static var useTheUsualValues: String { Localizer.text("Health", "useTheUsualValues") }
        public static var sets2: String { Localizer.text("Health", "sets2") }
        public static var takesWeightsAndRepetitionsAsThe: String { Localizer.text("Health", "takesWeightsAndRepetitionsAsThe") }
        public static var addPastWorkout: String { Localizer.text("Health", "addPastWorkout") }
        public static var set: String { Localizer.text("Health", "set") }
        public static var nameForExamplePush: String { Localizer.text("Health", "nameForExamplePush") }
        public static var deleteExercise: String { Localizer.text("Health", "deleteExercise") }
        public static var deleteSet: String { Localizer.text("Health", "deleteSet") }
        public static var addExercise: String { Localizer.text("Health", "addExercise") }
        public static var editRoutine: String { Localizer.text("Health", "editRoutine") }
        public static var moveUp: String { Localizer.text("Health", "moveUp") }
        public static var moveDown: String { Localizer.text("Health", "moveDown") }
        public static var rest: String { Localizer.text("Health", "rest") }
        public static var previous: String { Localizer.text("Health", "previous") }
        public static var reps: String { Localizer.text("Health", "reps") }
        public static var usual: String { Localizer.text("Health", "usual") }
        public static var links: String { Localizer.text("Health", "links") }
        public static var severalWorkoutsCanShareOneChallenge: String { Localizer.text("Health", "severalWorkoutsCanShareOneChallenge") }
        public static var noChallenge: String { Localizer.text("Health", "noChallenge") }
        public static var noCalendarEvents: String { Localizer.text("Health", "noCalendarEvents") }
        public static var duration: String { Localizer.text("Health", "duration") }
        public static var noExercises: String { Localizer.text("Health", "noExercises") }
        public static var addExercisesToTheRoutineFirst: String { Localizer.text("Health", "addExercisesToTheRoutineFirst") }
        public static var workout: String { Localizer.text("Health", "workout") }
        public static var discardWorkout: String { Localizer.text("Health", "discardWorkout") }
        public static var discard: String { Localizer.text("Health", "discard") }
        public static var keepTraining: String { Localizer.text("Health", "keepTraining") }
        public static var youHitThePlanThreeWorkouts: String { Localizer.text("Health", "youHitThePlanThreeWorkouts") }
        public static var reps2: String { Localizer.text("Health", "reps2") }
        public static var suggestion: String { Localizer.text("Health", "suggestion") }
        public static var youReachedEveryRepLastTime: String { Localizer.text("Health", "youReachedEveryRepLastTime") }
        public static var everyRepWith3OrMore: String { Localizer.text("Health", "everyRepWith3OrMore") }
        public static var holdTheWeightUntilEveryRep: String { Localizer.text("Health", "holdTheWeightUntilEveryRep") }
        public static var backToUsualWeight: String { Localizer.text("Health", "backToUsualWeight") }
        public static var threeWorkoutsWithoutProgressALighter: String { Localizer.text("Health", "threeWorkoutsWithoutProgressALighter") }
        public static var repsInReserve: String { Localizer.text("Health", "repsInReserve") }
        public static var volume: String { Localizer.text("Health", "volume") }
        public static var noNewRecord: String { Localizer.text("Health", "noNewRecord") }
        public static var workoutFinished: String { Localizer.text("Health", "workoutFinished") }
        public static var restFinished: String { Localizer.text("Health", "restFinished") }
        public static var createWorkout: String { Localizer.text("Health", "createWorkout") }
        public static var noWorkoutPlanYet: String { Localizer.text("Health", "noWorkoutPlanYet") }
        public static var pauseHolidaySick: String { Localizer.text("Health", "pauseHolidaySick") }
        public static func runningUntil(_ v1: Any) -> String { Localizer.format("Health", "runningUntil", v1) }
        public static var streaksPauseWithoutBreaking: String { Localizer.text("Health", "streaksPauseWithoutBreaking") }
        public static var workoutHistory: String { Localizer.text("Health", "workoutHistory") }
        public static var noFinishedWorkoutYet: String { Localizer.text("Health", "noFinishedWorkoutYet") }
        public static var duplicate: String { Localizer.text("Health", "duplicate") }
        public static var notTrainedYet: String { Localizer.text("Health", "notTrainedYet") }
        public static var last: String { Localizer.text("Health", "last") }
        public static func exercisesSets(_ v1: Any, _ v2: Any) -> String { Localizer.format("Health", "exercisesSets", v1, v2) }
        public static var planNotFound: String { Localizer.text("Health", "planNotFound") }
        public static var startWorkout: String { Localizer.text("Health", "startWorkout") }
        public static var noCompletedExercise: String { Localizer.text("Health", "noCompletedExercise") }
        public static var workoutNotFound: String { Localizer.text("Health", "workoutNotFound") }
        public static var perDay: String { Localizer.text("Health", "perDay") }
        public static var product: String { Localizer.text("Health", "product") }
        public static func atMostKcal(_ v1: Any) -> String { Localizer.format("Health", "atMostKcal", v1) }
        public static func atLeastKcal(_ v1: Any) -> String { Localizer.format("Health", "atLeastKcal", v1) }
        public static func aboutKcal(_ v1: Any) -> String { Localizer.format("Health", "aboutKcal", v1) }
        public static var hungryForData: String { Localizer.text("Health", "hungryForData") }
        public static func noMealEnteredYetYourGoal(_ v1: Any) -> String { Localizer.format("Health", "noMealEnteredYetYourGoal", v1) }
        public static var aLittleOver: String { Localizer.text("Health", "aLittleOver") }
        public static func ofKcalKcalOverTheGoal(_ v1: Any, _ v2: Any, _ v3: Any) -> String { Localizer.format("Health", "ofKcalKcalOverTheGoal", v1, v2, v3) }
        public static var nailingItSoFar: String { Localizer.text("Health", "nailingItSoFar") }
        public static func ofKcalYouStillHaveKcal(_ v1: Any, _ v2: Any, _ v3: Any) -> String { Localizer.format("Health", "ofKcalYouStillHaveKcal", v1, v2, v3) }
        public static var goalReached: String { Localizer.text("Health", "goalReached") }
        public static func ofKcalStrongEnoughEnergyTo(_ v1: Any, _ v2: Any) -> String { Localizer.format("Health", "ofKcalStrongEnoughEnergyTo", v1, v2) }
        public static var roomForMore: String { Localizer.text("Health", "roomForMore") }
        public static func ofKcalKcalStillToGo(_ v1: Any, _ v2: Any, _ v3: Any) -> String { Localizer.format("Health", "ofKcalKcalStillToGo", v1, v2, v3) }
        public static var aBitToGo: String { Localizer.text("Health", "aBitToGo") }
        public static func ofKcalKcalToReachThe(_ v1: Any, _ v2: Any, _ v3: Any) -> String { Localizer.format("Health", "ofKcalKcalToReachThe", v1, v2, v3) }
        public static func kcalKcalAboveTheRange(_ v1: Any, _ v2: Any) -> String { Localizer.format("Health", "kcalKcalAboveTheRange", v1, v2) }
        public static var bullseye: String { Localizer.text("Health", "bullseye") }
        public static func ofKcalJustRight(_ v1: Any, _ v2: Any) -> String { Localizer.format("Health", "ofKcalJustRight", v1, v2) }
        public static var aDayCountsWhenTheConfirmed: String { Localizer.text("Health", "aDayCountsWhenTheConfirmed") }
        public static var fastFood: String { Localizer.text("Health", "fastFood") }
        public static var boughtWhenAMealIsRecognized: String { Localizer.text("Health", "boughtWhenAMealIsRecognized") }
        public static var female: String { Localizer.text("Health", "female") }
        public static var male: String { Localizer.text("Health", "male") }
        public static var unspecified: String { Localizer.text("Health", "unspecified") }
        public static var loseFat: String { Localizer.text("Health", "loseFat") }
        public static var maintain: String { Localizer.text("Health", "maintain") }
        public static var buildMuscle: String { Localizer.text("Health", "buildMuscle") }
        public static var calories: String { Localizer.text("Health", "calories") }
        public static var protein: String { Localizer.text("Health", "protein") }
        public static var carbohydrates: String { Localizer.text("Health", "carbohydrates") }
        public static var fat: String { Localizer.text("Health", "fat") }
        public static var saturatedFat: String { Localizer.text("Health", "saturatedFat") }
        public static var omega3: String { Localizer.text("Health", "omega3") }
        public static var omega6: String { Localizer.text("Health", "omega6") }
        public static var fiber: String { Localizer.text("Health", "fiber") }
        public static var vitaminD: String { Localizer.text("Health", "vitaminD") }
        public static var vitaminB12: String { Localizer.text("Health", "vitaminB12") }
        public static var vitaminC: String { Localizer.text("Health", "vitaminC") }
        public static var calcium: String { Localizer.text("Health", "calcium") }
        public static var iron: String { Localizer.text("Health", "iron") }
        public static var magnesium: String { Localizer.text("Health", "magnesium") }
        public static var wholeFood: String { Localizer.text("Health", "wholeFood") }
        public static var balanced: String { Localizer.text("Health", "balanced") }
        public static var hearty: String { Localizer.text("Health", "hearty") }
        public static var sweet: String { Localizer.text("Health", "sweet") }
        public static var alcohol: String { Localizer.text("Health", "alcohol") }
        public static var recognitionIsNotConnectedYet: String { Localizer.text("Health", "recognitionIsNotConnectedYet") }
        public static var recognitionDidNotAnswerYouCan: String { Localizer.text("Health", "recognitionDidNotAnswerYouCan") }
        public static var thePhotoIsBeingRead: String { Localizer.text("Health", "thePhotoIsBeingRead") }
        public static var noMealOnThisDayYet: String { Localizer.text("Health", "noMealOnThisDayYet") }
        public static var calorieDeficit: String { Localizer.text("Health", "calorieDeficit") }
        public static var holdCalories: String { Localizer.text("Health", "holdCalories") }
        public static var buildMuscle2: String { Localizer.text("Health", "buildMuscle2") }
        public static func steps3(_ v1: Any) -> String { Localizer.format("Health", "steps3", v1) }
        public static var yourStepsAreWaiting: String { Localizer.text("Health", "yourStepsAreWaiting") }
        public static func todaySGoalIsStepsOpen(_ v1: Any) -> String { Localizer.format("Health", "todaySGoalIsStepsOpen", v1) }
        public static var stepGoalReached: String { Localizer.text("Health", "stepGoalReached") }
        public static func stepsAsOfYourSneakersAre(_ v1: Any, _ v2: Any) -> String { Localizer.format("Health", "stepsAsOfYourSneakersAre", v1, v2) }
        public static var almostThere: String { Localizer.text("Health", "almostThere") }
        public static func ofStepsAsOfToGo(_ v1: Any, _ v2: Any, _ v3: Any, _ v4: Any) -> String { Localizer.format("Health", "ofStepsAsOfToGo", v1, v2, v3, v4) }
        public static var aDayCountsWhenAppleHealth: String { Localizer.text("Health", "aDayCountsWhenAppleHealth") }
        public static var thatWasSoft: String { Localizer.text("Health", "thatWasSoft") }
        public static var moreExcuseThanIron: String { Localizer.text("Health", "moreExcuseThanIron") }
        public static var weakGetUp: String { Localizer.text("Health", "weakGetUp") }
        public static var thereIsMoreInYou: String { Localizer.text("Health", "thereIsMoreInYou") }
        public static var solidStillNotEnough: String { Localizer.text("Health", "solidStillNotEnough") }
        public static var notBadNotGood: String { Localizer.text("Health", "notBadNotGood") }
        public static var machineKeepGoing: String { Localizer.text("Health", "machineKeepGoing") }
        public static var strongNowOneMore: String { Localizer.text("Health", "strongNowOneMore") }
        public static var thatSHowItSDone: String { Localizer.text("Health", "thatSHowItSDone") }
        /// The playful titles of the rest-over notice; `NoticeVoice.pick` rotates them.
        public static var restOverTitles: [String] { [1, 2, 3].map { Localizer.text("Health", "restOverTitle\($0)") } }
        public static func restOverBody(_ v1: Any) -> String { Localizer.format("Health", "restOverBody", v1) }
        public static var abortWorkoutQuestion: String { Localizer.text("Health", "abortWorkoutQuestion") }
        public static var abortWorkout: String { Localizer.text("Health", "abortWorkout") }
    }
}
