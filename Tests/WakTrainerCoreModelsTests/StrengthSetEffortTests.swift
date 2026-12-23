import Foundation
import Testing
import WakTrainerCoreModels

@Suite("Strength set effort")
struct StrengthSetEffortTests {
    @Test("Legacy sets decode and re-encode without effort metadata")
    func legacySet() throws {
        let data = Data(#"{"id":"BDE4B781-8E07-49D0-A13E-ABB63D2A8EA3","setNumber":1,"weightKilograms":60,"repetitions":10,"isWarmup":false,"isCompleted":true}"#.utf8)
        let set = try JSONDecoder().decode(StrengthSetRecord.self, from: data)
        #expect(set.effort == nil)
        #expect(set.volumeKilograms == 600)
        let object = try #require(JSONSerialization.jsonObject(
            with: JSONEncoder().encode(set)
        ) as? [String: Any])
        #expect(object["effort"] == nil)
    }

    @Test("RPE and RIR values survive exercise record serialization")
    func roundTrip() throws {
        let rpe = try #require(StrengthSetEffort(rpe: 8.5))
        let rir = try #require(StrengthSetEffort(rir: 0))
        let start = Date(timeIntervalSince1970: 1_800_000_000)
        let record = WorkoutExerciseRecord(
            exerciseID: "bench_press", name: "Bench Press", kind: .strength,
            strengthEquipment: .barbell, startDate: start,
            strengthSets: [
                StrengthSetRecord(setNumber: 1, weightKilograms: 60, repetitions: 10,
                                  isCompleted: true, effort: rpe),
                StrengthSetRecord(setNumber: 2, weightKilograms: 65, repetitions: 8,
                                  isCompleted: true, effort: rir)
            ]
        )
        let data = try JSONEncoder().encode(record)
        let decoded = try JSONDecoder().decode(WorkoutExerciseRecord.self, from: data)
        #expect(decoded == record)
        #expect(decoded.strengthSets[0].volumeKilograms == 600)
        #expect(decoded.strengthSets[1].effort?.rir == 0)
    }

    @Test("Only valid, unambiguous effort values can be constructed")
    func validation() {
        #expect(StrengthSetEffort(rpe: 1) != nil)
        #expect(StrengthSetEffort(rpe: 10) != nil)
        #expect(StrengthSetEffort(rir: 12) != nil)
        #expect(StrengthSetEffort(rpe: 0) == nil)
        #expect(StrengthSetEffort(rpe: 10.5) == nil)
        #expect(StrengthSetEffort(rpe: .nan) == nil)
        #expect(StrengthSetEffort(rpe: .infinity) == nil)
        #expect(StrengthSetEffort(rir: -1) == nil)
        #expect(StrengthSetEffort() == nil)
        #expect(StrengthSetEffort(rpe: 8, rir: 2) == nil)
    }

    @Test("Malformed effort payloads are rejected")
    func decodingValidation() {
        for json in [#"{}"#, #"{"rpe":11}"#, #"{"rir":-1}"#, #"{"rpe":8,"rir":2}"#] {
            #expect(throws: DecodingError.self) {
                _ = try JSONDecoder().decode(StrengthSetEffort.self, from: Data(json.utf8))
            }
        }
    }
}
