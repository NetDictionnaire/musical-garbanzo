import UIKit

@MainActor
enum HapticManager {
    private static let lightGen = UIImpactFeedbackGenerator(style: .light)
    private static let mediumGen = UIImpactFeedbackGenerator(style: .medium)
    private static let heavyGen = UIImpactFeedbackGenerator(style: .heavy)
    private static let selectGen = UISelectionFeedbackGenerator()
    private static let notifyGen = UINotificationFeedbackGenerator()

    static func tap() { lightGen.impactOccurred(intensity: 0.7) }
    static func light() { lightGen.impactOccurred() }
    static func medium() { mediumGen.impactOccurred() }
    static func heavy() { heavyGen.impactOccurred() }
    static func selection() { selectGen.selectionChanged() }
    static func tabChanged() { lightGen.impactOccurred(intensity: 0.55) }
    static func success() { notifyGen.notificationOccurred(.success) }
    static func warning() { notifyGen.notificationOccurred(.warning) }
    static func error() { notifyGen.notificationOccurred(.error) }
}
