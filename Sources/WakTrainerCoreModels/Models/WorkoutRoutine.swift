import Foundation

public enum RoutineSetKind: String, Codable, CaseIterable, Sendable {
    case warmup, working, dropSet, failure
}

/// Planned targets only. Actual results remain in StrengthSetRecord.
public struct RoutineSet: Identifiable, Codable, Equatable, Sendable {
    public let id: UUID
    public var kind: RoutineSetKind
    public var repetitions: Int
    public var weightKilograms: Double?
    public var effort: StrengthSetEffort?
    public var restSeconds: Int

    public init(id: UUID = UUID(), kind: RoutineSetKind = .working,
                repetitions: Int = 10, weightKilograms: Double? = nil,
                effort: StrengthSetEffort? = nil, restSeconds: Int = 60) {
        self.id = id
        self.kind = kind
        self.repetitions = repetitions
        self.weightKilograms = weightKilograms
        self.effort = effort
        self.restSeconds = restSeconds
    }
}

public struct RoutineExercise: Identifiable, Codable, Equatable, Sendable {
    public let id: UUID
    public let exerciseID: String
    public let name: String
    public let equipment: StrengthEquipment
    public var sets: [RoutineSet]

    public init(id: UUID = UUID(), exerciseID: String, name: String,
                equipment: StrengthEquipment, sets: [RoutineSet]) {
        self.id = id
        self.exerciseID = exerciseID
        self.name = name
        self.equipment = equipment
        self.sets = sets
    }

    public func matches(exerciseID: String?, equipment: StrengthEquipment?) -> Bool {
        self.exerciseID == exerciseID && self.equipment == equipment
    }
}

public enum WorkoutRoutineValidationError: Error, LocalizedError, Equatable, Sendable {
    case emptyName, emptyExercises, invalidExercise, duplicateExercise, invalidSet

    public var errorDescription: String? {
        switch self {
        case .emptyName: return "Enter a routine name."
        case .emptyExercises: return "Add at least one exercise."
        case .invalidExercise: return "Every exercise needs a name and at least one set."
        case .duplicateExercise: return "The same exercise and equipment may appear only once."
        case .invalidSet: return "Check repetitions, weight, rest duration and set identifiers."
        }
    }
}

public struct WorkoutRoutine: Identifiable, Codable, Equatable, Sendable {
    public let id: UUID
    public var name: String
    public var notes: String
    public var exercises: [RoutineExercise]
    public let createdAt: Date
    public var updatedAt: Date

    public init(id: UUID = UUID(), name: String, notes: String = "",
                exercises: [RoutineExercise] = [], createdAt: Date = Date(),
                updatedAt: Date = Date()) {
        self.id = id
        self.name = name
        self.notes = notes
        self.exercises = exercises
        self.createdAt = createdAt
        self.updatedAt = updatedAt
    }

    public func validate() throws {
        guard !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            throw WorkoutRoutineValidationError.emptyName
        }
        guard !exercises.isEmpty else { throw WorkoutRoutineValidationError.emptyExercises }
        var exerciseIDs = Set<UUID>()
        var movements: [RoutineExercise] = []
        for exercise in exercises {
            guard !exercise.exerciseID.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                  !exercise.name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
                  !exercise.sets.isEmpty else {
                throw WorkoutRoutineValidationError.invalidExercise
            }
            guard exerciseIDs.insert(exercise.id).inserted,
                  !movements.contains(where: {
                      $0.matches(exerciseID: exercise.exerciseID, equipment: exercise.equipment)
                  }) else { throw WorkoutRoutineValidationError.duplicateExercise }
            movements.append(exercise)
            var setIDs = Set<UUID>()
            for set in exercise.sets {
                guard setIDs.insert(set.id).inserted,
                      (1...999).contains(set.repetitions),
                      (0...3600).contains(set.restSeconds),
                      set.weightKilograms.map({ $0.isFinite && $0 > 0 && exercise.equipment != .bodyweight }) ?? true else {
                    throw WorkoutRoutineValidationError.invalidSet
                }
            }
        }
    }

    public func duplicated(name: String, now: Date = Date()) -> WorkoutRoutine {
        WorkoutRoutine(name: name, notes: notes, exercises: exercises.map { exercise in
            RoutineExercise(exerciseID: exercise.exerciseID, name: exercise.name,
                            equipment: exercise.equipment, sets: exercise.sets.map { set in
                RoutineSet(kind: set.kind, repetitions: set.repetitions,
                           weightKilograms: set.weightKilograms, effort: set.effort,
                           restSeconds: set.restSeconds)
            })
        }, createdAt: now, updatedAt: now)
    }
}

/// Value snapshot. Editing or deleting a saved routine cannot mutate history.
public struct RoutineExecution: Codable, Equatable, Sendable {
    public let plan: WorkoutRoutine
    public var activeExerciseID: UUID?
    public private(set) var skippedExerciseIDs: [UUID]

    public init(plan: WorkoutRoutine) {
        self.plan = plan
        self.activeExerciseID = plan.exercises.first?.id
        self.skippedExerciseIDs = []
    }

    public func target(for exerciseID: UUID, completedSets: Int) -> RoutineSet? {
        guard completedSets >= 0,
              !skippedExerciseIDs.contains(exerciseID),
              let exercise = plan.exercises.first(where: { $0.id == exerciseID }),
              exercise.sets.indices.contains(completedSets) else { return nil }
        return exercise.sets[completedSets]
    }

    public mutating func skip(_ exerciseID: UUID) {
        guard plan.exercises.contains(where: { $0.id == exerciseID }),
              !skippedExerciseIDs.contains(exerciseID) else { return }
        skippedExerciseIDs.append(exerciseID)
        if activeExerciseID == exerciseID { activeExerciseID = nil }
    }

    public mutating func select(_ exerciseID: UUID) {
        guard plan.exercises.contains(where: { $0.id == exerciseID }) else { return }
        skippedExerciseIDs.removeAll { $0 == exerciseID }
        activeExerciseID = exerciseID
    }
}
