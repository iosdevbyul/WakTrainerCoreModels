import Foundation
import Testing
import WakTrainerCoreModels

@Suite("Workout routine")
struct WorkoutRoutineTests {
    private func routine() -> WorkoutRoutine {
        WorkoutRoutine(name: "Push", exercises: [
            RoutineExercise(exerciseID: "bench_press", name: "Bench Press",
                            equipment: .barbell, sets: [
                RoutineSet(kind: .warmup, repetitions: 10, weightKilograms: 20),
                RoutineSet(repetitions: 8, weightKilograms: 60,
                           effort: StrengthSetEffort(rir: 2), restSeconds: 120)
            ])
        ])
    }

    @Test func validationAndDuplication() throws {
        let source = routine()
        try source.validate()
        let copy = source.duplicated(name: "Push copy")
        try copy.validate()
        #expect(copy.id != source.id)
        #expect(copy.exercises[0].id != source.exercises[0].id)
        #expect(copy.exercises[0].sets[0].id != source.exercises[0].sets[0].id)
        #expect(copy.exercises[0].sets[1].effort == source.exercises[0].sets[1].effort)
        var invalid = source
        invalid.exercises.append(invalid.exercises[0])
        #expect(throws: WorkoutRoutineValidationError.duplicateExercise) { try invalid.validate() }
        invalid = source
        invalid.exercises[0].sets[0].weightKilograms = .infinity
        #expect(throws: WorkoutRoutineValidationError.invalidSet) { try invalid.validate() }
    }

    @Test func snapshotAndSkippedExercise() throws {
        var source = routine()
        var execution = RoutineExecution(plan: source)
        let id = source.exercises[0].id
        #expect(execution.target(for: id, completedSets: 0)?.kind == .warmup)
        #expect(execution.target(for: id, completedSets: 1)?.repetitions == 8)
        #expect(execution.target(for: id, completedSets: 2) == nil)
        source.exercises[0].sets[1].repetitions = 3
        #expect(execution.target(for: id, completedSets: 1)?.repetitions == 8)
        execution.skip(id)
        #expect(execution.target(for: id, completedSets: 0) == nil)
        execution.select(id)
        #expect(execution.activeExerciseID == id)
        #expect(execution.skippedExerciseIDs.isEmpty)
        let decoded = try JSONDecoder().decode(RoutineExecution.self, from: JSONEncoder().encode(execution))
        #expect(decoded == execution)
    }

    @Test func workoutSessionRoundTripAndLegacyCompatibility() throws {
        var session = WorkoutSession(
            workout: WorkoutIdentity(workoutID: "strength_training", name: "Strength Training",
                                     category: "strength", type: .staticWorkout),
            timing: WorkoutTiming(startDate: Date())
        )
        let legacy = try JSONEncoder().encode(session)
        #expect(try JSONSerialization.jsonObject(with: legacy) is [String: Any])
        #expect(try JSONDecoder().decode(WorkoutSession.self, from: legacy).routineExecution == nil)
        session.routineExecution = RoutineExecution(plan: routine())
        let data = try JSONEncoder().encode(session)
        #expect(try JSONDecoder().decode(WorkoutSession.self, from: data) == session)
    }
}
