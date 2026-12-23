import Foundation

/// Subjective effort for a single strength set.
/// Record either a 1–10 RPE or a nonnegative RIR, not both.
/// No conversion or physiological inference is implied.
public struct StrengthSetEffort: Codable, Equatable, Sendable {
    public let rpe: Double?
    public let rir: Int?

    public init?(rpe: Double? = nil, rir: Int? = nil) {
        switch (rpe, rir) {
        case let (.some(value), .none):
            guard value.isFinite, (1...10).contains(value) else { return nil }
        case let (.none, .some(value)):
            guard value >= 0 else { return nil }
        default:
            return nil
        }
        self.rpe = rpe
        self.rir = rir
    }

    private enum CodingKeys: String, CodingKey {
        case rpe, rir
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let rpe = try container.decodeIfPresent(Double.self, forKey: .rpe)
        let rir = try container.decodeIfPresent(Int.self, forKey: .rir)
        guard let valid = Self(rpe: rpe, rir: rir) else {
            throw DecodingError.dataCorrupted(
                .init(codingPath: decoder.codingPath,
                      debugDescription: "Expected exactly one valid RPE or RIR value")
            )
        }
        self = valid
    }
}
