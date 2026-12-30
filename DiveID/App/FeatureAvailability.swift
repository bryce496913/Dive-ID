import Foundation

struct FeatureAvailability: Sendable {
    let photoIdentificationEnabled: Bool

    /// What every build has, Release too (the owner's decision, D-CC-86).
    static let everything = FeatureAvailability(photoIdentificationEnabled: true)

    static let current: FeatureAvailability = {
#if DEBUG
        // UI tests check a home screen without photo identification with -photoIdentificationDisabled.
        if ProcessInfo.processInfo.arguments.contains("-photoIdentificationDisabled") {
            return FeatureAvailability(photoIdentificationEnabled: false)
        }
#endif
        return everything
    }()
}
